// Charts: the compass's pubs and passage times from Google, through this Worker
// alone (docs/google.md). The phone asks for a chart square or for times from a
// snapped origin; the Worker makes the one fixed Google call (src/google.js),
// trims the answer and keeps nothing: no square, origin, place or answer is
// stored, cached or logged.
//
// Charts have their own token and identity. The token names the night's charts
// ID, an HMAC of the install ID under the day's salt with its own label, so it
// is never a harbour handle or device MAC. The app is to sign for it with a key
// of its own (a second App Attest key), registered apart from its harbour key,
// so that no row links the two; the server can't tell the two keys apart and
// doesn't try. The ID counts the phone's calls, strictly, in D1.

import { b64u, utf8 } from './bytes.js';
import { saltDay, saltStart } from './common.js';
import { hmac } from './crypto.js';
import { ask, googleDay, routeRequest, searchRequest, trimRoute, trimSearch } from './google.js';
import { badRequest, fail, json, limited, readBody, rule, strict } from './http.js';
import { claimToken, todaysSalt } from './keys.js';
import { CHARTS, RULES } from './rules.js';
import { mintChartsToken, readChartsToken } from './tokens.js';

// Without the Google key there are no charts.
function chartsOn(c) {
  if (!c.env.GOOGLE_PLACES_KEY) throw fail(500, 'not_configured');
  c.tokenKey();
}

// Which keys take charts tokens. An install key costs nothing to make (POST
// /v1/install asks no proof), so limits counted per key would hold back no
// script, and a script with fresh keys could spend the soft cap for everyone.
// So by default only App Attest keys take them, under any ATTEST, as
// docs/google.md has it ("serves only phones that pass App Attest"): Claude's
// default, the owner's to change. CHARTS_INSTALL_KEYS = "true" lets install
// keys take them too, for testing before App Attest is on or from the
// Simulator; ATTEST = "required" still refuses them.
export const chartsInstallKeys = (env) => env.CHARTS_INSTALL_KEYS === 'true';

// POST /v1/charts/token — the night's charts token, for the same proof as the
// harbour's token over "binnacle charts v1", and from the same allowance of 3
// tokens a UTC day per key. An install key gets 403 attest_required unless
// CHARTS_INSTALL_KEYS allows it, before anything is claimed. It lasts 14 hours
// and never past 12:00 UTC, when the salt and so the charts ID turn: a phone's
// night has one ID however many tokens it takes, so a new token never resets
// its counts. It writes nothing the harbour reads: no device row, no mooring,
// no handle.
export async function chartsToken(c) {
  chartsOn(c);
  const { body, salts } = await claimToken(c, 'charts', { installKeys: chartsInstallKeys(c.env) });
  const salt = await todaysSalt(c, salts);
  const p = b64u(await hmac(salt.key, utf8(`charts\0${body.installId}`)));
  const e = Math.min(c.now + RULES.tokenTtl, saltStart(saltDay(c.now) + 1));
  return json(200, { token: await mintChartsToken(c.env.TOKEN_KEY, { p, e }), expiresAt: e });
}

async function chartsAuth(c) {
  chartsOn(c);
  return readChartsToken(c.env.TOKEN_KEY, c.req.headers.get('Authorization'), c.now);
}

// A chart square: a Web Mercator tile "z/x/y", the same grid for every phone,
// so the square says no more than which tile. No leading zeros.
const SQUARE = /^([1-9]\d?)\/(0|[1-9]\d{0,6})\/(0|[1-9]\d{0,6})$/;

export function squareOf(v) {
  const m = typeof v === 'string' ? SQUARE.exec(v) : null;
  if (!m) throw badRequest();
  const [z, x, y] = m.slice(1).map(Number);
  if (x >= 2 ** z || y >= 2 ** z) throw badRequest();
  if (z < CHARTS.minZoom || z > CHARTS.maxZoom) throw rule();
  return { z, x, y };
}

// An origin in whole thousandths of a degree, as the phone snaps it. Anything
// finer is refused, never snapped here, so a finer position isn't sent at all.
function snapped(v, limit) {
  if (typeof v !== 'number' || !Number.isFinite(v) || Math.abs(v) > limit) throw badRequest();
  const k = Math.round(v * CHARTS.originStep);
  if (Math.abs(v * CHARTS.originStep - k) > 1e-6) throw badRequest();
  return k / CHARTS.originStep || 0;
}

export function originOf(v) {
  if (v === null || typeof v !== 'object' || Array.isArray(v)) throw badRequest();
  strict(v, ['latitude', 'longitude']);
  return { latitude: snapped(v.latitude, 90), longitude: snapped(v.longitude, 180) };
}

// A Google place ID, opaque. Google sets no maximum length; 512 is the server's.
const GOOGLE_PLACE = /^[A-Za-z0-9_-]{1,512}$/;

const MODES = { walk: 'WALK', drive: 'DRIVE' };

function modesOf(v) {
  if (!Array.isArray(v) || v.length === 0 || v.length > 2) throw badRequest();
  if (!v.every((m) => typeof m === 'string' && Object.hasOwn(MODES, m)) || new Set(v).size !== v.length) throw badRequest();
  return v;
}

// 10 a minute and 120 a night per charts ID, claimed in one statement before
// the soft cap is checked and Google is asked, so a call that Google fails, or
// that the soft cap refuses, still counts. Claimed first, a refusal by these
// limits never spends the soft cap; and a phone that keeps calling past
// charts_spent meets rate_limited, which writes nothing, once its minute is full.
async function countPhone(c, p) {
  const night = saltDay(c.now);
  const minute = Math.floor(c.now / 60);
  const claimed = await c.db.all(
    `INSERT INTO charts_phone (id, night, minute, in_minute, in_night) VALUES (?1, ?2, ?3, 1, 1)
     ON CONFLICT(id) DO UPDATE SET in_minute = CASE WHEN minute = ?3 THEN in_minute + 1 ELSE 1 END,
            minute = ?3, in_night = in_night + 1
      WHERE in_night < ?5 AND (minute != ?3 OR in_minute < ?4)
     RETURNING in_night`,
    p,
    night,
    minute,
    CHARTS.perMinute,
    CHARTS.perNight,
  );
  if (claimed.length) return;
  const row = await c.db.first('SELECT minute, in_night FROM charts_phone WHERE id = ?', p);
  if (row.in_night >= CHARTS.perNight) throw limited(saltStart(night + 1) - c.now);
  throw limited((row.minute + 1) * 60 - c.now);
}

const CAPS = {
  search: ['CHARTS_SEARCHES_A_DAY', CHARTS.searchesADay],
  route: ['CHARTS_ROUTES_A_DAY', CHARTS.routesADay],
};

export function capOf(env, kind) {
  const [name, fallback] = CAPS[kind];
  const v = env[name] === undefined || env[name] === '' ? NaN : Number(env[name]);
  return Number.isSafeInteger(v) && v >= 0 ? v : fallback;
}

// The soft cap for everyone: Google requests of each kind per Google day.
// Past it, charts are spent until midnight Pacific, without asking Google.
async function countGoogle(c, kind, n) {
  const { day, next } = googleDay(c.now);
  const claimed = await c.db.all(
    `INSERT INTO charts_day (kind, day, used) SELECT ?1, ?2, ?3 WHERE ?3 <= ?4
     ON CONFLICT(kind, day) DO UPDATE SET used = used + ?3 WHERE used + ?3 <= ?4
     RETURNING used`,
    kind,
    day,
    n,
    capOf(c.env, kind),
  );
  if (claimed.length === 0) throw fail(503, 'charts_spent', { retryAfter: next - c.now });
}

// POST /v1/charts/sound — the places in one chart square, open now or not.
export async function sound(c) {
  const tok = await chartsAuth(c);
  const body = strict(await readBody(c.req), ['square', 'openNow']);
  const square = squareOf(body.square);
  if (typeof body.openNow !== 'boolean') throw badRequest();
  await countPhone(c, tok.p);
  await countGoogle(c, 'search', 1);
  const answer = await ask(c.outbound, searchRequest(c.env.GOOGLE_PLACES_KEY, square, body.openNow), c.now);
  return json(200, trimSearch(answer));
}

// POST /v1/charts/times — walking and driving from a snapped origin to a place,
// one Google route per mode.
export async function times(c) {
  const tok = await chartsAuth(c);
  const body = strict(await readBody(c.req), ['origin', 'place', 'modes']);
  const origin = originOf(body.origin);
  if (typeof body.place !== 'string' || !GOOGLE_PLACE.test(body.place)) throw badRequest();
  const modes = modesOf(body.modes);
  await countPhone(c, tok.p);
  await countGoogle(c, 'route', modes.length);
  const key = c.env.GOOGLE_PLACES_KEY;
  const answers = await Promise.all(modes.map((m) => ask(c.outbound, routeRequest(key, origin, body.place, MODES[m]), c.now)));
  return json(200, Object.fromEntries(modes.map((m, i) => [m, trimRoute(answers[i])])));
}
