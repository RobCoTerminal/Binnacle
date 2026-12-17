// Proving it's the app, the night's token, and leaving the harbour.

import { AttestError, verifyAssertion, verifyAttestation } from './attest.js';
import { b64u, concat, same, unb64u, utf8 } from './bytes.js';
import { deleteDevices, endHandles, SALTS_SQL, saltDay, saltStart } from './common.js';
import { ecdsaVerify, hmac, importP256, sha256 } from './crypto.js';
import { badRequest, fail, isInt, json, limited, noContent, readBody, strict } from './http.js';
import { RULES } from './rules.js';
import { mintToken, readToken } from './tokens.js';

export function attestMode(env) {
  return ['off', 'optional', 'required'].includes(env.ATTEST) ? env.ATTEST : 'off';
}

function attestOn(c) {
  if (attestMode(c.env) === 'off' || !c.env.APP_ID) throw fail(404, 'not_found');
  if (!c.env.CHALLENGE_KEY || c.env.CHALLENGE_KEY.length < 32) throw fail(500, 'not_configured');
}

// POST /v1/install — the starter build's per-install key.
export async function install(c) {
  c.openLimit();
  if (attestMode(c.env) === 'required') throw fail(403, 'attest_required');
  const body = strict(await readBody(c.req), ['publicKey']);
  const point = unb64u(body.publicKey);
  if (!(await importP256(point))) throw badRequest();
  const id = b64u(await sha256(point));
  const added = await c.db.run(
    'INSERT INTO install (id, public_key, kind, last_used) VALUES (?, ?, 1, ?) ON CONFLICT(id) DO NOTHING',
    id,
    body.publicKey,
    c.now,
  );
  return json(added ? 201 : 200, { installId: id });
}

// POST /v1/challenge — stateless: the time, 8 random bytes and a truncated HMAC
// of both under CHALLENGE_KEY, good for 5 minutes. No D1 row.
export async function challenge(c) {
  attestOn(c);
  c.openLimit();
  strict(await readBody(c.req, { optional: true }), []);
  const head = new Uint8Array(16);
  const view = new DataView(head.buffer);
  view.setUint32(0, Math.floor(c.now / 2 ** 32));
  view.setUint32(4, c.now % 2 ** 32);
  head.set(c.random(8), 8);
  const mac = (await hmac(c.env.CHALLENGE_KEY, head)).subarray(0, 16);
  return json(200, { challenge: b64u(concat(head, mac)), expiresAt: c.now + RULES.challengeTtl });
}

async function challengeValid(c, bytes) {
  if (bytes.length !== 32) return false;
  const head = bytes.subarray(0, 16);
  if (!same((await hmac(c.env.CHALLENGE_KEY, head)).subarray(0, 16), bytes.subarray(16))) return false;
  const view = new DataView(bytes.buffer, bytes.byteOffset, 8);
  const issued = view.getUint32(0) * 2 ** 32 + view.getUint32(4);
  return issued <= c.now && c.now - issued <= RULES.challengeTtl;
}

// POST /v1/attest — registers an App Attest key.
export async function attest(c) {
  attestOn(c);
  c.openLimit();
  const body = strict(await readBody(c.req), ['keyId', 'attestation', 'challenge']);
  const keyId = unb64u(body.keyId);
  const attestation = unb64u(body.attestation);
  const challengeBytes = unb64u(body.challenge);
  if (!keyId || keyId.length !== 32 || !attestation || !challengeBytes) throw badRequest();
  if (!(await challengeValid(c, challengeBytes))) throw fail(403, 'proof_invalid');
  let publicKey;
  try {
    publicKey = await verifyAttestation({
      attestation,
      keyId,
      challenge: challengeBytes,
      appId: c.env.APP_ID,
      environment: c.env.ATTEST_ENV === 'development' ? 'development' : 'production',
      now: c.now,
      roots: c.attestRoots,
    });
  } catch {
    throw fail(403, 'proof_invalid');
  }
  const added = await c.db.run(
    'INSERT INTO install (id, public_key, kind, last_used) VALUES (?, ?, 2, ?) ON CONFLICT(id) DO NOTHING',
    body.keyId,
    b64u(publicKey),
    c.now,
  );
  return json(added ? 201 : 200, { installId: body.keyId });
}

// A token or leave body: the install, a signed time and exactly one proof.
function proofBody(body, extra = []) {
  strict(body, ['installId', 'time', 'signature', 'assertion', ...extra]);
  const id = unb64u(body.installId);
  if (!id || id.length !== 32 || !isInt(body.time)) throw badRequest();
  if ((body.signature === undefined) === (body.assertion === undefined)) throw badRequest();
  return body;
}

// A signed time the server won't take: more than 5 minutes off, or not later
// than the last one it took. The answer carries the server's clock, so a phone
// whose clock is off can sign once more with it.
const staleTime = (c) => fail(403, 'proof_invalid', { serverTime: c.now });

// The signed message: "binnacle <purpose> v1", 0, the install ID, 0, the time.
// For an assertion, its SHA-256 is the client data hash. Returns the counter
// to store. With `installKeys` false, an install key is refused as it is under
// ATTEST=required (the charts token does this by default, src/charts.js).
async function checkProof(c, body, purpose, install, installKeys = true) {
  if (Math.abs(body.time - c.now) > RULES.timeWindow) throw staleTime(c);
  const message = utf8(`binnacle ${purpose} v1\0${body.installId}\0${body.time}`);
  if (install.kind === 1) {
    if (body.signature === undefined) throw badRequest();
    // Leaving is never refused: an install key from before App Attest can always leave.
    if (purpose !== 'leave' && (!installKeys || attestMode(c.env) === 'required')) throw fail(403, 'attest_required');
    const signature = unb64u(body.signature);
    if (!signature) throw badRequest();
    const key = await importP256(unb64u(install.public_key));
    if (!key || !(await ecdsaVerify(key, 'P-256', 'SHA-256', signature, message))) throw fail(403, 'proof_invalid');
    return install.counter;
  }
  if (body.assertion === undefined) throw badRequest();
  if (!c.env.APP_ID) throw fail(500, 'not_configured');
  const assertion = unb64u(body.assertion);
  if (!assertion) throw badRequest();
  try {
    return await verifyAssertion({
      assertion,
      clientData: message,
      publicKey: unb64u(install.public_key),
      appId: c.env.APP_ID,
      lastCounter: install.counter,
    });
  } catch (err) {
    if (err instanceof AttestError) throw fail(403, 'proof_invalid');
    throw err;
  }
}

// Today's salt, made if the noon cron hasn't yet. `salts` is SALTS_SQL's answer.
export async function todaysSalt(c, salts) {
  const day = saltDay(c.now);
  const current = salts.find((s) => s.day === day);
  if (current) return current;
  await c.db.run('INSERT INTO salt (day, key) VALUES (?, ?) ON CONFLICT(day) DO NOTHING', day, b64u(c.random(32)));
  return c.db.first('SELECT day, key FROM salt WHERE day = ?', day);
}

// The install's device MACs under today's salt and, while tokens made with it
// can still be live, yesterday's.
async function deviceMacs(c, salts, installId) {
  const day = saltDay(c.now);
  const current = await todaysSalt(c, salts);
  const macs = [b64u(await hmac(current.key, utf8(installId)))];
  const previous = salts.find((s) => s.day === day - 1);
  if (previous && c.now < saltStart(day) + RULES.tokenTtl) macs.push(b64u(await hmac(previous.key, utf8(installId))));
  return macs;
}

// The first half of a token request, shared by the harbour's token and the
// charts token (src/charts.js): the install, its proof over "binnacle
// <purpose> v1", and the signed time claimed once, atomically, within the
// install's 3 tokens a UTC day. Returns the body and the live salts. With
// `installKeys` false, install keys are refused (403 attest_required) before
// anything is claimed.
export async function claimToken(c, purpose, { installKeys = true } = {}) {
  c.tokenKey();
  const body = proofBody(await readBody(c.req));
  const [installs, salts] = await c.db.batch([
    ['SELECT * FROM install WHERE id = ?', body.installId],
    [SALTS_SQL, saltDay(c.now)],
  ]);
  const found = installs[0];
  if (!found) throw fail(403, 'install_unknown');
  const counter = await checkProof(c, body, purpose, found, installKeys);
  if (body.time <= found.last_time) throw staleTime(c);
  const day = Math.floor(c.now / 86400);
  if ((found.tokens_day === day ? found.tokens : 0) >= RULES.tokensPerDay) throw limited((day + 1) * 86400 - c.now);

  // Claim this signed time once, atomically, within the day's allowance.
  const claimed = await c.db.all(
    `UPDATE install SET last_time = ?1, counter = ?2, last_used = ?3,
            tokens = CASE WHEN tokens_day = ?4 THEN tokens + 1 ELSE 1 END, tokens_day = ?4
      WHERE id = ?5 AND last_time < ?1 AND (tokens_day != ?4 OR tokens < ?6) RETURNING id`,
    body.time,
    counter,
    c.now,
    day,
    body.installId,
    RULES.tokensPerDay,
  );
  if (claimed.length === 0) throw staleTime(c);
  return { body, salts };
}

// POST /v1/token — the night's token. One live handle per install: a new
// token ends the previous handle's mooring (leaving a wake if it was counted),
// notes and slots.
export async function token(c) {
  const { body, salts } = await claimToken(c, 'token');
  const macs = await deviceMacs(c, salts, body.installId);
  const who = JSON.stringify({ macs, handles: [] });
  const h = b64u(c.random(16));
  const e = c.now + RULES.tokenTtl;
  await c.db.batch([
    ...endHandles(who, c.now, c.now + c.delay()),
    deleteDevices(macs),
    ['INSERT INTO device (mac, handle, expires_at) VALUES (?, ?, ?)', macs[0], h, e],
    ['INSERT INTO mooring (handle, ends_at) VALUES (?, ?)', h, e],
  ]);
  return json(200, { token: await mintToken(c.env.TOKEN_KEY, { h, d: macs[0], e }), expiresAt: e });
}

// POST /v1/leave — deletes the install, its device rows, its handles' moorings
// (leaving a wake if counted), notes and slots. The token is optional, so a
// leave the phone held while offline still goes through after its token lapsed.
// The handle's notes are found from its own mooring row, so the body carries no
// tags; one from an older build is ignored rather than refused.
export async function leave(c) {
  c.tokenKey();
  const body = proofBody(await readBody(c.req), ['tags']);
  let tok = null;
  const header = c.req.headers.get('Authorization');
  if (header) {
    try {
      tok = await readToken(c.env.TOKEN_KEY, header, c.now, { allowExpired: true });
    } catch {
      tok = null;
    }
  }
  const [installs, salts] = await c.db.batch([
    ['SELECT * FROM install WHERE id = ?', body.installId],
    [SALTS_SQL, saltDay(c.now)],
  ]);
  const found = installs[0];
  let macs = [];
  if (found) {
    await checkProof(c, body, 'leave', found);
    macs = await deviceMacs(c, salts, body.installId);
  } else if (!tok) {
    return noContent(); // nothing of this install is left
  }
  if (tok && !macs.includes(tok.d)) macs.push(tok.d);
  const who = JSON.stringify({ macs, handles: tok ? [tok.h] : [] });
  await c.db.batch([
    ...endHandles(who, c.now, c.now + c.delay()),
    deleteDevices(macs),
    ['DELETE FROM install WHERE id = ?', body.installId],
  ]);
  return noContent();
}
