// Bringing aboard: one ask; only the opener replies and only the asker
// confirms; the slot goes once the opener has read the confirm.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { harbour, randomBox, randomTag } from './support/harbour.js';

async function open(h) {
  const [a, b, c] = await h.phones(3);
  const slot = randomTag();
  assert.equal((await a.hail('PUT', slot, '', { ttl: 300 })).status, 201);
  return { a, b, c, slot };
}

test('the whole exchange, in person', async () => {
  const h = harbour();
  const { a, b, slot } = await open(h);
  const pub = randomBox(32);
  const asked = randomBox(256);
  assert.equal((await b.hail('POST', slot, '/ask', { pub, box: asked })).status, 201);
  let seen = await a.hail('GET', slot);
  assert.deepEqual(seen.body, { ask: { pub, box: asked }, expiresAt: h.now + 300 });

  const replied = randomBox(256);
  assert.equal((await a.hail('POST', slot, '/reply', { box: replied })).status, 201);
  seen = await b.hail('GET', slot);
  assert.equal(seen.body.reply, replied);

  const confirmed = randomBox(64);
  assert.equal((await b.hail('POST', slot, '/confirm', { box: confirmed })).status, 201);
  // B reading the confirm keeps the slot; A reading it ends it.
  assert.equal((await b.hail('GET', slot)).body.confirm, confirmed);
  assert.equal((await a.hail('GET', slot)).body.confirm, confirmed);
  assert.equal(h.d1.rows('hail').length, 0);
  assert.equal((await b.hail('GET', slot)).status, 404);
});

test('a slot is single use, and each side can do only its own part', async () => {
  const h = harbour();
  const { a, b, c, slot } = await open(h);
  const ask = { pub: randomBox(32), box: randomBox() };
  assert.equal((await a.hail('PUT', slot, '', { ttl: 300 })).status, 409);
  assert.equal((await a.hail('POST', slot, '/reply', { box: randomBox() })).status, 409); // nothing asked yet
  assert.equal((await a.hail('POST', slot, '/ask', ask)).body.error, 'not_yours'); // not your own code
  assert.equal((await b.hail('POST', slot, '/ask', ask)).status, 201);
  assert.equal((await c.hail('POST', slot, '/ask', ask)).status, 409); // one ask only
  assert.equal((await c.hail('GET', slot)).status, 403); // a third phone sees nothing
  assert.equal((await b.hail('POST', slot, '/reply', { box: randomBox() })).body.error, 'not_yours');
  assert.equal((await b.hail('POST', slot, '/confirm', { box: randomBox() })).status, 409); // no reply yet
  assert.equal((await a.hail('POST', slot, '/reply', { box: randomBox() })).status, 201);
  assert.equal((await a.hail('POST', slot, '/reply', { box: randomBox() })).status, 409);
  assert.equal((await a.hail('POST', slot, '/confirm', { box: randomBox() })).body.error, 'not_yours');
  assert.equal((await b.hail('POST', slot, '/confirm', { box: randomBox() })).status, 201);
  assert.equal((await b.hail('POST', slot, '/confirm', { box: randomBox() })).status, 409);
});

test('a link slot rides on looks', async () => {
  const h = harbour();
  const [a, b] = await h.phones(2);
  const slot = randomTag();
  assert.equal((await a.hail('PUT', slot, '', { ttl: 900 })).body.expiresAt, h.now + 900);
  await b.hail('POST', slot, '/ask', { pub: randomBox(32), box: randomBox() });
  const look = await a.look({ slots: [slot] });
  assert.ok(look.body.slots[slot].ask);
  // Another phone asking about it in a look learns nothing.
  const [c] = await h.phones(1);
  assert.deepEqual((await c.look({ slots: [slot] })).body.slots, {});
});

test('either side can close a slot; the other then reads it as run out', async () => {
  const h = harbour();
  const { a, b, c, slot } = await open(h);
  await b.hail('POST', slot, '/ask', { pub: randomBox(32), box: randomBox() });
  assert.equal((await c.hail('DELETE', slot)).status, 403);
  assert.equal((await b.hail('DELETE', slot)).status, 204);
  const r = await a.hail('GET', slot);
  assert.equal(r.status, 404);
  assert.equal(r.body.error, 'not_found');
});

test('a slot is 16 bytes and an asker key 32', async () => {
  const h = harbour();
  const { b, slot } = await open(h);
  assert.equal((await b.hail('PUT', 'tooShort', '', { ttl: 300 })).status, 404);
  assert.equal((await b.hail('POST', slot, '/ask', { pub: randomBox(31), box: randomBox() })).status, 400);
});
