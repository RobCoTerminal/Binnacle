// What strangers see: words, never integers, nothing below three, from a
// random 5–20 minutes after arriving until 5–20 minutes after leaving, as of
// the step's start, and cached per square and step.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { anchoredWord, headingWord, parseSquare } from '../src/counts.js';
import { harbour, OTHER_PUB, PUB, SQUARE } from './support/harbour.js';

const SQUARE_QUERY = /FROM mooring\s+WHERE square IN/;

async function crowd(h, n, write) {
  const phones = await h.phones(n);
  for (const p of phones) assert.equal((await write(p)).status, 200);
  return phones;
}

test('buckets are words, and nothing below three', () => {
  assert.deepEqual([0, 1, 2, 3, 5, 6, 40].map(anchoredWord), ['nothing', 'nothing', 'nothing', 'few', 'few', 'several', 'several']);
  assert.deepEqual([0, 2, 3, 5, 6].map(headingWord), ['nothing', 'nothing', 'some', 'some', 'several']);
});

test('map squares are zoom-12 tiles with one spelling', () => {
  assert.deepEqual(parseSquare('2025.1268'), { key: '2025.1268', n: 2025 * 4096 + 1268 });
  for (const bad of ['4096.1', '1.-1', '01.2', '1.2.3', '1,2', ' 1.2', 1.2, '55.9533']) assert.equal(parseSquare(bad), null, String(bad));
});

test('a place is listed only from three people, in words', async () => {
  const h = harbour({ delay: 300 });
  await crowd(h, 2, (p) => p.anchor());
  await crowd(h, 3, (p) => p.underWay({ place: OTHER_PUB }));
  h.advanceToStep(1200);
  const reader = await h.phone();
  let r = await reader.look({ squares: [SQUARE] });
  assert.equal(r.status, 200);
  assert.deepEqual(r.body.squares[SQUARE], { [OTHER_PUB]: { anchored: 'nothing', heading: 'some', riding: false } });

  await crowd(h, 1, (p) => p.anchor());
  await crowd(h, 3, (p) => p.underWay({ place: OTHER_PUB }));
  h.advanceToStep(1200);
  r = await reader.look({ squares: [SQUARE] });
  assert.deepEqual(r.body.squares[SQUARE], {
    [PUB]: { anchored: 'few', heading: 'nothing', riding: false },
    [OTHER_PUB]: { anchored: 'nothing', heading: 'several', riding: false },
  });
  // No integers about people anywhere in the answer.
  assert.doesNotMatch(JSON.stringify(r.body.squares), /:\s*\d/);
});

test('six or more at anchor read "several"', async () => {
  const h = harbour({ delay: 300 });
  await crowd(h, 6, (p) => p.anchor());
  h.advanceToStep(1200);
  const r = await (await h.phone()).look({ squares: [SQUARE] });
  assert.equal(r.body.squares[SQUARE][PUB].anchored, 'several');
});

test('a person counts only from counts_from, a random 5–20 minutes after the write', async () => {
  const h = harbour(); // real randomness
  const phones = await crowd(h, 12, (p) => p.anchor());
  const written = h.now;
  for (const row of h.d1.rows('mooring').filter((r) => r.state > 0)) {
    assert.ok(row.counts_from - written >= 300 && row.counts_from - written <= 1200, `delay ${row.counts_from - written}`);
  }
  // Before anyone's delay has run, nothing shows.
  h.advance(290);
  const reader = await h.phone();
  assert.deepEqual((await reader.look({ squares: [SQUARE] })).body.squares[SQUARE], {});
  // After the longest delay, everyone does.
  h.advanceToStep(1200);
  assert.equal((await reader.look({ squares: [SQUARE] })).body.squares[SQUARE][PUB].anchored, 'several');
  assert.equal(phones.length, 12);
});

test('leaving keeps a wake, counted until its counts_until, then gone', async () => {
  const h = harbour({ delay: 1200 });
  const phones = await crowd(h, 3, (p) => p.anchor());
  h.advanceToStep(1200);
  const reader = await h.phone();
  assert.equal((await reader.look({ squares: [SQUARE] })).body.squares[SQUARE][PUB].anchored, 'few');

  const left = h.now;
  assert.equal((await phones[0].dark()).status, 204);
  const [wake] = h.d1.rows('wake');
  assert.equal(wake.counts_until, left + 1200);
  assert.equal(Object.keys(wake).includes('handle'), false);
  // Still three while the wake lasts...
  h.advanceToStep(1);
  assert.equal((await reader.look({ squares: [SQUARE] })).body.squares[SQUARE][PUB]?.anchored, 'few');
  // ...then two, which is nothing to report.
  h.advanceToStep(1200);
  assert.deepEqual((await reader.look({ squares: [SQUARE] })).body.squares[SQUARE], {});
});

test('a wake lasts a random 5–20 minutes', async () => {
  const h = harbour(); // real randomness
  const phones = await crowd(h, 12, (p) => p.anchor());
  h.advanceToStep(1200);
  const left = h.now;
  for (const p of phones) assert.equal((await p.dark()).status, 204);
  const wakes = h.d1.rows('wake');
  assert.equal(wakes.length, 12);
  for (const w of wakes) assert.ok(w.counts_until - left >= 300 && w.counts_until - left <= 1200, `wake ${w.counts_until - left}`);
});

test('"crew only" is never counted and never tells the server the pub', async () => {
  const h = harbour({ delay: 300 });
  await crowd(h, 4, (p) => p.moor({ state: 'anchored', harbour: false, expiresAt: h.now + 3600 }));
  for (const row of h.d1.rows('mooring')) {
    assert.equal(row.place, null);
    assert.equal(row.square, null);
  }
  h.advanceToStep(1200);
  assert.deepEqual((await (await h.phone()).look({ squares: [SQUARE] })).body.squares[SQUARE], {});
});

// The riding light as the phone sends it: when it lowers itself, 3 hours on.
const lit = (h) => ({ ridingUntil: h.now + 3 * 3600 });

test('the riding light shows only with three or more anchored', async () => {
  const h = harbour({ delay: 300 });
  const [raised] = await crowd(h, 1, (p) => p.anchor(lit(h)));
  await crowd(h, 1, (p) => p.anchor());
  h.advanceToStep(1200);
  const reader = await h.phone();
  // Two anchored, one light: nothing at all.
  assert.deepEqual((await reader.look({ squares: [SQUARE] })).body.squares[SQUARE], {});
  await crowd(h, 1, (p) => p.anchor());
  h.advanceToStep(1200);
  assert.deepEqual((await reader.look({ squares: [SQUARE] })).body.squares[SQUARE][PUB], { anchored: 'few', heading: 'nothing', riding: true });
  // Lowered: gone from the next step's answer.
  assert.equal((await raised.anchor()).status, 200);
  h.advanceToStep(1);
  assert.equal((await reader.look({ squares: [SQUARE] })).body.squares[SQUARE][PUB].riding, false);
});

test('a wake never carries a riding light', async () => {
  const h = harbour({ delay: 1200 });
  const [raised] = await crowd(h, 1, (p) => p.anchor(lit(h)));
  await crowd(h, 2, (p) => p.anchor());
  h.advanceToStep(1200);
  await raised.dark();
  h.advanceToStep(1);
  const r = await (await h.phone()).look({ squares: [SQUARE] });
  assert.deepEqual(r.body.squares[SQUARE][PUB], { anchored: 'few', heading: 'nothing', riding: false });
});

test('the riding light needs three live anchors: wakes still counted do not light it', async () => {
  // One light, two others counted; the two go dark. For the next 20 minutes the
  // count still reads "a few", but only one person is there, so no light.
  const h = harbour({ delay: 1200 });
  await crowd(h, 1, (p) => p.anchor(lit(h)));
  const others = await crowd(h, 2, (p) => p.anchor());
  h.advanceToStep(1200);
  const reader = await h.phone();
  assert.equal((await reader.look({ squares: [SQUARE] })).body.squares[SQUARE][PUB].riding, true);
  for (const p of others) await p.dark();
  h.advanceToStep(1);
  assert.equal(h.d1.rows('wake').length, 2);
  assert.deepEqual((await reader.look({ squares: [SQUARE] })).body.squares[SQUARE][PUB], { anchored: 'few', heading: 'nothing', riding: false });
});

test('the riding light needs three live anchors: lapsed states still counted do not light it', async () => {
  const h = harbour({ delay: 1200 });
  await crowd(h, 1, (p) => p.anchor(lit(h)));
  await crowd(h, 2, (p) => p.anchor({ expiresAt: h.now + 1800 }));
  h.advanceToStep(1800); // the two have lapsed, and are counted for 20 minutes more
  const r = await (await h.phone()).look({ squares: [SQUARE] });
  assert.deepEqual(r.body.squares[SQUARE][PUB], { anchored: 'few', heading: 'nothing', riding: false });
});

test('one person alone cannot light an empty pub with their own comings and goings', async () => {
  // Anchored with the light, then crew only and back, twice, through the normal
  // switches: each change leaves an anchored wake counted for 20 minutes. Three
  // "anchored" rows, one person, so a count of "a few" but never the light.
  let queue = [];
  const h = harbour({ delay: () => queue.shift() ?? 1200 });
  const p = await h.phone();
  const write = async (body) => {
    queue = [300, 1200, 1200]; // counts_from, counts_until, a wake's end
    assert.equal((await body()).status, 200);
  };
  await write(() => p.anchor(lit(h)));
  for (let i = 0; i < 2; i++) {
    h.advance(300); // counted
    await write(() => p.moor({ state: 'anchored', harbour: false, expiresAt: h.now + 3600 }));
    await write(() => p.anchor(lit(h)));
  }
  h.advance(300);
  h.advanceToStep(0);
  assert.equal(h.d1.rows('wake').length, 2);
  const answer = (await (await h.phone()).look({ squares: [SQUARE] })).body.squares[SQUARE][PUB];
  assert.deepEqual(answer, { anchored: 'few', heading: 'nothing', riding: false });
});

test('answers are as of the step and cached per square and step', async () => {
  const h = harbour({ delay: 300 });
  await crowd(h, 3, (p) => p.anchor());
  h.advanceToStep(1200);
  const readers = await h.phones(3);

  const first = await readers[0].look({ squares: [SQUARE, '2026.1268'] });
  assert.equal(first.body.step, h.now - (h.now % 600));
  assert.equal(first.body.nextStep, first.body.step + 600);
  assert.deepEqual(first.body.squares['2026.1268'], {});
  assert.equal(h.d1.ran(SQUARE_QUERY), 1); // both squares in one query
  assert.equal(h.cache.puts, 2);
  const cached = [...h.cache.store.keys()];
  assert.deepEqual(cached.sort(), [
    `https://harbour.example.test/_cache/v1/2025.1268/${first.body.step}`,
    `https://harbour.example.test/_cache/v1/2026.1268/${first.body.step}`,
  ]);

  // More arrive mid-step; within the step nobody's answer changes, and D1 isn't asked again.
  await crowd(h, 3, (p) => p.anchor());
  h.advance(400); // past their delay, same step
  const again = await readers[1].look({ squares: [SQUARE] });
  assert.deepEqual(again.body.squares[SQUARE], first.body.squares[SQUARE]);
  assert.equal(h.d1.ran(SQUARE_QUERY), 1);

  // Another isolate in the same location reads the Cache API, not D1.
  h.restart();
  const third = await readers[2].look({ squares: [SQUARE] });
  assert.deepEqual(third.body.squares[SQUARE], first.body.squares[SQUARE]);
  assert.equal(h.d1.ran(SQUARE_QUERY), 1);
  assert.ok(h.cache.hits >= 1);

  // The next step asks again and sees them.
  h.advanceToStep(1);
  const next = await readers[0].look({ squares: [SQUARE] });
  assert.equal(next.body.squares[SQUARE][PUB].anchored, 'several');
  assert.equal(h.d1.ran(SQUARE_QUERY), 2);
});

test('the cache keeps an answer until the next step plus 60 seconds', async () => {
  const h = harbour({ delay: 300 });
  const reader = await h.phone();
  h.advance(100);
  await reader.look({ squares: [SQUARE] });
  const [entry] = h.cache.store.values();
  const step = h.now - (h.now % 600);
  assert.equal(entry.expires, step + 600 + 60);
});

test('a look without squares asks D1 nothing about squares', async () => {
  const h = harbour();
  const reader = await h.phone();
  const r = await reader.look({});
  assert.equal(r.status, 200);
  assert.deepEqual(r.body.squares, {});
  assert.equal(h.d1.ran(SQUARE_QUERY), 0);
});

test('answers per square are independent: each square has its own places', async () => {
  const h = harbour({ delay: 300 });
  await crowd(h, 3, (p) => p.anchor({ square: '2026.1268', place: OTHER_PUB }));
  h.advanceToStep(1200);
  const r = await (await h.phone()).look({ squares: [SQUARE, '2026.1268'] });
  assert.deepEqual(r.body.squares[SQUARE], {});
  assert.deepEqual(Object.keys(r.body.squares['2026.1268']), [OTHER_PUB]);
});
