// A small CBOR decoder (RFC 8949), enough for App Attest's attestation and
// assertion objects: integers, byte and text strings, arrays, maps, tags,
// true, false and null. Maps come back as Map. Indefinite lengths and floats
// aren't used by App Attest and are refused.

export class CborError extends Error {}

export function decodeCbor(bytes) {
  let pos = 0;
  const need = (n) => {
    if (n > bytes.length - pos) throw new CborError('cbor: truncated');
  };
  const length = (info) => {
    if (info < 24) return info;
    if (info === 24) {
      need(1);
      return bytes[pos++];
    }
    if (info === 25) {
      need(2);
      const v = (bytes[pos] << 8) | bytes[pos + 1];
      pos += 2;
      return v;
    }
    if (info === 26) {
      need(4);
      const v = ((bytes[pos] << 24) | (bytes[pos + 1] << 16) | (bytes[pos + 2] << 8) | bytes[pos + 3]) >>> 0;
      pos += 4;
      return v;
    }
    throw new CborError('cbor: unsupported length');
  };
  const item = (depth) => {
    if (depth > 16) throw new CborError('cbor: too deep');
    need(1);
    const head = bytes[pos++];
    const major = head >> 5;
    const info = head & 31;
    switch (major) {
      case 0:
        return length(info);
      case 1:
        return -1 - length(info);
      case 2: {
        const n = length(info);
        need(n);
        const v = bytes.subarray(pos, pos + n);
        pos += n;
        return v;
      }
      case 3: {
        const n = length(info);
        need(n);
        const v = new TextDecoder('utf-8', { fatal: true }).decode(bytes.subarray(pos, pos + n));
        pos += n;
        return v;
      }
      case 4: {
        const n = length(info);
        need(n); // each item takes at least a byte
        const out = [];
        for (let i = 0; i < n; i++) out.push(item(depth + 1));
        return out;
      }
      case 5: {
        const n = length(info);
        need(n * 2);
        const out = new Map();
        for (let i = 0; i < n; i++) {
          const key = item(depth + 1);
          out.set(key, item(depth + 1));
        }
        return out;
      }
      case 6:
        length(info);
        return item(depth + 1);
      default:
        if (info === 20) return false;
        if (info === 21) return true;
        if (info === 22) return null;
        throw new CborError('cbor: unsupported simple value');
    }
  };
  const value = item(0);
  if (pos !== bytes.length) throw new CborError('cbor: trailing bytes');
  return value;
}
