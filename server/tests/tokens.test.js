// Install keys, the night's token, and one live handle per install.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { b64u, unb64u } from '../src/bytes.js';
import { EVENING, harbour, randomBox, randomTag } from './support/harbour.js';

const claims = (token) => JSON.parse(new TextDecoder().decode(unb64u(token.split('.')[1])));

test('an install key registers once', async () => {
  const h = harbour();
  const p = await h.phone({ join: false });
  const again = await h.request('POST', '/v1/install', { body: { publicKey: b64u(p.publicKey) } });
  assert.equal(again.status, 200);
  assert.equal(again.body.installId, p.installId);
  for (const bad of ['', 'AAAA', b64u(new Uint8Array(65)), b64u(p.publicKey.subarray(1))]) {
    assert.equal((await h.request('POST', '/v1/install', { body: { publicKey: bad } })).status, 400);
  }
});

test('a token lasts 14 hours and carries only a handle, a salted MAC and its expiry', async () => {
  const h = harbour();
  const p = await h.phone({ join: false });
  const r = await p.join();
  assert.equal(r.body.expiresAt, h.now + 14 * 3600);
  const c = claims(r.body.token);
  assert.deepEqual(Object.keys(c).sort(), ['d', 'e', 'h']);
  assert.equal(unb64u(c.h).length, 16);
  assert.notEqual(c.d, p.installId);
  // Issuing it made the handle's empty mooring row.
  const [row] = h.d1.rows('mooring');
  assert.equal(row.handle, c.h);
  assert.equal(row.state, 0);
  assert.equal(row.ends_at, r.body.expiresAt);
});

test('token requests need a fresh, genuine signature', async () => {
  const h = harbour();
  const p = await h.phone({ join: false });
  const other = await h.phone({ join: false });

  const unknown = await h.request('POST', '/v1/token', { body: { ...(await p.signed('token')), installId: b64u(new Uint8Array(32)) } });
  assert.equal(unknown.status, 403);
  assert.equal(unknown.body.error, 'install_unknown');

  const forged = { ...(await other.signed('token')), installId: p.installId };
  assert.equal((await h.request('POST', '/v1/token', { body: forged })).status, 403);

  const stale = await p.tokenRequest(h.now - 301);
  assert.equal(stale.status, 403);
  assert.equal(stale.body.serverTime, h.now);

  // A leave signature isn't a token signature.
  const leaveSigned = await p.signed('leave');
  assert.equal((await h.request('POST', '/v1/token', { body: leaveSigned })).status, 403);

  const body = await p.signed('token');
  assert.equal((await h.request('POST', '/v1/token', { body })).status, 200);
  // The same signed time again is a replay.
  h.advance(1);
  const replay = await h.request('POST', '/v1/token', { body });
  assert.equal(replay.status, 403);
  assert.deepEqual(replay.body, { error: 'proof_invalid', serverTime: h.now }, 'so the phone can sign once more with this clock');
});

test('a DER signature (CryptoKit derRepresentation) is accepted too', async () => {
  const h = harbour();
  const p = await h.phone({ join: false });
  const body = await p.signed('token');
  const raw = unb64u(body.signature);
  const int = (b) => {
    let x = b;
    while (x.length > 1 && x[0] === 0 && !(x[1] & 0x80)) x = x.subarray(1);
    if (x[0] & 0x80) x = Uint8Array.of(0, ...x);
    return [0x02, x.length, ...x];
  };
  const seq = [...int(raw.subarray(0, 32)), ...int(raw.subarray(32))];
  body.signature = b64u(Uint8Array.of(0x30, seq.length, ...seq));
  assert.equal((await h.request('POST', '/v1/token', { body })).status, 200);
});

test('bearer tokens: missing, tampered and expired', async () => {
  const h = harbour();
  const p = await h.phone();
  const look = (token) => h.request('POST', '/v1/look', { body: {}, token });
  assert.equal((await look()).body.error, 'token_missing');
  const [v, payload, mac] = p.token.split('.');
  const forged = b64u(new TextEncoder().encode(JSON.stringify({ ...claims(p.token), e: h.now + 99 * 3600 })));
  assert.equal((await look(`${v}.${forged}.${mac}`)).body.error, 'token_invalid');
  assert.equal((await look(`${v}.${payload}.${'A'.repeat(43)}`)).body.error, 'token_invalid');
  h.advance(14 * 3600);
  const expired = await look(p.token);
  assert.equal(expired.status, 401);
  assert.equal(expired.body.error, 'token_expired');
});

test('one live handle per install: a new token ends the old one', async () => {
  const h = harbour({ delay: 300 });
  const p = await h.phone();
  const tag = randomTag();
  const friend = await h.phone();
  await p.anchor({ notes: [{ tag, box: randomBox() }] });
  h.advanceToStep(1200); // counted by now
  const oldToken = p.token;
  const oldHandle = claims(oldToken).h;

  h.advance(60);
  await p.join();
  const handles = h.d1.rows('mooring').map((r) => r.handle);
  assert.ok(!handles.includes(oldHandle), 'the old mooring is gone');
  assert.equal(h.d1.rows('wake').length, 1, 'it was counted, so it leaves a wake');
  assert.equal(h.d1.rows('note').length, 0, 'its notes are gone');
  assert.equal(h.d1.rows('device').length, 2, 'one device row per install');

  const stale = await h.request('PUT', '/v1/mooring', {
    token: oldToken,
    body: { state: 'underWay', harbour: false, expiresAt: h.now + 600 },
  });
  assert.equal(stale.status, 401);
  assert.equal(stale.body.error, 'token_replaced');
  assert.equal((await friend.look({ tags: [tag] })).body.notes[tag], undefined);
});

test('one live handle holds across the noon salt change', async () => {
  const h = harbour({ start: Date.UTC(2026, 11, 12, 11, 0, 0) / 1000 });
  const p = await h.phone();
  const before = claims(p.token).h;
  h.advance(2 * 3600); // 13:00 UTC, a new salt
  await h.noon();
  await p.join();
  const handles = h.d1.rows('mooring').map((r) => r.handle);
  assert.deepEqual(handles, [claims(p.token).h]);
  assert.ok(!handles.includes(before));
  assert.equal(h.d1.rows('salt').length, 2, "yesterday's salt is kept while its tokens can live");
});

test('three tokens a day per install, then 429 until 00:00 UTC', async () => {
  const h = harbour();
  const p = await h.phone({ join: false });
  for (let i = 0; i < 3; i++) {
    h.advance(10);
    assert.equal((await p.tokenRequest()).status, 200);
  }
  h.advance(10);
  const fourth = await p.tokenRequest();
  assert.equal(fourth.status, 429);
  const midnight = Date.UTC(2026, 11, 12) / 1000;
  assert.equal(fourth.body.retryAfter, midnight - h.now);
  assert.equal(fourth.headers.get('Retry-After'), String(midnight - h.now));
  h.advance(midnight - h.now + 5);
  assert.equal((await p.tokenRequest()).status, 200);
  assert.equal(EVENING < midnight, true);
});

test('tokens and leaving find device rows by key, never by scanning the table', async () => {
  const h = harbour();
  const phones = await h.phones(3);
  await phones[0].anchor();
  const logged = h.d1.log.length;
  h.advance(1);
  await phones[0].join(); // ends the old handle
  await phones[1].leave();
  const touched = h.d1.log.slice(logged).filter((sql) => /\bdevice\b/.test(sql));
  assert.ok(touched.length >= 4);
  for (const sql of touched) {
    const plan = h.d1.db.prepare(`EXPLAIN QUERY PLAN ${sql}`).all().map((r) => r.detail);
    assert.ok(!plan.some((d) => /^SCAN device\b/.test(d)), `${sql}\n${plan.join('\n')}`);
  }
});
