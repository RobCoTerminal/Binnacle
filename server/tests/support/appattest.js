// A stand-in for Apple's App Attest service: a test root, intermediate and
// credential certificate made with WebCrypto and a small DER encoder, and
// attestation and assertion objects in CBOR, built the way Apple documents
// them. Only the tests trust this root.

import { b64u, concat, utf8 } from '../../src/bytes.js';

const subtle = crypto.subtle;

// DER
const lengthBytes = (n) => (n < 0x80 ? [n] : n < 0x100 ? [0x81, n] : [0x82, n >> 8, n & 0xff]);
const tlv = (tag, content) => concat(new Uint8Array([tag, ...lengthBytes(content.length)]), content);
const seq = (...items) => tlv(0x30, concat(...items));
const set = (...items) => tlv(0x31, concat(...items));
const ctx = (n, content) => tlv(0xa0 + n, content);
const octets = (b) => tlv(0x04, b);
const bits = (b) => tlv(0x03, concat(new Uint8Array([0]), b));
const bool = (v) => tlv(0x01, new Uint8Array([v ? 0xff : 0]));
function integer(bytes) {
  let b = bytes;
  while (b.length > 1 && b[0] === 0 && !(b[1] & 0x80)) b = b.subarray(1);
  if (b[0] & 0x80) b = concat(new Uint8Array([0]), b);
  return tlv(0x02, b);
}
function oid(text) {
  const arcs = text.split('.').map(Number);
  const out = [40 * arcs[0] + arcs[1]];
  for (const arc of arcs.slice(2)) {
    const chunk = [arc & 0x7f];
    for (let n = Math.floor(arc / 128); n > 0; n = Math.floor(n / 128)) chunk.unshift((n & 0x7f) | 0x80);
    out.push(...chunk);
  }
  return tlv(0x06, new Uint8Array(out));
}
function utcTime(seconds) {
  const d = new Date(seconds * 1000).toISOString(); // 2026-12-11T19:00:00.000Z
  return tlv(0x17, utf8(d.slice(2, 4) + d.slice(5, 7) + d.slice(8, 10) + d.slice(11, 13) + d.slice(14, 16) + d.slice(17, 19) + 'Z'));
}
const name = (cn) => seq(set(seq(oid('2.5.4.3'), tlv(0x0c, utf8(cn)))));
const ALG = { 'SHA-256': '1.2.840.10045.4.3.2', 'SHA-384': '1.2.840.10045.4.3.3' };

async function signDer(privateKey, hash, data) {
  const raw = new Uint8Array(await subtle.sign({ name: 'ECDSA', hash }, privateKey, data));
  const half = raw.length / 2;
  return seq(integer(raw.subarray(0, half)), integer(raw.subarray(half)));
}

async function certificate({ subject, issuer, publicKey, signer, hash, notBefore, notAfter, extensions = [] }) {
  const spki = new Uint8Array(await subtle.exportKey('spki', publicKey));
  const tbs = seq(
    ctx(0, integer(new Uint8Array([2]))),
    integer(crypto.getRandomValues(new Uint8Array(8))),
    seq(oid(ALG[hash])),
    name(issuer),
    seq(utcTime(notBefore), utcTime(notAfter)),
    name(subject),
    spki,
    ctx(3, seq(...extensions.map(([id, critical, value]) => seq(oid(id), ...(critical ? [bool(true)] : []), octets(value))))),
  );
  return seq(tbs, seq(oid(ALG[hash])), bits(await signDer(signer, hash, tbs)));
}

// CBOR (just what the tests send)
function cborHead(major, n) {
  if (n < 24) return new Uint8Array([(major << 5) | n]);
  if (n < 0x100) return new Uint8Array([(major << 5) | 24, n]);
  if (n < 0x10000) return new Uint8Array([(major << 5) | 25, n >> 8, n & 0xff]);
  return new Uint8Array([(major << 5) | 26, n >>> 24, (n >> 16) & 0xff, (n >> 8) & 0xff, n & 0xff]);
}
export function cbor(value) {
  if (value instanceof Uint8Array) return concat(cborHead(2, value.length), value);
  if (typeof value === 'string') {
    const b = utf8(value);
    return concat(cborHead(3, b.length), b);
  }
  if (Number.isInteger(value) && value >= 0) return cborHead(0, value);
  if (Array.isArray(value)) return concat(cborHead(4, value.length), ...value.map(cbor));
  const entries = Object.entries(value);
  return concat(cborHead(5, entries.length), ...entries.flatMap(([k, v]) => [cbor(k), cbor(v)]));
}

const sha256 = async (b) => new Uint8Array(await subtle.digest('SHA-256', b));
const u32 = (n) => new Uint8Array([n >>> 24, (n >> 16) & 0xff, (n >> 8) & 0xff, n & 0xff]);
export const AAGUID_PRODUCTION = concat(utf8('appattest'), new Uint8Array(7));
export const AAGUID_DEVELOPMENT = utf8('appattestdevelop');

// A test CA: root and intermediate on P-384, as Apple's are.
export async function testAuthority(now) {
  const p384 = { name: 'ECDSA', namedCurve: 'P-384' };
  const root = await subtle.generateKey(p384, true, ['sign', 'verify']);
  const intermediate = await subtle.generateKey(p384, true, ['sign', 'verify']);
  const year = 365 * 86400;
  const rootDer = await certificate({
    subject: 'Test App Attestation Root CA',
    issuer: 'Test App Attestation Root CA',
    publicKey: root.publicKey,
    signer: root.privateKey,
    hash: 'SHA-384',
    notBefore: now - year,
    notAfter: now + 20 * year,
    extensions: [['2.5.29.19', true, seq(bool(true))]],
  });
  const intermediateDer = await certificate({
    subject: 'Test App Attestation CA 1',
    issuer: 'Test App Attestation Root CA',
    publicKey: intermediate.publicKey,
    signer: root.privateKey,
    hash: 'SHA-384',
    notBefore: now - year,
    notAfter: now + 5 * year,
    extensions: [['2.5.29.19', true, seq(bool(true), integer(new Uint8Array([0])))]],
  });
  return { root, intermediate, rootDer, intermediateDer };
}

// What DCAppAttestService does on the phone: a P-256 key in the Secure
// Enclave, its attestation for a challenge, and assertions after.
export async function attestedDevice(authority, { appId, now, aaguid = AAGUID_PRODUCTION, tamper = {} }) {
  const key = await subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
  const point = new Uint8Array(await subtle.exportKey('raw', key.publicKey));
  const keyId = await sha256(point);
  let counter = 0;
  return {
    keyId,
    async attestation(challenge) {
      const authData = concat(
        await sha256(utf8(tamper.appId ?? appId)),
        new Uint8Array([0x40]),
        u32(tamper.counter ?? 0),
        aaguid,
        new Uint8Array([0, 32]),
        tamper.credentialId ?? keyId,
        cbor({ 1: 2 }), // a stand-in COSE key; the server reads the key from the certificate
      );
      const nonce = tamper.nonce ?? (await sha256(concat(authData, await sha256(challenge))));
      const leaf = await certificate({
        subject: 'test credential',
        issuer: 'Test App Attestation CA 1',
        publicKey: key.publicKey,
        signer: tamper.signer ?? authority.intermediate.privateKey,
        hash: 'SHA-256',
        notBefore: now - 86400,
        notAfter: now + 3 * 86400,
        extensions: [['1.2.840.113635.100.8.2', false, seq(ctx(1, octets(nonce)))]],
      });
      return cbor({ fmt: 'apple-appattest', attStmt: { x5c: [leaf, authority.intermediateDer], receipt: new Uint8Array(4) }, authData });
    },
    async assertion(clientData, { counterStep = 1 } = {}) {
      counter += counterStep;
      const authData = concat(await sha256(utf8(appId)), new Uint8Array([0x40]), u32(counter));
      const nonce = await sha256(concat(authData, await sha256(clientData)));
      const signature = await signDer(key.privateKey, 'SHA-256', nonce);
      return cbor({ signature, authenticatorData: authData });
    },
    b64: (b) => b64u(b),
  };
}
