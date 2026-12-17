// The harbour's Worker: routing, the per-request context and errors.
// `makeWorker` takes the clock, randomness, cache and outbound requests (to
// Google, for the charts) so the tests can supply their own; `index.js` makes
// the real one.

import { chartsToken, sound, times } from './charts.js';
import { slotOf } from './common.js';
import { randomBytes, randomInt } from './crypto.js';
import { database, DbError } from './db.js';
import { ask, closeSlot, confirm, openSlot, readSlot, reply } from './hail.js';
import { look, moor, report, unmoor } from './harbour.js';
import { errorResponse, fail, HttpError } from './http.js';
import { attest, challenge, install, leave, token } from './keys.js';
import { Window } from './memory.js';
import { SquareCounts } from './counts.js';
import { CRON_NOON, RULES } from './rules.js';
import { noon, sweep } from './sweep.js';
import { readToken } from './tokens.js';

const ROUTES = {
  '/v1/install': { POST: install },
  '/v1/challenge': { POST: challenge },
  '/v1/attest': { POST: attest },
  '/v1/token': { POST: token },
  '/v1/look': { POST: look },
  '/v1/mooring': { PUT: moor, DELETE: unmoor },
  '/v1/report': { POST: report },
  '/v1/leave': { POST: leave },
  '/v1/charts/token': { POST: chartsToken },
  '/v1/charts/sound': { POST: sound },
  '/v1/charts/times': { POST: times },
};

// What CLOSED leaves open: leaving, registering a key, and the charts, which
// aren't the harbour and have their own off switch (no GOOGLE_PLACES_KEY).
const OPEN_WHEN_CLOSED = new Set([leave, install, challenge, attest, chartsToken, sound, times]);

const SLOT_ROUTES = {
  '': { PUT: openSlot, GET: readSlot, DELETE: closeSlot },
  ask: { POST: ask },
  reply: { POST: reply },
  confirm: { POST: confirm },
};

const SLOT_PATH = /^\/v1\/hail\/([A-Za-z0-9_-]{22})(?:\/(ask|reply|confirm))?$/;

const untilMidnight = (now) => 86400 - (now % 86400);

export function makeWorker(deps = {}) {
  const clock = deps.now ?? (() => Math.floor(Date.now() / 1000));
  const random = deps.random ?? randomBytes;
  const between = deps.randomInt ?? randomInt;
  const cacheOf = deps.cache ?? (() => globalThis.caches?.default ?? null);
  // Requests to Google (src/google.js); the tests put a stand-in here.
  const outbound = deps.outbound ?? ((url, init) => globalThis.fetch(url, init));
  const memory = {
    looks: new Window(RULES.looksPerMinute, 60),
    polls: new Window(RULES.pollsPerMinute, 60),
    open: new Window(RULES.openPerMinute, 60),
    squares: new SquareCounts(),
  };

  async function fetch(request, env, ctx) {
    const now = clock();
    try {
      const url = new URL(request.url);
      if (url.pathname === '/.well-known/apple-app-site-association' && request.method === 'GET') return appSiteAssociation(env);
      if (!url.pathname.startsWith('/v1/')) throw fail(404, 'not_found');

      let handler;
      let slot = null;
      const m = SLOT_PATH.exec(url.pathname);
      if (m) {
        slot = slotOf(m[1]);
        handler = SLOT_ROUTES[m[2] ?? '']?.[request.method];
      } else {
        const methods = ROUTES[url.pathname];
        if (!methods) throw fail(404, 'not_found');
        handler = methods[request.method];
      }
      if (!handler) throw fail(405, 'method_not_allowed');

      // Leaving always goes through: whatever the build, and while closed.
      // Going dark goes through whatever the build, so a phone told to update
      // can still hide at once instead of showing until its state lapses.
      if (handler !== leave && handler !== unmoor) checkClient(request, env);
      if (env.CLOSED === 'true' && !OPEN_WHEN_CLOSED.has(handler)) throw fail(503, 'harbour_closed', { retryAfter: 3600 });

      let db = null;
      const c = {
        req: request,
        env,
        now,
        origin: url.origin,
        get db() {
          db ??= database(env.DB);
          return db;
        },
        cache: cacheOf(),
        memory,
        outbound,
        attestRoots: deps.attestRoots,
        random,
        delay: () => between(RULES.delayMin, RULES.delayMax),
        waitUntil: (p) => (ctx?.waitUntil ? ctx.waitUntil(p) : p),
        tokenKey() {
          if (!env.TOKEN_KEY || env.TOKEN_KEY.length < 32) throw fail(500, 'not_configured');
        },
        async auth() {
          this.tokenKey();
          return readToken(env.TOKEN_KEY, request.headers.get('Authorization'), now);
        },
        // A genuine, unexpired token whose mooring row is gone: replaced by a
        // newer token for the same install, or ended by leaving.
        async tokenGone(tok) {
          const row = await this.db.first('SELECT handle FROM device WHERE mac = ?', tok.d);
          throw fail(401, row && row.handle !== tok.h ? 'token_replaced' : 'token_invalid');
        },
        // install, challenge and attest carry no proof yet: a per-IP limit kept
        // only in this isolate's memory. The IP is never written anywhere.
        openLimit() {
          const wait = memory.open.hit(request.headers.get('CF-Connecting-IP') ?? '', now);
          if (wait) throw fail(429, 'rate_limited', { retryAfter: wait });
        },
      };
      return await (slot ? handler(c, slot) : handler(c));
    } catch (err) {
      if (err instanceof HttpError) return errorResponse(err);
      if (err instanceof DbError) {
        return errorResponse(fail(503, 'harbour_closed', { retryAfter: err.exhausted ? untilMidnight(now) : 60 }));
      }
      // The message only: request bodies are never logged.
      console.error(`harbour: ${err?.name ?? 'Error'}: ${err?.message ?? err}`);
      return errorResponse(fail(500, 'server_error'));
    }
  }

  async function scheduled(controller, env) {
    const now = clock();
    const db = database(env.DB);
    await sweep(db, now);
    if (controller?.cron === CRON_NOON) await noon(db, now, random);
  }

  return { fetch, scheduled };
}

// `Binnacle-Client: <version> (<build>)`. It isn't stored. Below MIN_CLIENT: 426.
function checkClient(request, env) {
  const min = Number(env.MIN_CLIENT || 0);
  if (!(min > 0)) return;
  const m = /\((\d{1,9})\)\s*$/.exec(request.headers.get('Binnacle-Client') ?? '');
  if (!m || Number(m[1]) < min) throw fail(426, 'upgrade');
}

// The universal-link file, made from APP_ID (team ID and bundle ID) so that one
// setting serves both App Attest and links. Bring-aboard links are /aboard; the
// code rides in the fragment, which never reaches the server.
function appSiteAssociation(env) {
  if (!env.APP_ID) throw fail(404, 'not_found');
  const body = {
    applinks: { details: [{ appIDs: [env.APP_ID], components: [{ '/': '/aboard', comment: 'Bring aboard' }] }] },
  };
  return new Response(JSON.stringify(body), {
    headers: { 'Content-Type': 'application/json', 'Cache-Control': 'public, max-age=3600' },
  });
}
