// A small DER reader and the parts of X.509 that App Attest needs: the signed
// bytes, the signature, issuer and subject, validity, the EC public key and the
// extensions. No other certificate features are read.

export class Asn1Error extends Error {}

// One TLV at `at`. Definite lengths only, as DER requires.
export function readTlv(bytes, at = 0) {
  if (at + 2 > bytes.length) throw new Asn1Error('asn1: truncated');
  const tag = bytes[at];
  if ((tag & 0x1f) === 0x1f) throw new Asn1Error('asn1: high tag numbers are not used');
  let len = bytes[at + 1];
  let head = 2;
  if (len & 0x80) {
    const count = len & 0x7f;
    if (count === 0 || count > 3) throw new Asn1Error('asn1: bad length');
    if (at + 2 + count > bytes.length) throw new Asn1Error('asn1: truncated');
    len = 0;
    for (let i = 0; i < count; i++) len = (len << 8) | bytes[at + 2 + i];
    head += count;
  }
  const end = at + head + len;
  if (end > bytes.length) throw new Asn1Error('asn1: truncated');
  return {
    tag,
    cls: tag >> 6,
    constructed: (tag & 0x20) !== 0,
    number: tag & 0x1f,
    value: bytes.subarray(at + head, end),
    raw: bytes.subarray(at, end),
    end,
  };
}

export function children(node) {
  const out = [];
  let at = 0;
  while (at < node.value.length) {
    const child = readTlv(node.value, at);
    out.push(child);
    at = child.end;
  }
  return out;
}

const expect = (node, tag, what) => {
  if (!node || node.tag !== tag) throw new Asn1Error(`asn1: expected ${what}`);
  return node;
};

export function oid(node) {
  const b = expect(node, 0x06, 'an OID').value;
  if (b.length === 0 || b[b.length - 1] & 0x80) throw new Asn1Error('asn1: bad OID');
  const arcs = [];
  let n = 0;
  for (const byte of b) {
    n = n * 128 + (byte & 0x7f);
    if (!(byte & 0x80)) {
      arcs.push(n);
      n = 0;
    }
  }
  const first = Math.min(2, Math.floor(arcs[0] / 40));
  return [first, arcs[0] - 40 * first, ...arcs.slice(1)].join('.');
}

function time(node) {
  const text = String.fromCharCode(...node.value);
  let m;
  if (node.tag === 0x17 && (m = /^(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})Z$/.exec(text))) {
    const yy = Number(m[1]);
    return Date.UTC(yy < 50 ? 2000 + yy : 1900 + yy, m[2] - 1, m[3], m[4], m[5], m[6]) / 1000;
  }
  if (node.tag === 0x18 && (m = /^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})Z$/.exec(text))) {
    return Date.UTC(Number(m[1]), m[2] - 1, m[3], m[4], m[5], m[6]) / 1000;
  }
  throw new Asn1Error('asn1: bad time');
}

const CURVE_OIDS = { '1.2.840.10045.3.1.7': 'P-256', '1.3.132.0.34': 'P-384' };
export const SIGNATURE_HASHES = { '1.2.840.10045.4.3.2': 'SHA-256', '1.2.840.10045.4.3.3': 'SHA-384' };

export function parseCertificate(der) {
  const cert = expect(readTlv(der), 0x30, 'a certificate');
  if (cert.end !== der.length) throw new Asn1Error('asn1: trailing bytes');
  const [tbs, sigAlg, sigValue] = children(cert);
  expect(tbs, 0x30, 'tbsCertificate');
  const fields = children(tbs);
  let i = 0;
  if (fields[0]?.tag === 0xa0) i++; // version
  i++; // serial number
  i++; // signature algorithm, repeated inside the signed part
  const issuer = expect(fields[i++], 0x30, 'an issuer');
  const validity = children(expect(fields[i++], 0x30, 'a validity'));
  const subject = expect(fields[i++], 0x30, 'a subject');
  const spki = expect(fields[i++], 0x30, 'a public key');
  const [keyAlg, keyBits] = children(spki);
  const [, curveOid] = children(expect(keyAlg, 0x30, 'a key algorithm'));
  const extensions = new Map();
  for (; i < fields.length; i++) {
    if (fields[i].tag !== 0xa3) continue;
    for (const ext of children(expect(children(fields[i])[0], 0x30, 'extensions'))) {
      const parts = children(ext);
      const critical = parts.length === 3 && parts[1].tag === 0x01 && parts[1].value[0] !== 0;
      extensions.set(oid(parts[0]), { critical, value: expect(parts[parts.length - 1], 0x04, 'an extension value').value });
    }
  }
  const bits = expect(keyBits, 0x03, 'a key bit string').value;
  const signature = expect(sigValue, 0x03, 'a signature').value;
  return {
    tbs: tbs.raw,
    signatureAlgorithm: oid(children(expect(sigAlg, 0x30, 'a signature algorithm'))[0]),
    signature: signature.subarray(1),
    issuer: issuer.raw,
    subject: subject.raw,
    notBefore: time(validity[0]),
    notAfter: time(validity[1]),
    spki: spki.raw,
    curve: curveOid?.tag === 0x06 ? CURVE_OIDS[oid(curveOid)] ?? null : null,
    publicKey: bits.subarray(1),
    extensions,
  };
}

export function pemToDer(pem) {
  const body = pem.replace(/-----(BEGIN|END) CERTIFICATE-----/g, '').replace(/\s+/g, '');
  const bin = atob(body);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

// The first OCTET STRING anywhere inside a DER value, depth first.
export function firstOctetString(bytes) {
  const node = readTlv(bytes);
  if (node.tag === 0x04) return node.value;
  if (!node.constructed) return null;
  for (const child of children(node)) {
    const found = firstOctetString(child.raw);
    if (found) return found;
  }
  return null;
}
