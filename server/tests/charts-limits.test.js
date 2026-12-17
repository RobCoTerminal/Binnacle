// Charts: their own token and identity, never linked to a harbour handle; the
// strict limits per phone and the soft cap for everyone; and how the owner's
// switches and the sweep treat them.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { b64u, unb64u, utf8 } from '../src/bytes.js';
import { attestedDevice, testAuthority } from './support/appattest.js';
import { chartsHarbour, chartsWire, fakeGoogle, NOON, PACIFIC_MIDNIGHT, routes, searches } from './support/google.js';
import { EVENING } from './support/harbour.js';

const SOUND = chartsWire.requests.sound;
const TIMES = chartsWire.requests.times;
const WALK = { ...TIMES, modes: ['walk'] };
const APP_ID = 'TEAMID1234.com.example.binnacle';

const claims = (token) => JSON.parse(new TextDecoder().decode(unb64u(token.split('.')[1])));

function assertLimited(r, retryAfter) {
  assert.equal(r.status, 429, JSON.stringify(r.body));
  assert.deepEqual(r.body, { error: 'rate_limited', retryAfter });
  assert.equal(r.headers.get('Retry-After'), String(retryAfter));
}

function assertSpent(r, retryAfter) {
  assert.equal(r.status, 503, JSON.stringify(r.body));
  assert.deepEqual(r.body, { error: 'charts_spent', retryAfter });
  assert.equal(r.headers.get('Retry-After'), String(retryAfter));
}

test('a charts token is its own identity: no handle, no device MAC, and nothing the harbour holds', async () => {
  const { h } = chartsHarbour();
  const p = await h.phone(); // the harbour, with its own key
  const c = await h.chartsPhone(); // the charts, with another
  assert.ok(c.token.startsWith('c1.'));
  const t = claims(c.token);
  assert.deepEqual(Object.keys(t).sort(), ['e', 'p']);
  assert.equal(unb64u(t.p).length, 32);
  const harbourClaims = claims(p.token);
  assert.ok(![harbourClaims.h, harbourClaims.d].includes(t.p));

  // A charts token made no device row or mooring and left the harbour's handle live.
  assert.equal(h.d1.rows('device').length, 1);
  assert.deepEqual(h.d1.rows('mooring').map((r) => r.handle), [harbourClaims.h]);
  assert.equal((await p.look({})).status, 200);

  // After charts calls, nothing in the charts tables names the handle, the
  // device MAC or either key; the charts ID is the only key there.
  await c.sound(SOUND);
  await c.times(TIMES);
  const rows = JSON.stringify([h.d1.rows('charts_phone'), h.d1.rows('charts_day')]);
  for (const v of [harbourClaims.h, harbourClaims.d, p.installId, c.key.installId]) assert.ok(!rows.includes(v), v);
  assert.deepEqual(h.d1.rows('charts_phone').map((r) => r.id), [t.p]);
  // And the harbour's tables never name the charts ID.
  const { charts_phone: _, charts_day: __, ...harbourTables } = h.d1.dump();
  assert.ok(!JSON.stringify(harbourTables).includes(t.p));
});

test('each token works only where it belongs, and a relabelled one is refused', async () => {
  const { h, google } = chartsHarbour();
  const p = await h.phone();
  const c = await h.chartsPhone();
  const harbourOnCharts = await h.request('POST', '/v1/charts/sound', { body: SOUND, token: p.token });
  assert.equal(harbourOnCharts.status, 401);
  assert.equal(harbourOnCharts.body.error, 'token_invalid');
  const chartsOnHarbour = await h.request('POST', '/v1/look', { body: {}, token: c.token });
  assert.equal(chartsOnHarbour.status, 401);
  assert.equal(chartsOnHarbour.body.error, 'token_invalid');
  for (const forged of [`c1.${p.token.slice(3)}`, `v1.${c.token.slice(3)}`]) {
    const path = forged.startsWith('c1.') ? '/v1/charts/sound' : '/v1/look';
    const r = await h.request('POST', path, { body: forged.startsWith('c1.') ? SOUND : {}, token: forged });
    assert.equal(r.body.error, 'token_invalid', path);
  }
  // A charts token can't be stretched: its expiry is under the MAC.
  const [label, , mac] = c.token.split('.');
  const stretched = b64u(utf8(JSON.stringify({ ...claims(c.token), e: h.now + 99 * 3600 })));
  assert.equal((await h.request('POST', '/v1/charts/sound', { body: SOUND, token: `${label}.${stretched}.${mac}` })).body.error, 'token_invalid');
  assert.equal(google.calls.length, 0);
});

test('a signature for one kind of token never buys the other, even from one key', async () => {
  const { h } = chartsHarbour();
  const p = await h.phone();
  h.advance(1);
  const harbourSigned = await p.signed('token');
  const r = await h.request('POST', '/v1/charts/token', { body: harbourSigned });
  assert.equal(r.status, 403);
  assert.equal(r.body.error, 'proof_invalid');
  const chartsSigned = await p.signed('charts');
  assert.equal((await h.request('POST', '/v1/token', { body: chartsSigned })).body.error, 'proof_invalid');

  // Signed for charts, the same key gets a charts ID that isn't its device
  // MAC, and its harbour handle stays as it was. (The app uses a key of its
  // own for charts all the same, so no row links the two; see harbour-api.md.)
  const ok = await h.request('POST', '/v1/charts/token', { body: chartsSigned });
  assert.equal(ok.status, 200);
  assert.notEqual(claims(ok.body.token).p, claims(p.token).d);
  assert.equal((await p.look({})).status, 200);
  assert.equal(h.d1.rows('mooring').length, 1);
});

test('the night’s charts ID: one for every token that night, a new one after 12:00 UTC, and no token outlasts its night', async () => {
  const { h } = chartsHarbour({ start: Date.UTC(2026, 11, 11, 23, 0, 0) / 1000 });
  const c = await h.chartsPhone({ join: false });
  const first = await c.join();
  assert.equal(first.body.expiresAt, NOON, '23:00 + 14 hours is past the night, so noon');
  const night = claims(c.token).p;
  h.advance(3600);
  await c.join();
  assert.equal(claims(c.token).p, night, 'a new token the same night is the same phone');
  assert.equal(claims(c.token).e, NOON);

  h.advance(NOON - h.now);
  const lapsed = await c.sound(SOUND);
  assert.equal(lapsed.status, 401);
  assert.equal(lapsed.body.error, 'token_expired');
  const next = await c.join();
  assert.notEqual(claims(c.token).p, night);
  assert.equal(next.body.expiresAt, NOON + 14 * 3600);
});

test('per phone: 10 calls a minute, sounds and times together, then 429 until the next minute', async () => {
  const { h, google } = chartsHarbour();
  const c = await h.chartsPhone();
  h.advance(60 - (h.now % 60)); // the top of a minute
  for (let i = 0; i < 5; i++) assert.equal((await c.sound(SOUND)).status, 200);
  h.advance(15);
  for (let i = 0; i < 5; i++) assert.equal((await c.times(WALK)).status, 200);
  assertLimited(await c.sound(SOUND), 45);
  assertLimited(await c.times(WALK), 45);
  assert.equal(google.calls.length, 10, 'the refused calls never reached Google');
  h.advance(45);
  assert.equal((await c.sound(SOUND)).status, 200);
  // Another phone has its own count.
  const other = await h.chartsPhone();
  assert.equal((await other.sound(SOUND)).status, 200);
});

test('per phone: 120 calls a night, then 429 until 12:00 UTC; a new token doesn’t reset it, the night’s turn does', async () => {
  const { h, google } = chartsHarbour({ env: { CHARTS_SEARCHES_A_DAY: '1000' } });
  const c = await h.chartsPhone();
  for (let i = 0; i < 120; i++) {
    if (i > 0 && i % 10 === 0) h.advance(60);
    assert.equal((await c.sound(SOUND)).status, 200, `call ${i + 1}`);
  }
  h.advance(60);
  assertLimited(await c.sound(SOUND), NOON - h.now);
  assertLimited(await c.times(WALK), NOON - h.now);

  // The token lapses at 09:00 UTC; the one after it is the same phone tonight.
  h.advance(Date.UTC(2026, 11, 12, 10, 0, 0) / 1000 - h.now);
  assert.equal((await c.sound(SOUND)).body.error, 'token_expired');
  await c.join();
  assertLimited(await c.sound(SOUND), NOON - h.now);
  assert.equal(searches(google).length, 120);

  // The night turns at 12:00 UTC.
  h.advance(NOON - h.now);
  await c.join();
  assert.equal((await c.sound(SOUND)).status, 200);
});

test('the soft cap for everyone: past it, charts_spent until midnight Pacific, and Google isn’t asked', async () => {
  const { h, google } = chartsHarbour({ env: { CHARTS_SEARCHES_A_DAY: '2', CHARTS_ROUTES_A_DAY: '3' } });
  const [a, b] = [await h.chartsPhone(), await h.chartsPhone()];
  assert.equal((await a.sound(SOUND)).status, 200);
  assert.equal((await b.sound(SOUND)).status, 200);
  const spent = await a.sound(SOUND);
  assertSpent(spent, PACIFIC_MIDNIGHT - h.now);
  assert.deepEqual(spent.body, chartsWire.responses.spent);
  assert.equal(searches(google).length, 2);

  // Routes count one a mode: walking and driving are two.
  assert.equal((await a.times(TIMES)).status, 200);
  assertSpent(await b.times(TIMES), PACIFIC_MIDNIGHT - h.now);
  assert.equal((await b.times(WALK)).status, 200);
  assertSpent(await a.times(WALK), PACIFIC_MIDNIGHT - h.now);
  assert.equal(routes(google).length, 3);

  // Google's day turns at 00:00 Pacific, 08:00 UTC in December.
  h.advance(PACIFIC_MIDNIGHT - h.now);
  assert.equal((await a.sound(SOUND)).status, 200);
  assert.equal((await b.times(TIMES)).status, 200);

  // A cap of 0 stops them at once.
  h.env.CHARTS_SEARCHES_A_DAY = '0';
  assert.equal((await b.sound(SOUND)).body.error, 'charts_spent');
});

test('CLOSED closes the harbour, not the charts or registering a key; MIN_CLIENT holds for both', async () => {
  const { h } = chartsHarbour();
  const p = await h.phone();
  const c = await h.chartsPhone();
  h.env.CLOSED = 'true';
  assert.equal((await p.look({})).status, 503);
  assert.equal((await p.anchor()).status, 503);
  assert.equal((await c.sound(SOUND)).status, 200);
  assert.equal((await c.times(TIMES)).status, 200);
  const fresh = await h.chartsPhone();
  assert.equal((await fresh.sound(SOUND)).status, 200);
  h.env.CLOSED = 'false';

  h.env.MIN_CLIENT = '200';
  const old = await c.sound(SOUND);
  assert.equal(old.status, 426);
  assert.equal(old.body.error, 'upgrade');
  assert.equal((await c.sound(SOUND, { 'Binnacle-Client': '2.0 (200)' })).status, 200);
});

test('under ATTEST=required install keys take no charts tokens; attested keys do, with assertions over "binnacle charts v1"', async () => {
  const authority = await testAuthority(EVENING);
  const google = fakeGoogle(chartsWire.google);
  const { h } = chartsHarbour({ google, env: { ATTEST: 'optional', APP_ID }, attestRoots: [authority.rootDer] });
  const c = await h.chartsPhone({ join: false });
  h.env.ATTEST = 'required';
  const refused = await c.tokenRequest();
  assert.equal(refused.status, 403);
  assert.equal(refused.body.error, 'attest_required');

  const device = await attestedDevice(authority, { appId: APP_ID, now: h.now });
  const ch = await h.request('POST', '/v1/challenge');
  const challenge = unb64u(ch.body.challenge);
  const made = await h.request('POST', '/v1/attest', {
    body: { keyId: b64u(device.keyId), attestation: b64u(await device.attestation(challenge)), challenge: ch.body.challenge },
  });
  assert.equal(made.status, 201);
  const installId = made.body.installId;
  const asserted = async (purpose) =>
    b64u(await device.assertion(utf8(`binnacle ${purpose} v1\0${installId}\0${h.now}`)));
  // An assertion over the harbour's message doesn't buy a charts token.
  const wrong = await h.request('POST', '/v1/charts/token', { body: { installId, time: h.now, assertion: await asserted('token') } });
  assert.equal(wrong.body.error, 'proof_invalid');
  const t = await h.request('POST', '/v1/charts/token', { body: { installId, time: h.now, assertion: await asserted('charts') } });
  assert.equal(t.status, 200, JSON.stringify(t.body));
  const r = await h.request('POST', '/v1/charts/sound', { body: SOUND, token: t.body.token });
  assert.deepEqual(r.body, chartsWire.responses.sound);
});

test('by default only App Attest keys take charts tokens: an install key is refused under ATTEST off or optional, before anything is claimed', async () => {
  const authority = await testAuthority(EVENING);
  const { h, google } = chartsHarbour({ attestRoots: [authority.rootDer] });
  delete h.env.CHARTS_INSTALL_KEYS; // the deployed default: unset
  const c = await h.chartsPhone({ join: false });
  const row = () => h.d1.rows('install').find((r) => r.id === c.key.installId);
  const before = row();
  for (const [ATTEST, APP] of [['off', ''], ['optional', APP_ID]]) {
    for (const setting of [undefined, 'false', 'yes', 'TRUE']) {
      Object.assign(h.env, { ATTEST, APP_ID: APP });
      if (setting === undefined) delete h.env.CHARTS_INSTALL_KEYS;
      else h.env.CHARTS_INSTALL_KEYS = setting;
      h.advance(1);
      const r = await c.tokenRequest();
      assert.equal(r.status, 403, `${ATTEST}, ${setting}: ${JSON.stringify(r.body)}`);
      assert.deepEqual(r.body, { error: 'attest_required' });
    }
  }
  assert.deepEqual(row(), before, 'no signed time or token claimed');
  assert.equal(google.calls.length, 0);
  delete h.env.CHARTS_INSTALL_KEYS;

  // The harbour's own token is untouched: the same key still takes one under optional.
  h.advance(1);
  assert.equal((await c.key.tokenRequest()).status, 200);

  // An App Attest key takes a charts token under optional, with nothing set.
  const device = await attestedDevice(authority, { appId: APP_ID, now: h.now });
  const ch = await h.request('POST', '/v1/challenge');
  const made = await h.request('POST', '/v1/attest', {
    body: { keyId: b64u(device.keyId), attestation: b64u(await device.attestation(unb64u(ch.body.challenge))), challenge: ch.body.challenge },
  });
  assert.equal(made.status, 201);
  const installId = made.body.installId;
  const assertion = b64u(await device.assertion(utf8(`binnacle charts v1\0${installId}\0${h.now}`)));
  const t = await h.request('POST', '/v1/charts/token', { body: { installId, time: h.now, assertion } });
  assert.equal(t.status, 200, JSON.stringify(t.body));
  assert.equal((await h.request('POST', '/v1/charts/sound', { body: SOUND, token: t.body.token })).status, 200);
});

test('CHARTS_INSTALL_KEYS = "true", the owner’s switch for testing, lets install keys take charts tokens, except under ATTEST=required', async () => {
  const { h } = chartsHarbour({ env: { CHARTS_INSTALL_KEYS: 'true' } });
  const c = await h.chartsPhone({ join: false });
  for (const [ATTEST, APP] of [['off', ''], ['optional', APP_ID]]) {
    Object.assign(h.env, { ATTEST, APP_ID: APP });
    h.advance(1);
    const r = await c.tokenRequest();
    assert.equal(r.status, 200, `${ATTEST}: ${JSON.stringify(r.body)}`);
  }
  h.env.ATTEST = 'required';
  h.advance(1);
  assert.deepEqual((await c.tokenRequest()).body, { error: 'attest_required' });
});

test('a call the soft cap refuses still counts against the phone: past charts_spent, its 11th in a minute is rate_limited', async () => {
  const { h, google } = chartsHarbour({ env: { CHARTS_SEARCHES_A_DAY: '0' } });
  const c = await h.chartsPhone();
  h.advance(60 - (h.now % 60)); // the top of a minute
  for (let i = 0; i < 10; i++) assertSpent(await c.sound(SOUND), PACIFIC_MIDNIGHT - h.now);
  assert.deepEqual(
    h.d1.rows('charts_phone').map((r) => [r.in_minute, r.in_night]),
    [[10, 10]],
  );
  assertLimited(await c.sound(SOUND), 60);
  assert.equal(google.calls.length, 0);
  assert.equal(h.d1.rows('charts_day').length, 0, 'the cap was never spent');
});

test('charts tokens share the key’s 3 tokens a UTC day', async () => {
  const { h } = chartsHarbour();
  const c = await h.chartsPhone({ join: false });
  for (let i = 0; i < 3; i++) {
    h.advance(10);
    assert.equal((await c.tokenRequest()).status, 200);
  }
  h.advance(10);
  const midnight = Date.UTC(2026, 11, 12) / 1000;
  assertLimited(await c.tokenRequest(), midnight - h.now);
});

test('the sweep deletes a phone’s counts once its night has turned, and the day’s once Google’s day has', async () => {
  const { h } = chartsHarbour();
  const c = await h.chartsPhone();
  await c.sound(SOUND);
  await c.times(TIMES);
  await h.sweep();
  assert.equal(h.d1.rows('charts_phone').length, 1);
  assert.equal(h.d1.rows('charts_day').length, 2);
  h.advance(PACIFIC_MIDNIGHT - h.now);
  await h.sweep();
  assert.equal(h.d1.rows('charts_day').length, 0);
  assert.equal(h.d1.rows('charts_phone').length, 1);
  h.advance(NOON - h.now);
  await h.sweep();
  assert.equal(h.d1.rows('charts_phone').length, 0);
});

test('Leave, signed with the charts key, deletes it; the night’s counts hold nothing to link and go at noon', async () => {
  const { h } = chartsHarbour();
  const p = await h.phone();
  const c = await h.chartsPhone();
  await c.sound(SOUND);
  assert.equal((await c.key.leave({}, { withToken: false })).status, 204);
  assert.ok(!h.d1.rows('install').some((r) => r.id === c.key.installId), 'the charts key is gone');
  assert.equal(h.d1.rows('install').length, 1, 'the harbour key is untouched');
  assert.equal((await p.look({})).status, 200);
  h.advance(1);
  assert.equal((await c.tokenRequest()).body.error, 'install_unknown');
});
