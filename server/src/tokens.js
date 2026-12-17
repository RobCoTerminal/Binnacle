// The night's tokens. A harbour token is "v1.<payload>.<mac>": the payload is
// base64url JSON with h, a random 16-byte handle; d, an HMAC of the install ID
// under the day's salt; e, the expiry. A charts token is "c1.<payload>.<mac>"
// with p, the night's charts ID (src/charts.js), and e: no handle and no device
// MAC, so it names nothing the harbour knows. The mac is HMAC-SHA256 under
// TOKEN_KEY over the label and payload, so a token is checked without D1, and
// neither kind passes for the other.

import { b64u, unb64u, utf8 } from './bytes.js';
import { hmac, hmacVerify } from './crypto.js';
import { fail } from './http.js';

const HANDLE = /^[A-Za-z0-9_-]{22}$/;
const MAC = /^[A-Za-z0-9_-]{43}$/;
const SHAPES = {
  v1: /^Bearer v1\.([A-Za-z0-9_-]{1,512})\.([A-Za-z0-9_-]{43})$/,
  c1: /^Bearer c1\.([A-Za-z0-9_-]{1,512})\.([A-Za-z0-9_-]{43})$/,
};

async function mint(key, label, claims) {
  const payload = b64u(utf8(JSON.stringify(claims)));
  return `${label}.${payload}.${b64u(await hmac(key, utf8(`${label}.${payload}`)))}`;
}

// The claims of a genuine token with this label, not yet checked for shape or expiry.
async function open(key, label, header) {
  if (!header) throw fail(401, 'token_missing');
  const m = SHAPES[label].exec(header);
  const mac = m && unb64u(m[2]);
  if (!m || !mac || !(await hmacVerify(key, mac, utf8(`${label}.${m[1]}`)))) throw fail(401, 'token_invalid');
  try {
    return JSON.parse(new TextDecoder().decode(unb64u(m[1]))) ?? {};
  } catch {
    throw fail(401, 'token_invalid');
  }
}

export const mintToken = (key, { h, d, e }) => mint(key, 'v1', { h, d, e });

// Reads `Authorization: Bearer <token>`. With `allowExpired`, an expired but
// genuine token still names its handle (leaving uses this).
export async function readToken(key, header, now, { allowExpired = false } = {}) {
  const { h, d, e } = await open(key, 'v1', header);
  if (!HANDLE.test(h) || !MAC.test(d) || !Number.isSafeInteger(e)) throw fail(401, 'token_invalid');
  if (e <= now && !allowExpired) throw fail(401, 'token_expired');
  return { h, d, e };
}

export const mintChartsToken = (key, { p, e }) => mint(key, 'c1', { p, e });

export async function readChartsToken(key, header, now) {
  const { p, e } = await open(key, 'c1', header);
  if (!MAC.test(p) || !Number.isSafeInteger(e)) throw fail(401, 'token_invalid');
  if (e <= now) throw fail(401, 'token_expired');
  return { p, e };
}
