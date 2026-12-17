// The error codes the server's source can send: every quoted word in the code
// expression of each fail(<status>, <code>) in src/.

import { readdirSync, readFileSync } from 'node:fs';

// The charts' own files answer only the charts calls, whose codes are listed
// in tests/fixtures/charts.json and checked in charts.test.js. Every other
// file serves the harbour, whose codes are tests/fixtures/wire.json's.
export const CHARTS_FILES = ['charts.js', 'google.js'];

// The harbour's files a charts call also runs through: the routing, the client
// check and D1's failures (worker.js), the key's proof and token claim
// (keys.js), the tokens (tokens.js), bodies and the shared errors (http.js).
export const CHARTS_SHARED_FILES = ['worker.js', 'keys.js', 'tokens.js', 'http.js'];

// The codes those shared files send only from harbour calls, each with where.
// Any other code in them is one a charts call can send.
export const HARBOUR_ONLY_CODES = {
  not_found: 'an unknown path, challenge and attest while App Attest is off, and the universal-link file without APP_ID',
  token_replaced: "c.tokenGone, which only the harbour's calls use",
};

export function codesIn(which = () => true) {
  const src = new URL('../../src/', import.meta.url);
  const codes = new Set();
  for (const file of readdirSync(src).filter((f) => f.endsWith('.js') && which(f))) {
    const text = readFileSync(new URL(file, src), 'utf8');
    for (const m of text.matchAll(/fail\(\s*\d{3},\s*([^,)]+)/g)) {
      for (const q of m[1].matchAll(/'([a-z_]+)'/g)) codes.add(q[1]);
    }
  }
  return [...codes].sort();
}
