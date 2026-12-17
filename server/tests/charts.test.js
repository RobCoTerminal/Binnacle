// Charts: the Worker as Google's only client (docs/google.md). Google is a
// stand-in here (tests/support/google.js): these tests see each request exactly
// as the Worker built it, and play Google's answers and failures.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { googleDay, ROUTES_URL, SEARCH_URL, tileBounds } from '../src/google.js';
import { capOf } from '../src/charts.js';
import { CHARTS_FILES, CHARTS_SHARED_FILES, codesIn, HARBOUR_ONLY_CODES } from './support/codes.js';
import { chartsHarbour, chartsWire, fakeGoogle, GOOGLE_KEY, googleError, PACIFIC_MIDNIGHT, routes, searches } from './support/google.js';
import { EVENING } from './support/harbour.js';

const SOUND = chartsWire.requests.sound;
const TIMES = chartsWire.requests.times;

// Every charts answer is no-store, and every error is JSON with a code from charts.json.
function checked(r) {
  assert.equal(r.headers.get('Cache-Control'), 'no-store');
  if (r.status >= 400) {
    assert.match(r.headers.get('Content-Type'), /application\/json/);
    assert.ok(chartsWire.errorCodes.includes(r.body.error), `${r.body.error} isn't in charts.json`);
  }
  return r;
}

// Everything the console was given while `fn` ran.
async function console_(fn) {
  const said = [];
  const saved = {};
  for (const level of ['log', 'info', 'warn', 'error', 'debug']) {
    saved[level] = console[level];
    console[level] = (...args) => said.push(args.map(String).join(' '));
  }
  try {
    await fn();
  } finally {
    Object.assign(console, saved);
  }
  return said;
}

test('the fixture is for the test harbour’s evening', () => {
  assert.equal(chartsWire.now, EVENING);
});

test('a sounding is the one Text Search call, built by the Worker from the square', async () => {
  const { h, google } = chartsHarbour();
  const c = await h.chartsPhone();
  assert.equal(checked(await c.sound(SOUND)).status, 200);
  assert.equal(google.calls.length, 1);
  const [call] = google.calls;
  assert.equal(call.url, 'https://places.googleapis.com/v1/places:searchText');
  assert.equal(call.method, 'POST');
  assert.deepEqual(call.headers, {
    'Content-Type': 'application/json',
    'X-Goog-Api-Key': GOOGLE_KEY,
    'X-Goog-FieldMask':
      'places.id,places.displayName,places.location,places.rating,places.userRatingCount,' +
      'places.currentOpeningHours.openNow,places.currentOpeningHours.nextCloseTime,places.currentOpeningHours.nextOpenTime,' +
      'places.businessStatus,places.primaryType,places.types,places.shortFormattedAddress,places.googleMapsUri,' +
      'places.attributions,nextPageToken',
  });
  assert.deepEqual(call.body, {
    textQuery: 'pub',
    includedType: 'pub',
    strictTypeFiltering: false,
    openNow: true,
    rankPreference: 'DISTANCE',
    pageSize: 20,
    locationRestriction: { rectangle: tileBounds({ z: 15, x: 16095, y: 10207 }) },
  });
  // The tile 15/16095/10207, in Leith: south-west to north-east.
  const { low, high } = call.body.locationRestriction.rectangle;
  assert.equal(low.longitude, (16095 / 2 ** 15) * 360 - 180);
  assert.equal(high.longitude, (16096 / 2 ** 15) * 360 - 180);
  assert.ok(Math.abs(low.latitude - 55.9737982) < 1e-7 && Math.abs(high.latitude - 55.9799454) < 1e-7);
  for (const p of chartsWire.google.search.places) {
    assert.ok(p.location.latitude > low.latitude && p.location.latitude < high.latitude);
    assert.ok(p.location.longitude > low.longitude && p.location.longitude < high.longitude);
  }
  assert.ok(call.signal instanceof AbortSignal, 'Google is given a deadline');

  // Closed places too, when the phone asks for them.
  await c.sound({ ...SOUND, openNow: false });
  assert.equal(google.calls[1].body.openNow, false);
});

test('the field mask never asks for reviews or any Atmosphere field', async () => {
  const { h, google } = chartsHarbour();
  const c = await h.chartsPhone();
  await c.sound(SOUND);
  await c.times(TIMES);
  const atmosphere =
    /review|serves|routingSummar|editorial|generative|outdoor|liveMusic|goodFor|allows|reservable|restroom|menuFor|parking|payment|accessibility|priceLevel|priceRange|delivery|dineIn|takeout|curbside/i;
  for (const call of google.calls) {
    for (const field of call.headers['X-Goog-FieldMask'].split(',')) assert.doesNotMatch(field, atmosphere);
    assert.ok(!call.headers['X-Goog-FieldMask'].includes('*'), 'no wildcard');
  }
});

test('times are computeRoutes calls, one per mode, to the place by its ID', async () => {
  const { h, google } = chartsHarbour();
  const c = await h.chartsPhone();
  const r = checked(await c.times(TIMES));
  assert.equal(r.status, 200, JSON.stringify(r.body));
  assert.deepEqual(r.body, chartsWire.responses.times);
  assert.equal(google.calls.length, 2);
  const byMode = Object.fromEntries(google.calls.map((call) => [call.body.travelMode, call]));
  for (const call of google.calls) {
    assert.equal(call.url, 'https://routes.googleapis.com/directions/v2:computeRoutes');
    assert.equal(call.method, 'POST');
    assert.deepEqual(call.headers, {
      'Content-Type': 'application/json',
      'X-Goog-Api-Key': GOOGLE_KEY,
      'X-Goog-FieldMask': 'routes.duration,routes.distanceMeters',
    });
  }
  const from = { location: { latLng: { latitude: 55.975, longitude: -3.172 } } };
  assert.deepEqual(byMode.WALK.body, { origin: from, destination: { placeId: 'ChIJ_test_anchor_and_lantern' }, travelMode: 'WALK' });
  assert.deepEqual(byMode.DRIVE.body, {
    origin: from,
    destination: { placeId: 'ChIJ_test_anchor_and_lantern' },
    travelMode: 'DRIVE',
    routingPreference: 'TRAFFIC_UNAWARE',
  });

  // One mode, one request, one answer.
  const walk = await c.times({ ...TIMES, modes: ['walk'] });
  assert.deepEqual(walk.body, { walk: chartsWire.responses.times.walk });
  assert.equal(routes(google).length, 3);

  // No route is null; a route of no distance is 0 m (Google leaves the field out).
  google.walk = {};
  google.drive = { routes: [{ duration: '0s' }] };
  assert.deepEqual((await c.times(TIMES)).body, { walk: null, drive: { seconds: 0, metres: 0 } });
});

test('a sounding is trimmed to what the app reads, in the server’s own shape', async () => {
  const { h, google } = chartsHarbour();
  const c = await h.chartsPhone();
  const r = checked(await c.sound(SOUND));
  assert.deepEqual(r.body, chartsWire.responses.sound);
  // Nothing Google sent beyond that: no review, language code or page token.
  const text = JSON.stringify(r.body);
  for (const word of ['review', 'languageCode', 'test-page-token', 'businessStatus', 'Shut Shutter', 'no_name']) {
    assert.ok(!text.includes(word), word);
  }
  const fields = ['id', 'name', 'latitude', 'longitude', 'address', 'rating', 'ratingCount', 'isOpen', 'closesAt', 'opensAt', 'type', 'types', 'googleMapsUri', 'attributions'];
  for (const place of r.body.places) for (const key of Object.keys(place)) assert.ok(fields.includes(key), key);

  // The last page: no more.
  google.search = { places: [chartsWire.google.search.places[0]] };
  assert.deepEqual((await c.sound(SOUND)).body, { places: [chartsWire.responses.sound.places[0]], returned: 1, more: false });
  // Nothing at all.
  google.search = {};
  assert.deepEqual((await c.sound(SOUND)).body, { places: [], returned: 0, more: false });
  // A closed place, asked for: when it opens, in seconds.
  google.search = {
    places: [{ id: 'ChIJ_test_closed', displayName: { text: 'The Late Start' }, location: { latitude: 55.976, longitude: -3.17 }, currentOpeningHours: { openNow: false, nextOpenTime: '2026-12-12T11:00:00Z' } }],
  };
  assert.deepEqual((await c.sound({ ...SOUND, openNow: false })).body.places, [
    { id: 'ChIJ_test_closed', name: 'The Late Start', latitude: 55.976, longitude: -3.17, isOpen: false, opensAt: Date.UTC(2026, 11, 12, 11) / 1000 },
  ]);
});

test('nothing is kept or logged: no square, origin, place or answer, and two rows written a call', async () => {
  const { h, google } = chartsHarbour();
  const c = await h.chartsPhone();
  const before = h.d1.log.length;
  const said = await console_(async () => {
    assert.equal((await c.sound(SOUND)).status, 200);
    assert.equal((await c.times(TIMES)).status, 200);
    google.search = googleError(500, { error: { code: 500, message: 'Internal error at 55.975,-3.172', status: 'INTERNAL' } });
    assert.equal((await c.sound(SOUND)).status, 502);
    google.walk = new Error('connect ECONNREFUSED routes.googleapis.com');
    assert.equal((await c.times({ ...TIMES, modes: ['walk'] })).status, 502);
  });
  assert.deepEqual(said, [], 'nothing logged');
  const everything = JSON.stringify(h.d1.dump());
  for (const word of ['16095', '10207', '55.97', '-3.17', 'ChIJ_test', 'Anchor', 'Leith', 'walk', 'WALK']) {
    assert.ok(!everything.includes(word), word);
  }
  assert.deepEqual(Object.keys(h.d1.rows('charts_phone')[0]).sort(), ['id', 'in_minute', 'in_night', 'minute', 'night']);
  assert.deepEqual(h.d1.rows('charts_day').map((r) => [r.kind, r.used]).sort(), [['route', 3], ['search', 2]]);
  // Each call writes its phone's count and the day's: two rows.
  const writes = h.d1.log.slice(before).filter((sql) => /^\s*(INSERT|UPDATE|DELETE)/i.test(sql));
  assert.equal(writes.length, 4 * 2);
});

test('without GOOGLE_PLACES_KEY every charts call answers not_configured, and Google is never asked', async () => {
  const { h, google } = chartsHarbour();
  const c = await h.chartsPhone();
  delete h.env.GOOGLE_PLACES_KEY;
  const answers = [await c.tokenRequest(h.now + 1), await c.sound(SOUND), await c.times(TIMES)];
  for (const r of answers) {
    checked(r);
    assert.equal(r.status, 500);
    assert.deepEqual(r.body, { error: 'not_configured' });
  }
  assert.equal(google.calls.length, 0);
  // The harbour doesn't need it.
  const p = await h.phone();
  assert.equal((await p.look({})).status, 200);
});

test('bad bodies are refused before anything is counted or Google is asked', async (t) => {
  const { h, google } = chartsHarbour();
  const c = await h.chartsPhone();
  const sounds = [
    [{}, 400, 'bad_request'],
    [{ square: SOUND.square }, 400, 'bad_request'],
    [{ ...SOUND, openNow: 'yes' }, 400, 'bad_request'],
    [{ ...SOUND, square: '15.16095.10207' }, 400, 'bad_request'],
    [{ ...SOUND, square: '15/016095/10207' }, 400, 'bad_request'],
    [{ ...SOUND, square: '15/32768/10207' }, 400, 'bad_request'],
    [{ ...SOUND, square: [15, 16095, 10207] }, 400, 'bad_request'],
    [{ ...SOUND, square: '18/128761/81657' }, 422, 'rule'], // finer than zoom 17
    [{ ...SOUND, square: '9/251/159' }, 422, 'rule'], // coarser than zoom 10
    [{ ...SOUND, latitude: 55.9753 }, 400, 'field_not_allowed'],
    [{ ...SOUND, textQuery: 'casino' }, 400, 'field_not_allowed'],
    [{ ...SOUND, pageToken: 'test-page-token' }, 400, 'field_not_allowed'],
  ];
  const timesBodies = [
    [{ ...TIMES, modes: [] }, 400, 'bad_request'],
    [{ ...TIMES, modes: ['walk', 'walk'] }, 400, 'bad_request'],
    [{ ...TIMES, modes: ['cycle'] }, 400, 'bad_request'],
    [{ ...TIMES, modes: [['walk']] }, 400, 'bad_request'],
    [{ ...TIMES, modes: 'walk' }, 400, 'bad_request'],
    [{ ...TIMES, modes: undefined }, 400, 'bad_request'],
    [{ ...TIMES, place: '' }, 400, 'bad_request'],
    [{ ...TIMES, place: 'not a place' }, 400, 'bad_request'],
    [{ ...TIMES, place: 'x'.repeat(513) }, 400, 'bad_request'],
    [{ ...TIMES, place: 42 }, 400, 'bad_request'],
    [{ ...TIMES, origin: undefined }, 400, 'bad_request'],
    [{ ...TIMES, origin: [55.975, -3.172] }, 400, 'bad_request'],
    [{ ...TIMES, origin: { latitude: '55.975', longitude: -3.172 } }, 400, 'bad_request'],
    [{ ...TIMES, origin: { latitude: 91, longitude: 0 } }, 400, 'bad_request'],
    [{ ...TIMES, origin: { latitude: 55.975, longitude: 180.001 } }, 400, 'bad_request'],
    [{ ...TIMES, origin: { lat: 55.975, lng: -3.172 } }, 400, 'field_not_allowed'],
    [{ ...TIMES, origin: { ...TIMES.origin, accuracy: 5 } }, 400, 'field_not_allowed'],
    [{ ...TIMES, speed: 1.4 }, 400, 'field_not_allowed'],
    [{ ...TIMES, travelMode: 'TRANSIT' }, 400, 'field_not_allowed'],
  ];
  for (const [call, bodies] of [[c.sound, sounds], [c.times, timesBodies]]) {
    for (const [body, status, error] of bodies) {
      await t.test(JSON.stringify(body).slice(0, 80), async () => {
        const r = checked(await call(body));
        assert.equal(r.status, status, JSON.stringify(r.body));
        assert.equal(r.body.error, error);
      });
    }
  }
  assert.equal(checked(await c.sound('not json')).status, 400);
  assert.equal(google.calls.length, 0);
  assert.equal(h.d1.rows('charts_phone').length, 0, 'nothing counted');
  assert.equal(h.d1.rows('charts_day').length, 0);
});

test('an origin must come snapped to 0.001°: a finer one is refused, never snapped here', async () => {
  const { h, google } = chartsHarbour();
  const c = await h.chartsPhone();
  const at = (latitude, longitude) => c.times({ ...TIMES, origin: { latitude, longitude }, modes: ['walk'] });
  for (const [lat, lng] of [[55.9753, -3.172], [55.975, -3.1725], [0.0005, 0], [55.97501, -3.172]]) {
    const r = await at(lat, lng);
    assert.equal(r.status, 400, `${lat}, ${lng}`);
  }
  assert.equal(google.calls.length, 0);
  // Snapped ones go through, as the thousandths they are; so do the poles and the antimeridian.
  for (const [lat, lng] of [[55.975, -3.172], [-33.857, 151.215], [56, -3], [90, 180], [-90, -180], [55.97500000000001, -3.172]]) {
    h.advance(10);
    const r = await at(lat, lng);
    assert.equal(r.status, 200, `${lat}, ${lng}: ${JSON.stringify(r.body)}`);
    assert.deepEqual(google.calls.at(-1).body.origin.location.latLng, { latitude: Math.round(lat * 1000) / 1000, longitude: lng });
  }
});

test('Google’s quota errors become charts_spent with a retry time, and nothing of Google’s own', async () => {
  const { h, google } = chartsHarbour();
  const c = await h.chartsPhone();
  const quota = (limit) => ({
    error: {
      code: 429,
      message: `Quota exceeded for quota metric 'Text Search requests' and limit '${limit}' of service 'places.googleapis.com' for consumer 'project_number:000000000000'.`,
      status: 'RESOURCE_EXHAUSTED',
    },
  });

  google.search = googleError(429, quota('Text Search requests per minute per project'));
  let r = checked(await c.sound(SOUND));
  assert.equal(r.status, 503);
  assert.deepEqual(r.body, { error: 'charts_spent', retryAfter: 60 });
  assert.equal(r.headers.get('Retry-After'), '60');

  // The daily quota: until midnight Pacific, when Google's day turns.
  google.search = googleError(429, quota('Text Search requests per day per project'));
  r = checked(await c.sound(SOUND));
  assert.deepEqual(r.body, { error: 'charts_spent', retryAfter: PACIFIC_MIDNIGHT - h.now });
  assert.deepEqual(r.body, chartsWire.responses.spent);

  // RESOURCE_EXHAUSTED under another status reads the same; so do the routes.
  google.search = googleError(403, { error: { code: 403, message: 'Resource has been exhausted', status: 'RESOURCE_EXHAUSTED' } });
  assert.equal((await c.sound(SOUND)).body.error, 'charts_spent');
  google.drive = googleError(429, quota('Compute Routes requests per minute'));
  r = checked(await c.times(TIMES));
  assert.deepEqual(r.body, { error: 'charts_spent', retryAfter: 60 });

  for (const call of [c.sound(SOUND), c.times(TIMES)]) {
    const text = JSON.stringify((await call).body);
    for (const word of ['Quota', 'project_number', 'places.googleapis.com', 'RESOURCE_EXHAUSTED', GOOGLE_KEY]) assert.ok(!text.includes(word), word);
  }
});

test('other Google failures never pass on the key or Google’s answer', async (t) => {
  const { h, google } = chartsHarbour();
  const c = await h.chartsPhone();
  const leaky = `key=${GOOGLE_KEY} at 55.975,-3.172`;
  const errorInfo = (reason) => ({ '@type': 'type.googleapis.com/google.rpc.ErrorInfo', reason, domain: 'googleapis.com', metadata: { service: 'places.googleapis.com' } });
  const wrongKey = () => ({
    error: {
      code: 400,
      message: 'API key not valid. Please pass a valid API key.',
      status: 'INVALID_ARGUMENT',
      details: [errorInfo('API_KEY_INVALID'), { '@type': 'type.googleapis.com/google.rpc.LocalizedMessage', locale: 'en-US', message: `API key not valid. ${leaky}` }],
    },
  });
  const cases = [
    ['a server error', googleError(500, { error: { code: 500, message: `Internal error ${leaky}`, status: 'INTERNAL' } }), 502, { error: 'charts_unavailable', retryAfter: 30 }],
    ['unavailable', googleError(503, { error: { code: 503, message: leaky, status: 'UNAVAILABLE' } }), 502, { error: 'charts_unavailable', retryAfter: 30 }],
    // A wrong or deleted key, as googleapis.com answers one: 400, not 401 or 403.
    ['a wrong key', googleError(400, wrongKey()), 500, { error: 'not_configured' }],
    ['a wrong key, the message alone', googleError(400, { error: { code: 400, message: `API key not valid. Please pass a valid API key. ${leaky}`, status: 'INVALID_ARGUMENT' } }), 500, { error: 'not_configured' }],
    ['the API not enabled, or billing off', googleError(403, { error: { code: 403, message: `Places API (New) has not been used in project 000000000000 before or it is disabled. ${leaky}`, status: 'PERMISSION_DENIED', details: [errorInfo('SERVICE_DISABLED')] } }), 500, { error: 'not_configured' }],
    ['the key restricted to other APIs', googleError(403, { error: { code: 403, message: leaky, status: 'PERMISSION_DENIED', details: [errorInfo('API_KEY_SERVICE_BLOCKED')] } }), 500, { error: 'not_configured' }],
    ['unauthenticated', googleError(401, { error: { code: 401, message: leaky, status: 'UNAUTHENTICATED' } }), 500, { error: 'not_configured' }],
    ['a request Google no longer takes', googleError(400, { error: { code: 400, message: `Invalid JSON payload ${leaky}`, status: 'INVALID_ARGUMENT', details: [{ '@type': 'type.googleapis.com/google.rpc.BadRequest', fieldViolations: [{ field: 'rankPreference', description: leaky }] }] } }), 502, { error: 'charts_unavailable' }],
    ['no answer', () => new Error(`connect ETIMEDOUT ${leaky}`), 502, { error: 'charts_unavailable', retryAfter: 30 }],
    ['an answer that isn’t JSON', () => new Response(`<html>${leaky}</html>`, { status: 200 }), 502, { error: 'charts_unavailable', retryAfter: 30 }],
    ['an error that isn’t JSON', () => new Response(`<html>${leaky}</html>`, { status: 502 }), 502, { error: 'charts_unavailable', retryAfter: 30 }],
  ];
  for (const [what, answer, status, body] of cases) {
    await t.test(what, async () => {
      h.advance(60);
      google.search = answer;
      google.walk = answer;
      for (const call of [() => c.sound(SOUND), () => c.times({ ...TIMES, modes: ['walk'] })]) {
        let r;
        const said = await console_(async () => {
          r = checked(await call());
        });
        assert.equal(r.status, status);
        assert.deepEqual(r.body, body);
        assert.ok(!JSON.stringify(r.body).includes(GOOGLE_KEY) && !JSON.stringify(r.body).includes('55.975'));
        assert.deepEqual(said, []);
      }
    });
  }
});

test('a charts call needs a charts token', async () => {
  const { h, google } = chartsHarbour();
  const r = checked(await h.request('POST', '/v1/charts/sound', { body: SOUND }));
  assert.equal(r.status, 401);
  assert.equal(r.body.error, 'token_missing');
  assert.equal(checked(await h.request('GET', '/v1/charts/sound')).status, 405);
  assert.equal(google.calls.length, 0);
});

test('charts.json lists exactly the codes a charts call can send: its own files’ and the shared files’ it runs through', () => {
  const shared = codesIn((f) => CHARTS_SHARED_FILES.includes(f));
  for (const code of Object.keys(HARBOUR_ONLY_CODES)) assert.ok(shared.includes(code), `${code} is set aside but no shared file sends it`);
  const sent = new Set([...codesIn((f) => CHARTS_FILES.includes(f)), ...shared.filter((code) => !Object.hasOwn(HARBOUR_ONLY_CODES, code))]);
  assert.deepEqual(chartsWire.errorCodes, [...sent].sort());
});

test("the phone's charts bodies are taken as they are and answered as the file says", async () => {
  const { h } = chartsHarbour({ google: fakeGoogle(chartsWire.google) });
  const c = await h.chartsPhone();
  assert.deepEqual((await c.sound(chartsWire.requests.sound)).body, chartsWire.responses.sound);
  assert.deepEqual((await c.times(chartsWire.requests.times)).body, chartsWire.responses.times);
});

test('Google’s day turns at midnight Pacific, through both clock changes', () => {
  const at = (iso) => {
    const g = googleDay(Date.parse(iso) / 1000);
    return [new Date(g.day * 86400000).toISOString().slice(0, 10), new Date(g.next * 1000).toISOString()];
  };
  assert.deepEqual(at('2026-12-11T19:00:00Z'), ['2026-12-11', '2026-12-12T08:00:00.000Z']);
  assert.deepEqual(at('2026-12-12T07:59:59Z'), ['2026-12-11', '2026-12-12T08:00:00.000Z']);
  assert.deepEqual(at('2026-12-12T08:00:00Z'), ['2026-12-12', '2026-12-13T08:00:00.000Z']);
  assert.deepEqual(at('2026-07-01T12:00:00Z'), ['2026-07-01', '2026-07-02T07:00:00.000Z']);
  // 8 March 2026: clocks go forward at 02:00, so that day is 23 hours.
  assert.deepEqual(at('2026-03-08T09:30:00Z'), ['2026-03-08', '2026-03-09T07:00:00.000Z']);
  assert.deepEqual(at('2026-03-08T07:59:00Z'), ['2026-03-07', '2026-03-08T08:00:00.000Z']);
  // 1 November 2026: back at 02:00, so that day is 25 hours.
  assert.deepEqual(at('2026-11-01T06:59:00Z'), ['2026-10-31', '2026-11-01T07:00:00.000Z']);
  assert.deepEqual(at('2026-11-01T08:30:00Z'), ['2026-11-01', '2026-11-02T08:00:00.000Z']);
});

test('tiles: corners from tile numbers, and the caps read from configuration', () => {
  assert.deepEqual(tileBounds({ z: 1, x: 0, y: 1 }).low, { latitude: -85.05112877980659, longitude: -180 });
  assert.deepEqual(tileBounds({ z: 1, x: 0, y: 1 }).high, { latitude: 0, longitude: 0 });
  assert.equal(capOf({}, 'search'), 250);
  assert.equal(capOf({}, 'route'), 300);
  assert.equal(capOf({ CHARTS_SEARCHES_A_DAY: '40' }, 'search'), 40);
  assert.equal(capOf({ CHARTS_SEARCHES_A_DAY: '0' }, 'search'), 0);
  for (const odd of ['', 'lots', '-5', '2.5']) assert.equal(capOf({ CHARTS_ROUTES_A_DAY: odd }, 'route'), 300, odd);
  assert.equal(SEARCH_URL.startsWith('https://places.googleapis.com/'), true);
  assert.equal(ROUTES_URL.startsWith('https://routes.googleapis.com/'), true);
});
