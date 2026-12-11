// Leave the harbour: everything for that install goes.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { harbour, randomBox, randomTag, SQUARE } from './support/harbour.js';

test('leaving deletes the install, device row, mooring, notes and slots', async () => {
  const h = harbour({ delay: 300 });
  const [p, other] = await h.phones(2);
  const tag = randomTag();
  await p.anchor({ ridingUntil: h.now + 3 * 3600, notes: [{ tag, box: randomBox() }] });
  const opened = randomTag();
  await p.hail('PUT', opened, '', { ttl: 300 });
  const asked = randomTag();
  await other.hail('PUT', asked, '', { ttl: 900 });
  await p.hail('POST', asked, '/ask', { pub: randomBox(32), box: randomBox() });
  h.advance(900); // counted

  assert.equal((await p.leave()).status, 204); // the handle's own list finds its notes
  const dump = h.d1.dump();
  assert.deepEqual(dump.install.map((r) => r.id), [other.installId]);
  assert.equal(dump.device.length, 1);
  assert.equal(dump.mooring.length, 1);
  assert.equal(dump.note.length, 0);
  assert.equal(dump.hail.length, 0, 'slots it opened and slots it asked are gone');
  assert.equal(dump.wake.length, 1, 'a counted anchor leaves an anonymous wake');
  assert.equal(Object.keys(dump.wake[0]).includes('handle'), false);

  // The token is dead and the install unknown.
  assert.equal((await p.look({ squares: [SQUARE] })).status, 200); // looks need no D1 row
  assert.equal((await p.anchor()).body.error, 'token_invalid');
  assert.equal((await p.tokenRequest()).body.error, 'install_unknown');
});

test('a leave held while offline still goes through after its token lapsed', async () => {
  const h = harbour();
  const p = await h.phone();
  await p.anchor();
  h.advance(3 * 86400);
  assert.equal((await p.leave({}, { withToken: true })).status, 204);
  assert.equal(h.d1.rows('install').length, 0);
});

test('leaving without a token deletes the live handle found through the install', async () => {
  const h = harbour();
  const p = await h.phone();
  await p.anchor({ notes: [{ tag: randomTag(), box: randomBox() }] });
  assert.equal((await p.leave({}, { withToken: false })).status, 204);
  const dump = h.d1.dump();
  assert.equal(dump.install.length + dump.device.length + dump.mooring.length + dump.note.length, 0);
});

test('leaving needs the install key, fresh', async () => {
  const h = harbour();
  const [p, q] = await h.phones(2);
  const forged = { ...(await q.signed('leave')), installId: p.installId };
  assert.equal((await h.request('POST', '/v1/leave', { body: forged })).status, 403);
  const tokenSigned = await p.signed('token'); // a token signature isn't a leave signature
  assert.equal((await h.request('POST', '/v1/leave', { body: tokenSigned })).status, 403);
  assert.equal(h.d1.rows('install').length, 2);
  // Twice is fine: the second finds nothing left.
  assert.equal((await p.leave()).status, 204);
  assert.equal((await p.leave()).status, 204);
});

test('an install key can still leave after App Attest becomes required', async () => {
  const h = harbour({ env: { ATTEST: 'optional', APP_ID: 'TEAMID1234.com.example.binnacle' } });
  const p = await h.phone();
  await p.anchor();
  h.env.ATTEST = 'required';
  assert.equal((await p.tokenRequest(h.now + 1)).body.error, 'attest_required');
  assert.equal((await p.leave()).status, 204);
  assert.equal(h.d1.rows('install').length, 0);
  assert.equal(h.d1.rows('mooring').length, 0);
});

test('tags from an older build are ignored, never a reason to refuse leaving', async () => {
  const h = harbour();
  const p = await h.phone();
  const tag = randomTag();
  await p.anchor({ notes: [{ tag, box: randomBox() }] });
  const junk = [tag, tag, 'not a tag', ...Array.from({ length: 30 }, randomTag)];
  assert.equal((await p.leave({ tags: junk })).status, 204);
  const dump = h.d1.dump();
  assert.equal(dump.install.length + dump.device.length + dump.mooring.length + dump.note.length, 0);
});
