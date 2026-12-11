// The night's token: "v1.<payload>.<mac>". The payload is base64url JSON with
// h, a random 16-byte handle; d, an HMAC of the install ID under the day's
// salt; e, the expiry. The mac is HMAC-SHA256 under TOKEN_KEY, so a token is
// checked without D1.

import { b64u, unb64u, utf8 } from './bytes.js';
import { hmac, hmacVerify } from './crypto.js';
import { fail } from './http.js';

const HANDLE = /^[A-Za-z0-9_-]{22}$/;
const MAC = /^[A-Za-z0-9_-]{43}$/;

export async function mintToken(key, { h, d, e }) {
  const payload = b64u(utf8(JSON.stringify({ h, d, e })));
  return `v1.${payload}.${b64u(await hmac(key, utf8(`v1.${payload}`)))}`;
}

// Reads `Authorization: Bearer <token>`. With `allowExpired`, an expired but
// genuine token still names its handle (leaving uses this).
export async function readToken(key, header, now, { allowExpired = false } = {}) {
  if (!header) throw fail(401, 'token_missing');
  const m = /^Bearer v1\.([A-Za-z0-9_-]{1,512})\.([A-Za-z0-9_-]{43})$/.exec(header);
  const mac = m && unb64u(m[2]);
  if (!m || !mac || !(await hmacVerify(key, mac, utf8(`v1.${m[1]}`)))) throw fail(401, 'token_invalid');
  let claims;
  try {
    claims = JSON.parse(new TextDecoder().decode(unb64u(m[1])));
  } catch {
    throw fail(401, 'token_invalid');
  }
  const { h, d, e } = claims ?? {};
  if (!HANDLE.test(h) || !MAC.test(d) || !Number.isSafeInteger(e)) throw fail(401, 'token_invalid');
  if (e <= now && !allowExpired) throw fail(401, 'token_expired');
  return { h, d, e };
}
