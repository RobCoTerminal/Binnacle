// Rate limits and sizes, each with its 429 or 413 or 422, and the harbour
// closing when D1's allowance runs out.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { DbError } from '../src/db.js';
import { harbour, randomBox, randomTag, SQUARE } from './support/harbour.js';

function assertLimited(r, retryAfter) {
  assert.equal(r.status, 429);
  assert.equal(r.body.error, 'rate_limited');
  assert.equal(r.body.retryAfter, retryAfter);
  assert.equal(r.headers.get('Retry-After'), String(retryAfter));
}

test('12 mooring writes an hour, then 429 until the next hour; going dark is exempt', async () => {
  const h = harbour();
  const p = await h.phone();
  for (let i = 0; i < 12; i++) assert.equal((await p.anchor({ expiresAt: h.now + 3600 + i })).status, 200);
  assertLimited(await p.anchor(), 3600 - (h.now % 3600));
  assert.equal((await p.dark()).status, 204);
  h.advance(3600 - (h.now % 3600));
  assert.equal((await p.anchor()).status, 200);
});

test('40 mooring writes per handle, then 429 until the token ends', async () => {
  const h = harbour();
  const p = await h.phone();
  const ends = h.now + 14 * 3600;
  for (let i = 0; i < 40; i++) {
    if (i > 0 && i % 12 === 0) h.advance(3600);
    assert.equal((await p.underWay()).status, 200, `write ${i + 1}`);
  }
  h.advance(3600);
  assertLimited(await p.underWay(), ends - h.now);
  assert.equal((await p.dark()).status, 204);
});

test('10 bring-aboard slots per handle', async () => {
  const h = harbour();
  const p = await h.phone();
  for (let i = 0; i < 10; i++) assert.equal((await p.hail('PUT', randomTag(), '', { ttl: 300 })).status, 201);
  assertLimited(await p.hail('PUT', randomTag(), '', { ttl: 300 }), 14 * 3600);
});

test('5 reports per handle', async () => {
  const h = harbour();
  const p = await h.phone();
  for (let i = 0; i < 5; i++) assert.equal((await p.report({ category: 'other', text: `report ${i}` })).status, 202);
  assertLimited(await p.report({ category: 'other', text: 'one more' }), 14 * 3600);
  assert.equal(h.d1.rows('report').length, 5);
});

test('looks: 6 a minute per handle, in memory only', async () => {
  const h = harbour();
  const p = await h.phone();
  const writesBefore = h.d1.log.filter((sql) => /^\s*(INSERT|UPDATE|DELETE)/i.test(sql)).length;
  for (let i = 0; i < 6; i++) assert.equal((await p.look({})).status, 200);
  assertLimited(await p.look({}), 60);
  h.advance(60);
  assert.equal((await p.look({})).status, 200);
  const writesAfter = h.d1.log.filter((sql) => /^\s*(INSERT|UPDATE|DELETE)/i.test(sql)).length;
  assert.equal(writesAfter, writesBefore, 'looks write nothing to D1');
});

test('polling a slot: 30 a minute per handle', async () => {
  const h = harbour();
  const p = await h.phone();
  const slot = randomTag();
  await p.hail('PUT', slot, '', { ttl: 300 });
  for (let i = 0; i < 30; i++) assert.equal((await p.hail('GET', slot)).status, 200);
  assert.equal((await p.hail('GET', slot)).status, 429);
});

test('install keys: 20 a minute per address, kept only in memory', async () => {
  const h = harbour();
  const headers = { 'CF-Connecting-IP': '198.51.100.7' };
  const key = async () => {
    const k = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign']);
    return Buffer.from(await crypto.subtle.exportKey('raw', k.publicKey)).toString('base64url');
  };
  for (let i = 0; i < 20; i++) assert.equal((await h.request('POST', '/v1/install', { body: { publicKey: await key() }, headers })).status, 201);
  assert.equal((await h.request('POST', '/v1/install', { body: { publicKey: await key() }, headers })).status, 429);
  assert.equal((await h.request('POST', '/v1/install', { body: { publicKey: await key() }, headers: { 'CF-Connecting-IP': '198.51.100.8' } })).status, 201);
});

test('sizes: 4 squares, 24 tags and 2 slots a look; 24 notes; 400-byte boxes; 16 KB bodies', async () => {
  const h = harbour();
  const p = await h.phone();
  const squares = ['1.1', '1.2', '1.3', '1.4', '1.5'];
  assert.equal((await p.look({ squares })).status, 422);
  assert.equal((await p.look({ squares: squares.slice(0, 4) })).status, 200);
  assert.equal((await p.look({ tags: Array.from({ length: 25 }, randomTag) })).status, 422);
  assert.equal((await p.look({ slots: [randomTag(), randomTag(), randomTag()] })).status, 422);
  assert.equal((await p.look({ squares: [SQUARE, SQUARE] })).status, 400);

  const notes = (n, size = 256) => Array.from({ length: n }, () => ({ tag: randomTag(), box: randomBox(size) }));
  assert.equal((await p.anchor({ notes: notes(25) })).status, 422);
  const big = await p.anchor({ notes: notes(1, 401) });
  assert.equal(big.status, 413);
  assert.equal(big.body.error, 'too_large');
  assert.equal((await p.anchor({ notes: notes(24, 400) })).status, 200);
  // 24 live notes and one more is past the crew limit.
  assert.equal((await p.anchor({ notes: notes(1) })).status, 422);

  const huge = await h.request('POST', '/v1/look', { token: p.token, body: JSON.stringify({ tags: [] }).padEnd(17000, ' ') });
  assert.equal(huge.status, 413);
});

test('when D1 is out of its daily allowance the harbour is closed until 00:00 UTC', async () => {
  const h = harbour();
  const p = await h.phone();
  h.d1.failure = new Error('D1_ERROR: Exceeded maximum rows written for the day');
  const r = await p.anchor();
  assert.equal(r.status, 503);
  assert.equal(r.body.error, 'harbour_closed');
  const midnight = 86400 - (h.now % 86400);
  assert.equal(r.body.retryAfter, midnight);
  assert.equal(r.headers.get('Retry-After'), String(midnight));
  // Any other D1 failure is a short wait.
  h.d1.failure = new Error('D1_ERROR: Network connection lost.');
  assert.equal((await p.anchor()).body.retryAfter, 60);
  assert.equal(new DbError(new Error('rows read limit')).exhausted, true);
});

test('CLOSED closes the harbour but never stops leaving', async () => {
  const h = harbour();
  const p = await h.phone();
  h.env.CLOSED = 'true';
  const r = await p.look({});
  assert.equal(r.status, 503);
  assert.equal(r.headers.get('Retry-After'), '3600');
  assert.equal((await p.leave()).status, 204);
});

test('builds below MIN_CLIENT get 426, except to go dark or leave', async () => {
  const h = harbour();
  const p = await h.phone();
  assert.equal((await p.anchor()).status, 200);
  h.env.MIN_CLIENT = '200';
  const r = await p.look({});
  assert.equal(r.status, 426);
  assert.equal(r.body.error, 'upgrade');
  assert.equal((await p.anchor()).status, 426, 'no new state from an old build');
  const newer = await h.request('POST', '/v1/look', { token: p.token, body: {}, headers: { 'Binnacle-Client': '2.0 (200)' } });
  assert.equal(newer.status, 200);
  // An old build can still hide at once.
  assert.equal((await p.dark()).status, 204);
  assert.equal(h.d1.rows('mooring')[0].state, 0, 'dark on the server');
  assert.equal((await p.leave()).status, 204);
});
