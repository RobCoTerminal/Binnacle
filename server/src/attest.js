// App Attest, following Apple's "Validating apps that connect to your server":
// the attestation once per install, then an assertion on each token request
// and on leaving. CBOR and X.509 are read by hand; signatures go to WebCrypto.

import { APPLE_APP_ATTESTATION_ROOT_CA } from './apple-root.js';
import { firstOctetString, parseCertificate, pemToDer, SIGNATURE_HASHES } from './asn1.js';
import { concat, same, u32, utf8 } from './bytes.js';
import { decodeCbor } from './cbor.js';
import { ecdsaVerify, importP256, importSpki, sha256 } from './crypto.js';

export class AttestError extends Error {}

const NONCE_OID = '1.2.840.113635.100.8.2';
const BASIC_CONSTRAINTS = '2.5.29.19';
const AAGUID = {
  production: concat(utf8('appattest'), new Uint8Array(7)),
  development: utf8('appattestdevelop'),
};

let appleRoot = null;
export function appleRootDer() {
  appleRoot ??= pemToDer(APPLE_APP_ATTESTATION_ROOT_CA);
  return appleRoot;
}

const check = (ok, why) => {
  if (!ok) throw new AttestError(why);
};

// Checks that `issuer` signed `cert`.
export async function signedBy(cert, issuer) {
  const hash = SIGNATURE_HASHES[cert.signatureAlgorithm];
  if (!hash || !issuer.curve) return false;
  const key = await importSpki(issuer.spki, issuer.curve);
  return ecdsaVerify(key, issuer.curve, hash, cert.signature, cert.tbs);
}

function isCa(cert) {
  const ext = cert.extensions.get(BASIC_CONSTRAINTS);
  // BasicConstraints ::= SEQUENCE { cA BOOLEAN DEFAULT FALSE, ... }
  return !!ext && ext.value.length >= 5 && ext.value[0] === 0x30 && ext.value[2] === 0x01 && ext.value[4] !== 0;
}

function readAuthData(authData) {
  check(authData instanceof Uint8Array && authData.length >= 37, 'authenticator data too short');
  return { rpIdHash: authData.subarray(0, 32), counter: u32(authData, 33), rest: authData.subarray(37) };
}

// Returns the attested key as a 65-byte uncompressed point.
export async function verifyAttestation({ attestation, keyId, challenge, appId, environment = 'production', now, roots }) {
  let obj;
  try {
    obj = decodeCbor(attestation);
  } catch {
    throw new AttestError('attestation is not CBOR');
  }
  check(obj instanceof Map && obj.get('fmt') === 'apple-appattest', 'not an App Attest attestation');
  const statement = obj.get('attStmt');
  const authData = obj.get('authData');
  check(statement instanceof Map, 'no attestation statement');
  const x5c = statement.get('x5c');
  check(Array.isArray(x5c) && x5c.length >= 2 && x5c.every((c) => c instanceof Uint8Array), 'no certificate chain');

  // 1. The chain: credential certificate ← intermediate ← Apple's root.
  let leaf, intermediate;
  try {
    [leaf, intermediate] = x5c.map(parseCertificate);
  } catch {
    throw new AttestError('unreadable certificate');
  }
  const anchors = (roots ?? [appleRootDer()]).map(parseCertificate);
  const root = anchors.find((r) => same(r.subject, intermediate.issuer));
  check(root, 'chain does not reach the App Attest root');
  check(same(leaf.issuer, intermediate.subject), 'chain is out of order');
  for (const cert of [leaf, intermediate, root]) {
    check(cert.notBefore <= now && now <= cert.notAfter, 'certificate outside its validity');
  }
  check(isCa(intermediate), 'intermediate is not a CA');
  check(await signedBy(intermediate, root), 'intermediate not signed by the root');
  check(await signedBy(leaf, intermediate), 'credential certificate not signed by the intermediate');
  check(leaf.curve === 'P-256' && leaf.publicKey.length === 65, 'credential key is not P-256');

  // 2–4. The nonce: SHA-256(authData ‖ SHA-256(challenge)), in the credential certificate.
  const nonce = await sha256(concat(authData, await sha256(challenge)));
  const ext = leaf.extensions.get(NONCE_OID);
  check(ext, 'no nonce extension');
  let embedded = null;
  try {
    embedded = firstOctetString(ext.value);
  } catch {
    // falls through to the check
  }
  check(same(embedded, nonce), 'nonce does not match');

  // 5. The key ID is the SHA-256 of the credential's public key.
  check(same(await sha256(leaf.publicKey), keyId), 'key ID does not match the key');

  // 6–9. The authenticator data: app ID, a zero counter, the environment, the credential ID.
  const data = readAuthData(authData);
  check(same(data.rpIdHash, await sha256(utf8(appId))), 'app ID does not match');
  check(data.counter === 0, 'counter is not zero');
  check(data.rest.length >= 18, 'no attested credential data');
  check(same(data.rest.subarray(0, 16), AAGUID[environment] ?? AAGUID.production), 'wrong App Attest environment');
  const idLength = (data.rest[16] << 8) | data.rest[17];
  check(same(data.rest.subarray(18, 18 + idLength), keyId), 'credential ID does not match the key ID');
  check(await importP256(leaf.publicKey), 'credential key is not a P-256 point');
  return leaf.publicKey;
}

// Returns the assertion's counter, which must be above `lastCounter`.
export async function verifyAssertion({ assertion, clientData, publicKey, appId, lastCounter }) {
  let obj;
  try {
    obj = decodeCbor(assertion);
  } catch {
    throw new AttestError('assertion is not CBOR');
  }
  check(obj instanceof Map, 'assertion is not a map');
  const signature = obj.get('signature');
  const authData = obj.get('authenticatorData');
  check(signature instanceof Uint8Array && authData instanceof Uint8Array, 'assertion is incomplete');
  const nonce = await sha256(concat(authData, await sha256(clientData)));
  const key = await importP256(publicKey);
  check(key && (await ecdsaVerify(key, 'P-256', 'SHA-256', signature, nonce)), 'assertion signature is not valid');
  const data = readAuthData(authData);
  check(same(data.rpIdHash, await sha256(utf8(appId))), 'app ID does not match');
  check(data.counter > lastCounter, 'counter did not go up');
  return data.counter;
}
