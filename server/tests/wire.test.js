// The wire both sides build to: tests/fixtures/wire.json holds the bodies the
// phone's core encodes (BinnacleCore's HarbourWireTests check that it does,
// byte for byte), and here the server must take every one of them, answer as
// the file says, and send no error code the file doesn't list.

import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { test } from 'node:test';
import { EVENING, harbour } from './support/harbour.js';

const wire = JSON.parse(readFileSync(new URL('./fixtures/wire.json', import.meta.url), 'utf8'));
const req = wire.requests;

test('the fixture is for the test harbour\'s evening', () => {
  assert.equal(wire.now, EVENING);
});

test('every error code the server can send is one the phone knows', () => {
  const src = new URL('../src/', import.meta.url);
  const codes = new Set();
  for (const file of readdirSync(src).filter((f) => f.endsWith('.js'))) {
    const text = readFileSync(new URL(file, src), 'utf8');
    // fail(<status>, <code expression>): every quoted word in the expression.
    for (const m of text.matchAll(/fail\(\s*\d{3},\s*([^,)]+)/g)) {
      for (const q of m[1].matchAll(/'([a-z_]+)'/g)) codes.add(q[1]);
    }
  }
  assert.deepEqual([...codes].sort(), wire.errorCodes);
});

test("the phone's writes are taken as they are and answered as the file says", async () => {
  const h = harbour({ delay: 300 });
  const [p, friend] = await h.phones(2);
  const moored = await p.moor(req.mooring);
  assert.equal(moored.status, 200, JSON.stringify(moored.body));
  assert.deepEqual(moored.body, wire.responses.mooring);
  const crewOnly = await friend.moor(req.mooringCrewOnly);
  assert.equal(crewOnly.status, 200, JSON.stringify(crewOnly.body));
  assert.deepEqual(crewOnly.body, wire.responses.mooringCrewOnly);
  // The same note from someone else is skipped and named, as the phone reads it.
  const squat = await friend.moor({ ...req.mooringCrewOnly, notes: req.mooring.notes });
  assert.deepEqual(Object.keys(squat.body).sort(), Object.keys(wire.responses.taken).sort());
  assert.deepEqual(squat.body.taken, wire.responses.taken.taken);

  const looked = await friend.look(req.look);
  assert.equal(looked.status, 200);
  assert.deepEqual(Object.keys(looked.body).sort(), ['nextStep', 'notes', 'slots', 'squares', 'step']);
  assert.equal(looked.body.notes[req.mooring.notes[0].tag], req.mooring.notes[0].box);
});

test("the phone's report fits however it was written: 2,000 code points, cut at a whole character", async () => {
  const h = harbour();
  const p = await h.phone();
  assert.ok([...req.report.text].length <= 2000);
  assert.equal((await p.report(req.report)).status, 202);
  // 300 Scotland flags would be 2,100 code points, which the phone never sends.
  const flag = [...req.report.text].slice(0, 7).join('');
  assert.equal((await p.report({ ...req.report, text: flag.repeat(300) })).status, 413);
});

test("the phone's bring-aboard bodies are taken as they are", async () => {
  const h = harbour();
  const [a, b] = await h.phones(2);
  const slot = req.look.slots[0];
  assert.equal((await a.hail('PUT', slot, '', req.hailOpen)).status, 201);
  assert.equal((await b.hail('POST', slot, '/ask', req.hailAsk)).status, 201);
  assert.equal((await a.hail('POST', slot, '/reply', req.hailBox)).status, 201);
  assert.equal((await b.hail('POST', slot, '/confirm', req.hailBox)).status, 201);
});

test('token and leave bodies have the fields the phone sends, and a refused time carries the clock', async () => {
  const h = harbour();
  const p = await h.phone({ join: false });
  assert.deepEqual(Object.keys(await p.signed('token')).sort(), Object.keys(req.token).sort());
  assert.deepEqual(Object.keys(await p.signed('leave')).sort(), Object.keys(req.leave).sort());
  const stale = await p.tokenRequest(h.now - 600);
  assert.equal(stale.status, 403);
  const example = wire.errors.find((e) => e.error === 'proof_invalid');
  assert.deepEqual(Object.keys(stale.body).sort(), Object.keys(example).sort());
  assert.equal(stale.body.serverTime, h.now);
  // Signed again with the server's clock, it goes through.
  assert.equal((await p.tokenRequest(stale.body.serverTime)).status, 200);
});
