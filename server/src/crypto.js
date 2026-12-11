// WebCrypto helpers. Everything here runs the same in a Worker and in Node.

import { utf8 } from './bytes.js';

const subtle = () => globalThis.crypto.subtle;

const hmacKeys = new Map();

// HMAC-SHA256 keys are imported once per isolate and secret.
async function hmacKey(secret) {
  let key = hmacKeys.get(secret);
  if (!key) {
    const raw = typeof secret === 'string' ? utf8(secret) : secret;
    key = await subtle().importKey('raw', raw, { name: 'HMAC', hash: 'SHA-256' }, false, ['sign', 'verify']);
    if (hmacKeys.size > 64) hmacKeys.clear();
    hmacKeys.set(secret, key);
  }
  return key;
}

export async function hmac(secret, data) {
  return new Uint8Array(await subtle().sign('HMAC', await hmacKey(secret), data));
}

export async function hmacVerify(secret, mac, data) {
  return subtle().verify('HMAC', await hmacKey(secret), mac, data);
}

export async function sha256(data) {
  return new Uint8Array(await subtle().digest('SHA-256', data));
}

const CURVES = { 'P-256': 32, 'P-384': 48 };

// A 65-byte X9.63 uncompressed P-256 point (CryptoKit's x963Representation), or
// null if it isn't a point on the curve.
export async function importP256(point) {
  if (!(point instanceof Uint8Array) || point.length !== 65 || point[0] !== 4) return null;
  try {
    return await subtle().importKey('raw', point, { name: 'ECDSA', namedCurve: 'P-256' }, false, ['verify']);
  } catch {
    return null;
  }
}

export async function importSpki(spki, curve) {
  return subtle().importKey('spki', spki, { name: 'ECDSA', namedCurve: curve }, false, ['verify']);
}

// Verifies an ECDSA signature given as r‖s (CryptoKit's rawRepresentation) or
// as DER (X.509, App Attest, CryptoKit's derRepresentation).
export async function ecdsaVerify(key, curve, hash, signature, data) {
  const size = CURVES[curve];
  let raw = signature;
  if (signature.length !== size * 2) raw = derSignatureToRaw(signature, size);
  if (!raw) return false;
  try {
    return await subtle().verify({ name: 'ECDSA', hash }, key, raw, data);
  } catch {
    return false;
  }
}

// ECDSA-Sig-Value ::= SEQUENCE { r INTEGER, s INTEGER } → r‖s, each `size` bytes.
export function derSignatureToRaw(der, size) {
  if (der.length < 8 || der[0] !== 0x30) return null;
  let at = 2;
  if (der[1] & 0x80) {
    if (der[1] !== 0x81) return null;
    at = 3;
  }
  const out = new Uint8Array(size * 2);
  for (let part = 0; part < 2; part++) {
    if (der[at] !== 0x02) return null;
    const len = der[at + 1];
    let int = der.subarray(at + 2, at + 2 + len);
    if (int.length !== len) return null;
    while (int.length > 0 && int[0] === 0) int = int.subarray(1);
    if (int.length > size) return null;
    out.set(int, part * size + (size - int.length));
    at += 2 + len;
  }
  return at === der.length ? out : null;
}

export function randomBytes(n) {
  return globalThis.crypto.getRandomValues(new Uint8Array(n));
}

// A uniform integer in [lo, hi].
export function randomInt(lo, hi) {
  const [n] = globalThis.crypto.getRandomValues(new Uint32Array(1));
  return lo + Math.floor((n / 2 ** 32) * (hi - lo + 1));
}
