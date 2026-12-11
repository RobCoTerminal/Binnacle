// Crew notes: served only for their exact tag, replaced or deleted only by the
// handle that wrote them. Remove from crew is the block: a dropped tag.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { harbour, PUB, randomBox, randomTag } from './support/harbour.js';

test('a note is served only for its exact tag', async () => {
  const h = harbour();
  const [a, friend, stranger] = await h.phones(3);
  const tag = randomTag();
  const box = randomBox();
  await a.anchor({ notes: [{ tag, box }] });
  assert.deepEqual((await friend.look({ tags: [tag] })).body.notes, { [tag]: box });
  assert.deepEqual((await stranger.look({ tags: [randomTag()] })).body.notes, {});
  // A tag with no live note reads as dark: simply absent.
  await a.dark();
  assert.deepEqual((await friend.look({ tags: [tag] })).body.notes, {});
});

test("only the writer replaces a note; someone else's tag is skipped and named", async () => {
  const h = harbour();
  const [a, b, friend] = await h.phones(3);
  const tag = randomTag();
  const box = randomBox();
  await a.anchor({ notes: [{ tag, box }] });
  const theirs = randomTag();
  const r = await b.anchor({ notes: [{ tag, box: randomBox() }, { tag: theirs, box: randomBox() }] });
  assert.equal(r.status, 200);
  assert.deepEqual(r.body.taken, [tag]);
  // a's note is untouched; the rest of b's write landed.
  assert.equal((await friend.look({ tags: [tag] })).body.notes[tag], box);
  assert.equal(h.d1.rows('mooring').filter((m) => m.state > 0).length, 2);
  assert.ok((await friend.look({ tags: [theirs] })).body.notes[theirs]);
  // a can replace its own.
  const next = randomBox();
  const again = await a.anchor({ notes: [{ tag, box: next }] });
  assert.equal(again.body.taken, undefined);
  assert.equal((await friend.look({ tags: [tag] })).body.notes[tag], next);
});

test('a crew member who writes under your tag first cannot stop you showing yourself', async () => {
  // b reads a's tag for b, so b knows it, and claims it first. a still shows
  // itself to everyone else; only b, who did it, misses a's note.
  const h = harbour();
  const [a, b, c] = await h.phones(3);
  const [forB, forC] = [randomTag(), randomTag()];
  assert.equal((await b.moor({ state: 'anchored', harbour: false, expiresAt: h.now + 3 * 3600, notes: [{ tag: forB, box: randomBox() }] })).status, 200);
  const r = await a.anchor({ notes: [{ tag: forB, box: randomBox() }, { tag: forC, box: randomBox() }] });
  assert.equal(r.status, 200);
  assert.deepEqual(r.body.taken, [forB]);
  assert.ok((await c.look({ tags: [forC] })).body.notes[forC]);
  assert.equal(h.d1.rows('mooring').find((m) => m.place === PUB).state, 2);
});

test('dropTags removes a friend at once; a drop of a tag held by someone else does nothing', async () => {
  const h = harbour();
  const [a, b, friend] = await h.phones(3);
  const [mine, theirs] = [randomTag(), randomTag()];
  await a.anchor({ notes: [{ tag: mine, box: randomBox() }] });
  await b.anchor({ notes: [{ tag: theirs, box: randomBox() }] });
  assert.equal((await a.anchor({ dropTags: [mine, theirs] })).status, 200);
  const left = h.d1.rows('note').map((n) => n.tag);
  assert.deepEqual(left, [theirs]);
  assert.deepEqual((await friend.look({ tags: [mine] })).body.notes, {});
});

test('going dark deletes every note the handle wrote', async () => {
  const h = harbour();
  const p = await h.phone();
  const notes = Array.from({ length: 4 }, () => ({ tag: randomTag(), box: randomBox() }));
  await p.anchor({ notes: notes.slice(0, 2) });
  await p.anchor({ notes: notes.slice(2) });
  assert.equal(h.d1.rows('note').length, 4);
  assert.equal((await p.dark()).status, 204);
  assert.equal(h.d1.rows('note').length, 0);
  assert.equal(h.d1.rows('mooring')[0].tags, '[]');
});

test('a tag can be taken over once its writer has gone', async () => {
  const h = harbour();
  const [a, b] = await h.phones(2);
  const tag = randomTag();
  await a.anchor({ expiresAt: h.now + 600, notes: [{ tag, box: randomBox() }] });
  h.advance(601);
  await h.sweep(); // a's state lapsed, so its note goes
  const r = await b.anchor({ notes: [{ tag, box: randomBox() }] });
  assert.equal(r.status, 200);
  assert.equal(r.body.taken, undefined);
});

test('a note box is opaque base64url of 1–400 bytes', async () => {
  const h = harbour();
  const p = await h.phone();
  for (const box of ['', 'not base64!', 55.95]) {
    assert.equal((await p.anchor({ notes: [{ tag: randomTag(), box }] })).status, 400);
  }
  assert.equal((await p.anchor({ notes: [{ tag: 'short', box: randomBox() }] })).status, 400);
});
