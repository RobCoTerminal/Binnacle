// No positions, no identifiers beside what people do, strict bodies, and
// responses that are never cached on the way.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { handleOf, harbour, PUB, randomBox, randomTag, SQUARE } from './support/harbour.js';

const POSITION_FIELDS = ['lat', 'lon', 'lng', 'latitude', 'longitude', 'coordinate', 'location', 'accuracy', 'speed', 'heading', 'course', 'altitude', 'distance', 'bearing', 'time', 'timestamp'];

test('no table has a column for a position, an address or a device', async () => {
  const h = harbour();
  const banned = /lat|lon|lng|coord|position|accuracy|speed|heading|bearing|distance|altitude|ip|agent|address|device_?id|name/i;
  for (const table of Object.keys(h.d1.dump())) {
    for (const { name, type } of h.d1.columns(table)) {
      assert.doesNotMatch(type, /REAL|FLOAT|DOUBLE/i, `${table}.${name} could hold a coordinate`);
      if (!(table === 'report' && name === 'reply_to')) assert.doesNotMatch(name, banned, `${table}.${name}`);
    }
  }
});

test('a write carrying any position field is refused whole, naming the field', async () => {
  const h = harbour();
  const p = await h.phone();
  const before = JSON.stringify(h.d1.dump());
  for (const field of POSITION_FIELDS) {
    const r = await p.anchor({ [field]: 55.9533 });
    assert.equal(r.status, 400, field);
    assert.deepEqual(r.body, { error: 'field_not_allowed', field });
  }
  const nested = await p.anchor({ notes: [{ tag: randomTag(), box: randomBox(), lat: 55.9533 }] });
  assert.deepEqual(nested.body, { error: 'field_not_allowed', field: 'lat' });
  assert.equal(JSON.stringify(h.d1.dump()), before, 'nothing was written');
});

test('looks, reports, tokens, slots and leaving refuse position fields too', async () => {
  const h = harbour();
  const p = await h.phone();
  const slot = randomTag();
  await p.hail('PUT', slot, '', { ttl: 300 });
  const tries = [
    await p.look({ squares: [SQUARE], latitude: 55.95 }),
    await p.look({ place: PUB }), // a look never names a pub
    await p.report({ category: 'safety', text: 'x', location: '55.95,-3.18' }),
    await h.request('POST', '/v1/token', { body: { ...(await p.signed('token')), coordinate: [55.95, -3.18] } }),
    await p.hail('POST', slot, '/ask', { pub: randomBox(32), box: randomBox(), accuracy: 5 }),
    await p.leave({ longitude: -3.18 }),
  ];
  for (const r of tries) {
    assert.equal(r.status, 400);
    assert.equal(r.body.error, 'field_not_allowed');
  }
});

test('going dark takes no body: whatever is sent is ignored, never stored, never refused', async () => {
  const h = harbour();
  const p = await h.phone();
  await p.anchor();
  for (const body of [{ speed: 1.2, latitude: 55.95 }, { tags: ['not a tag', 'not a tag'] }, 'not json']) {
    assert.equal((await p.dark(body)).status, 204);
    await p.anchor();
  }
  await p.dark({ speed: 1.2 });
  const everything = JSON.stringify(h.d1.dump());
  assert.ok(!everything.includes('1.2') && !everything.includes('55.95'));
});

test('with "crew only" a place or square is refused', async () => {
  const h = harbour();
  const p = await h.phone();
  for (const extra of [{ place: PUB }, { square: SQUARE }]) {
    const r = await p.moor({ state: 'anchored', harbour: false, expiresAt: h.now + 3600, ...extra });
    assert.equal(r.status, 400);
    assert.equal(r.body.error, 'field_not_allowed');
  }
});

test('a night of traffic stores no address, user agent, install ID or number with a fraction', async () => {
  const h = harbour();
  const ip = '203.0.113.77';
  const agent = 'Binnacle/1.0 CFNetwork/1500 Darwin/24.0.0';
  const headers = { 'CF-Connecting-IP': ip, 'User-Agent': agent, 'X-Forwarded-For': ip };
  const [a, b, c] = await h.phones(3);
  const tags = [randomTag(), randomTag(), randomTag()];
  for (const [i, p] of [a, b, c].entries()) {
    const r = await h.request('PUT', '/v1/mooring', {
      token: p.token,
      headers,
      body: { state: 'anchored', harbour: true, place: PUB, square: SQUARE, ridingUntil: h.now + 3 * 3600, expiresAt: h.now + 7200, notes: [{ tag: tags[i], box: randomBox() }] },
    });
    assert.equal(r.status, 200);
  }
  await h.request('POST', '/v1/look', { token: a.token, headers, body: { squares: [SQUARE], tags } });
  await h.request('POST', '/v1/report', { token: b.token, headers, body: { category: 'crew', text: 'Someone in my crew.' } });
  const slot = randomTag();
  await a.hail('PUT', slot, '', { ttl: 300 });
  await b.hail('POST', slot, '/ask', { pub: randomBox(32), box: randomBox() });
  h.advance(900);
  await c.dark();

  const dump = h.d1.dump();
  const everything = JSON.stringify(dump);
  assert.ok(!everything.includes(ip));
  assert.ok(!everything.includes(agent));
  for (const p of [a, b, c]) {
    for (const [table, rows] of Object.entries(dump)) {
      if (table === 'install') continue;
      assert.ok(!JSON.stringify(rows).includes(p.installId), `${p.installId} in ${table}`);
    }
  }
  for (const rows of Object.values(dump)) {
    for (const row of rows) {
      for (const [k, v] of Object.entries(row)) if (typeof v === 'number') assert.ok(Number.isInteger(v), `${k}=${v}`);
    }
  }
  // The report keeps a date, not a moment, and nothing about who sent it.
  const [report] = dump.report;
  assert.equal(report.created_at % 86400, 0);
  assert.deepEqual(Object.keys(report).sort(), ['body', 'category', 'created_at', 'id', 'reply_to']);
  assert.ok(!JSON.stringify(report).includes(handleOf(b.token)));
});

test('every response is no-store; every error is JSON with a code', async () => {
  const h = harbour();
  const p = await h.phone();
  const responses = [
    await p.look({}),
    await p.anchor(),
    await p.dark(),
    await p.look({ nonsense: 1 }),
    await h.request('POST', '/v1/look', { body: {} }),
    await h.request('GET', '/v1/look'),
    await h.request('GET', '/v1/nowhere'),
    await h.request('POST', '/v1/look', { token: p.token, body: 'not json' }),
    await h.request('POST', '/v1/look', { token: p.token, body: '[]' }),
  ];
  for (const r of responses) {
    assert.equal(r.headers.get('Cache-Control'), 'no-store');
    if (r.status >= 400) {
      assert.equal(typeof r.body.error, 'string');
      assert.match(r.headers.get('Content-Type'), /application\/json/);
    }
  }
  assert.deepEqual(responses.slice(3).map((r) => r.status), [400, 401, 405, 404, 400, 400]);
});

test('the universal-link file comes from APP_ID, and only once it is set', async () => {
  const h = harbour();
  assert.equal((await h.request('GET', '/.well-known/apple-app-site-association')).status, 404);
  h.env.APP_ID = 'TEAMID1234.com.example.binnacle';
  const r = await h.request('GET', '/.well-known/apple-app-site-association');
  assert.equal(r.status, 200);
  assert.deepEqual(r.body.applinks.details[0].appIDs, ['TEAMID1234.com.example.binnacle']);
  assert.equal(r.body.applinks.details[0].components[0]['/'], '/aboard');
});
