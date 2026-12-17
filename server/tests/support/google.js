// A stand-in for Google's two endpoints, put in the Worker's `outbound`. It
// records every request exactly as the Worker built it (URL, method, headers,
// body, deadline) and answers from a script, so the tests can check what would
// go to Google and play its failures. Nothing reaches the network.

import { readFileSync } from 'node:fs';
import { ROUTES_URL, SEARCH_URL } from '../../src/google.js';
import { harbour } from './harbour.js';

// The charts' wire (tests/fixtures/charts.json) and a key that's only a test's.
export const chartsWire = JSON.parse(readFileSync(new URL('../fixtures/charts.json', import.meta.url), 'utf8'));
export const GOOGLE_KEY = 'test-only-google-key-not-a-secret';

// 00:00 Pacific on 12 December (PST), when Google's day turns after the test
// harbour's evening; and 12:00 UTC, when the night does.
export const PACIFIC_MIDNIGHT = Date.UTC(2026, 11, 12, 8, 0, 0) / 1000;
export const NOON = Date.UTC(2026, 11, 12, 12, 0, 0) / 1000;

// `search`, `walk` and `drive` are each a JSON answer, an Error to throw, or a
// function of the call returning either, or a Response.
export function fakeGoogle({ search = { places: [] }, walk, drive } = {}) {
  const g = {
    calls: [],
    search,
    walk: walk ?? { routes: [{ distanceMeters: 100, duration: '80s' }] },
    drive: drive ?? { routes: [{ distanceMeters: 300, duration: '60s' }] },
    async outbound(url, init) {
      const call = { url, method: init.method, headers: { ...init.headers }, body: JSON.parse(init.body), signal: init.signal };
      g.calls.push(call);
      let kind = null;
      if (url === SEARCH_URL) kind = 'search';
      else if (url === ROUTES_URL) kind = call.body.travelMode === 'DRIVE' ? 'drive' : 'walk';
      if (!kind) throw new Error(`the Worker asked for ${url}`);
      const answer = typeof g[kind] === 'function' ? g[kind](call) : g[kind];
      if (answer instanceof Error) throw answer;
      if (answer instanceof Response) return answer;
      return new Response(JSON.stringify(answer), { status: 200, headers: { 'Content-Type': 'application/json' } });
    },
  };
  return g;
}

// A failed Google call: its status and its own JSON error body.
export const googleError = (status, body) => () =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

// Calls by kind.
export const searches = (g) => g.calls.filter((c) => c.url === SEARCH_URL);
export const routes = (g) => g.calls.filter((c) => c.url === ROUTES_URL);

// The test harbour with the Google key set and this stand-in for Google. Its
// charts phones sign with install keys, so CHARTS_INSTALL_KEYS is "true" here,
// as the owner would set it for testing; unset, the deployed default, only App
// Attest keys take charts tokens (charts-limits.test.js checks that).
export function chartsHarbour({ env = {}, google = fakeGoogle(chartsWire.google), ...options } = {}) {
  const h = harbour({
    ...options,
    env: { GOOGLE_PLACES_KEY: GOOGLE_KEY, CHARTS_INSTALL_KEYS: 'true', ...env },
    outbound: (url, init) => google.outbound(url, init),
  });
  return { h, google };
}
