// Every expiry: the caps per write, the riding light's 3 hours, renewals,
// the phone's own 06:00, the sweeps and the noon clear-out.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { handleOf, harbour, OTHER_PUB, PUB, randomBox, randomTag, SQUARE } from './support/harbour.js';

const row = (h) => h.d1.rows('mooring').find((r) => r.state > 0);

test('the server caps each write: an hour under way, 3 hours at anchor', async () => {
  const h = harbour();
  const p = await h.phone();
  let r = await p.underWay({ expiresAt: h.now + 6 * 3600 });
  assert.equal(r.body.expiresAt, h.now + 3600);
  r = await p.anchor({ expiresAt: h.now + 9 * 3600 });
  assert.equal(r.body.expiresAt, h.now + 3 * 3600);
  // The phone's own shorter expiry stands.
  r = await p.anchor({ expiresAt: h.now + 2 * 3600 });
  assert.equal(r.body.expiresAt, h.now + 2 * 3600);
});

test("the phone's 06:00 is kept: nothing outlasts the night it asked for", async () => {
  // 04:30 GMT in December: the phone's 06:00 local is 06:00 UTC, 90 minutes away.
  const h = harbour({ start: Date.UTC(2026, 11, 12, 4, 30) / 1000 });
  const p = await h.phone();
  const sixAm = Date.UTC(2026, 11, 12, 6, 0) / 1000;
  assert.equal((await p.anchor({ expiresAt: sixAm })).body.expiresAt, sixAm);
  // In British Summer Time 06:00 local is 05:00 UTC; the server takes whichever the phone sends.
  const h2 = harbour({ start: Date.UTC(2026, 6, 12, 3, 30) / 1000 });
  const q = await h2.phone();
  const sixBst = Date.UTC(2026, 6, 12, 5, 0) / 1000;
  assert.equal((await q.anchor({ expiresAt: sixBst })).body.expiresAt, sixBst);
});

test('no state outlives its token', async () => {
  const h = harbour();
  const p = await h.phone();
  h.advance(13 * 3600);
  const r = await p.anchor({ expiresAt: h.now + 2 * 3600 });
  assert.equal(r.body.expiresAt, h.now + 3600); // the token's 14 hours end first
});

test('an expiry already past is refused', async () => {
  const h = harbour();
  const p = await h.phone();
  assert.equal((await p.anchor({ expiresAt: h.now })).status, 400);
});

test('a lapsed state is counted until 5–20 minutes after its expiry, like a departure', async () => {
  const h = harbour({ delay: 300 });
  const crowd = await h.phones(3);
  for (const p of crowd) await p.anchor({ expiresAt: h.now + 1800 });
  h.advanceToStep(600);
  const reader = await h.phone();
  assert.equal((await reader.look({ squares: [SQUARE] })).body.squares[SQUARE][PUB].anchored, 'few');
  h.advanceToStep(1200); // at the 30 minutes: lapsed, still counted
  assert.equal((await reader.look({ squares: [SQUARE] })).body.squares[SQUARE][PUB].anchored, 'few');
  h.advanceToStep(300); // past the delay
  assert.deepEqual((await reader.look({ squares: [SQUARE] })).body.squares[SQUARE], {});
  await h.sweep();
  assert.equal(h.d1.rows('mooring').filter((r) => r.state > 0).length, 0, 'cleared once no longer counted');
});

test("a lapse's delay is random, 5–20 minutes, and drawn again at each write", async () => {
  const h = harbour(); // the real random source
  const phones = await h.phones(12);
  for (const p of phones) await p.anchor();
  const after = h.d1.rows('mooring').map((r) => r.counts_until - r.expires_at);
  for (const d of after) assert.ok(d >= 300 && d <= 1200, `delay ${d}`);
  assert.ok(new Set(after).size > 1, 'not all the same');
  // Crew only is never counted, so it lapses at its expiry.
  await phones[0].moor({ state: 'anchored', harbour: false, expiresAt: h.now + 3600 });
  const crewOnly = h.d1.rows('mooring').find((r) => r.handle === handleOf(phones[0].token));
  assert.equal(crewOnly.counts_until, crewOnly.expires_at);
});

// The riding light as the phone sends it: the time it lowers itself.
test('the riding light lowers itself when the phone says, at most 3 hours from a write', async () => {
  const h = harbour();
  const p = await h.phone();
  const raised = h.now;
  let r = await p.anchor({ ridingUntil: raised + 3 * 3600 });
  assert.equal(r.body.ridingUntil, raised + 3 * 3600);
  h.advance(1800);
  r = await p.anchor({ ridingUntil: raised + 3 * 3600 }); // a renewal sends the same time
  assert.equal(r.body.ridingUntil, raised + 3 * 3600);
  r = await p.anchor({ ridingUntil: h.now + 5 * 3600 }); // more than 3 hours is capped
  assert.equal(r.body.ridingUntil, h.now + 3 * 3600);
  h.advance(1800);
  r = await p.anchor(); // lowered
  assert.equal(r.body.ridingUntil, undefined);
  assert.equal(row(h).riding_until, null);
  h.advance(60);
  r = await p.anchor({ ridingUntil: h.now + 3 * 3600 }); // raised again: a new 3 hours
  assert.equal(r.body.ridingUntil, h.now + 3 * 3600);
});

test('a write held back cannot stretch the riding light', async () => {
  // Raised on the phone, then the write waits 50 minutes (offline, or the
  // hour's limit). The light still lowers 3 hours after it went up.
  const h = harbour();
  const p = await h.phone();
  const raised = h.now;
  h.advance(50 * 60);
  const r = await p.anchor({ ridingUntil: raised + 3 * 3600 });
  assert.equal(r.body.ridingUntil, raised + 3 * 3600);
});

test('a write that lands after the light has lowered leaves it down', async () => {
  // Raised and renewed hourly; the last renewal lands a minute after the light
  // lowered, from a phone whose clock runs a few minutes slow.
  const h = harbour();
  const p = await h.phone();
  const until = h.now + 3 * 3600;
  for (let i = 0; i < 3; i++) {
    assert.equal((await p.anchor({ ridingUntil: until, expiresAt: h.now + 2 * 3600 })).body.ridingUntil, until);
    h.advance(3600);
  }
  h.advance(60);
  const r = await p.anchor({ ridingUntil: until, expiresAt: h.now + 2 * 3600 });
  assert.equal(r.body.ridingUntil, undefined);
  assert.equal(row(h).riding_until, null);
});

test('the riding light ends with the anchor, and only flies at anchor', async () => {
  const h = harbour();
  const p = await h.phone();
  await p.anchor({ ridingUntil: h.now + 3 * 3600 });
  assert.equal((await p.underWay({ ridingUntil: h.now + 3 * 3600 })).status, 422);
  assert.equal((await p.anchor({ ridingUntil: 'soon' })).status, 400);
  // Weighing anchor ends it.
  await p.dark();
  assert.equal(h.d1.rows('mooring')[0].riding_until, null);
  // Anchoring at another pub with the light up: the phone's new 3 hours.
  await p.anchor({ ridingUntil: h.now + 3 * 3600 });
  h.advance(600);
  const moved = (await p.anchor({ ridingUntil: h.now + 3 * 3600, place: OTHER_PUB })).body.ridingUntil;
  assert.equal(moved, h.now + 3 * 3600);
});

test('a renewal keeps counts_from and leaves no wake; a change of pub, state or Seen by does', async () => {
  const h = harbour({ delay: 300 });
  const p = await h.phone();
  await p.anchor();
  const from = row(h).counts_from;
  h.advance(900); // counted now
  await p.anchor({ expiresAt: h.now + 2 * 3600 });
  assert.equal(row(h).counts_from, from);
  assert.equal(h.d1.rows('wake').length, 0);
  await p.anchor({ place: OTHER_PUB });
  assert.equal(row(h).counts_from, h.now + 300);
  assert.equal(h.d1.rows('wake').length, 1);
  h.advance(900);
  await p.moor({ state: 'anchored', harbour: false, expiresAt: h.now + 3600 }); // crew only now
  assert.equal(h.d1.rows('wake').length, 2);
  assert.equal(row(h).place, null);
});

test('a renewal writes one row: no notes, and no indexed column', async () => {
  const h = harbour();
  const [p, friend] = await h.phones(2);
  const tags = [randomTag(), randomTag(), randomTag()];
  await p.anchor({ expiresAt: h.now + 2 * 3600, notes: tags.map((tag) => ({ tag, box: randomBox() })) });
  const before = h.d1.dump().note;
  h.advance(3600);
  const logged = h.d1.log.length;
  assert.equal((await p.anchor({ expiresAt: h.now + 2 * 3600 })).status, 200);
  const writes = h.d1.log.slice(logged).filter((sql) => /^\s*(INSERT|UPDATE|DELETE)/i.test(sql));
  assert.equal(writes.length, 1, writes.join('\n'));
  assert.match(writes[0], /UPDATE mooring SET riding_until/);
  for (const column of ['harbour', 'place', 'square']) assert.doesNotMatch(writes[0], new RegExp(`\\b${column} =`));
  assert.deepEqual(h.d1.dump().note, before, 'the notes are as they were');
  // Past the first expiry, the notes are still served: the state is live.
  h.advance(3600 + 60);
  const seen = await friend.look({ tags });
  assert.deepEqual(Object.keys(seen.body.notes).sort(), [...tags].sort());
});

test('a change of state deletes the notes it does not resend', async () => {
  const h = harbour();
  const [p, friend] = await h.phones(2);
  const [kept, resent] = [randomTag(), randomTag()];
  await p.anchor({
    expiresAt: h.now + 2 * 3600,
    notes: [
      { tag: kept, box: randomBox() },
      { tag: resent, box: randomBox() },
    ],
  });
  await p.underWay({ expiresAt: h.now + 40 * 60, notes: [{ tag: resent, box: randomBox() }] });
  assert.deepEqual(h.d1.rows('note').map((n) => n.tag), [resent]);
  assert.deepEqual(Object.keys((await friend.look({ tags: [kept, resent] })).body.notes), [resent]);
});

test('notes are served only while their state is live, and swept after', async () => {
  const h = harbour({ delay: 300 });
  const [p, friend] = await h.phones(2);
  const tag = randomTag();
  await p.anchor({ expiresAt: h.now + 1800, notes: [{ tag, box: randomBox() }] });
  assert.equal(Object.keys((await friend.look({ tags: [tag] })).body.notes).length, 1);
  h.advance(1800);
  assert.deepEqual((await friend.look({ tags: [tag] })).body.notes, {}, 'lapsed: not served, before any sweep');
  await h.sweep();
  assert.equal(h.d1.rows('note').length, 0);
});

test('the sweep clears lapsed states and deletes what has lapsed', async () => {
  const h = harbour({ delay: 300 });
  const [a, b] = await h.phones(2);
  const tag = randomTag();
  await a.anchor({ expiresAt: h.now + 1800, notes: [{ tag, box: randomBox() }] });
  await b.dark(); // nothing to end, still 204
  const slot = randomTag();
  assert.equal((await b.hail('PUT', slot, '', { ttl: 300 })).status, 201);
  h.advanceToStep(2400);
  await h.sweep();
  const moored = h.d1.rows('mooring').find((r) => r.handle === handleOf(a.token));
  assert.equal(moored.state, 0);
  assert.equal(moored.place, null);
  assert.equal(moored.square, null);
  assert.equal(h.d1.rows('note').length, 0);
  assert.equal(h.d1.rows('hail').length, 0);
  assert.equal(h.d1.rows('mooring').length, 2, 'the rows stay, empty, while their tokens live');

  // When the tokens end, their rows and device rows go.
  h.advance(14 * 3600);
  await h.sweep();
  assert.equal(h.d1.rows('mooring').length, 0);
  assert.equal(h.d1.rows('device').length, 0);
});

test('the sweep deletes wakes once their time is past', async () => {
  const h = harbour({ delay: 300 });
  const p = await h.phone();
  await p.anchor();
  h.advance(900);
  await p.dark();
  assert.equal(h.d1.rows('wake').length, 1);
  h.advanceToStep(300);
  await h.sweep();
  assert.equal(h.d1.rows('wake').length, 0);
});

test("yesterday's salt goes once no token made with it can be live", async () => {
  const h = harbour({ start: Date.UTC(2026, 11, 12, 11, 0) / 1000 });
  await h.phone(); // makes the salt for the day before noon
  h.advance(3600); // 12:00
  await h.noon();
  assert.equal(h.d1.rows('salt').length, 2);
  h.advance(13 * 3600 + 50 * 60); // 01:50 next day
  await h.sweep();
  assert.equal(h.d1.rows('salt').length, 2);
  h.advance(10 * 60); // 02:00: 14 hours after the change
  await h.sweep();
  assert.equal(h.d1.rows('salt').length, 1);
});

test('the noon clear-out: reports after 90 days, installs unused for 180 days', async () => {
  const h = harbour();
  const p = await h.phone();
  await p.report({ category: 'other', text: 'A test report.' });
  h.advance(91 * 86400);
  await h.noon();
  assert.equal(h.d1.rows('report').length, 0);
  assert.equal(h.d1.rows('install').length, 1);
  h.advance(90 * 86400);
  await h.noon();
  assert.equal(h.d1.rows('install').length, 0);
});

test('a bring-aboard slot lives for its ttl', async () => {
  const h = harbour();
  const [a, b] = await h.phones(2);
  const slot = randomTag();
  assert.equal((await a.hail('PUT', slot, '', { ttl: 900 })).body.expiresAt, h.now + 900);
  h.advance(901);
  const late = await b.hail('POST', slot, '/ask', { pub: randomBox(32), box: randomBox(64) });
  assert.equal(late.status, 404);
  assert.equal((await a.hail('PUT', slot, '', { ttl: 120 })).status, 400);
});
