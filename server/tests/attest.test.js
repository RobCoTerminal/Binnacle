// App Attest: the challenge, the attestation and assertions. A test CA stands
// in for Apple's; the real Apple root is checked separately.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { appleRootDer, signedBy } from '../src/attest.js';
import { parseCertificate } from '../src/asn1.js';
import { b64u, utf8 } from '../src/bytes.js';
import { AAGUID_DEVELOPMENT, attestedDevice, testAuthority } from './support/appattest.js';
import { EVENING, harbour } from './support/harbour.js';

const APP_ID = 'TEAMID1234.com.example.binnacle';

async function setup(env = {}) {
  const authority = await testAuthority(EVENING);
  const h = harbour({ env: { ATTEST: 'optional', APP_ID, ...env }, attestRoots: [authority.rootDer] });
  return { h, authority };
}

async function attestDevice(h, device) {
  const ch = await h.request('POST', '/v1/challenge');
  assert.equal(ch.status, 200);
  const challenge = Uint8Array.from(atob(ch.body.challenge.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
  return h.request('POST', '/v1/attest', {
    body: { keyId: b64u(device.keyId), attestation: b64u(await device.attestation(challenge)), challenge: ch.body.challenge },
  });
}

async function assertedToken(h, device, installId, time = h.now, opts) {
  const message = utf8(`binnacle token v1\0${installId}\0${time}`);
  return h.request('POST', '/v1/token', { body: { installId, time, assertion: b64u(await device.assertion(message, opts)) } });
}

test("Apple's App Attestation root is intact: it parses and its self-signature verifies", async () => {
  const root = parseCertificate(appleRootDer());
  assert.ok(new TextDecoder().decode(root.subject).includes('Apple App Attestation Root CA'));
  assert.equal(root.curve, 'P-384');
  assert.equal(root.notAfter, Date.UTC(2045, 2, 15) / 1000);
  assert.equal(await signedBy(root, root), true);
});

test('challenges and attestation are off until ATTEST and APP_ID are set', async () => {
  const h = harbour();
  assert.equal((await h.request('POST', '/v1/challenge')).status, 404);
  assert.equal((await h.request('POST', '/v1/attest', { body: {} })).status, 404);
});

test('an attested key registers once and takes tokens with assertions', async () => {
  const { h, authority } = await setup();
  const device = await attestedDevice(authority, { appId: APP_ID, now: h.now });
  const made = await attestDevice(h, device);
  assert.equal(made.status, 201, JSON.stringify(made.body));
  assert.equal(made.body.installId, b64u(device.keyId));
  const [row] = h.d1.rows('install');
  assert.equal(row.kind, 2);
  assert.equal(row.counter, 0);

  const t = await assertedToken(h, device, made.body.installId);
  assert.equal(t.status, 200, JSON.stringify(t.body));
  assert.equal(h.d1.rows('install')[0].counter, 1);

  // An assertion whose counter didn't go up is refused.
  h.advance(5);
  const replay = await assertedToken(h, device, made.body.installId, h.now, { counterStep: 0 });
  assert.equal(replay.status, 403);
  assert.equal(replay.body.error, 'proof_invalid');
  // A fresh one works.
  h.advance(5);
  assert.equal((await assertedToken(h, device, made.body.installId)).status, 200);
});

test('a challenge is good for 5 minutes and only from this server', async () => {
  const { h, authority } = await setup();
  const device = await attestedDevice(authority, { appId: APP_ID, now: h.now });
  const ch = await h.request('POST', '/v1/challenge');
  assert.equal(ch.body.expiresAt, h.now + 300);
  const bytes = Uint8Array.from(atob(ch.body.challenge.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
  h.advance(301);
  const late = await h.request('POST', '/v1/attest', {
    body: { keyId: b64u(device.keyId), attestation: b64u(await device.attestation(bytes)), challenge: ch.body.challenge },
  });
  assert.equal(late.status, 403);
  const forged = crypto.getRandomValues(new Uint8Array(32));
  const bad = await h.request('POST', '/v1/attest', {
    body: { keyId: b64u(device.keyId), attestation: b64u(await device.attestation(forged)), challenge: b64u(forged) },
  });
  assert.equal(bad.status, 403);
});

test('attestations that fail any of Apple’s checks are refused', async (t) => {
  const { h, authority } = await setup();
  const other = await testAuthority(h.now);
  const cases = {
    'another root': { tamper: { signer: other.intermediate.privateKey } },
    'the wrong app ID': { tamper: { appId: 'TEAMID1234.com.example.other' } },
    'a nonce for another challenge': { tamper: { nonce: crypto.getRandomValues(new Uint8Array(32)) } },
    'a counter above zero': { tamper: { counter: 1 } },
    'a credential ID that isn’t the key': { tamper: { credentialId: crypto.getRandomValues(new Uint8Array(32)) } },
    'the development environment in production': { aaguid: AAGUID_DEVELOPMENT },
  };
  for (const [what, options] of Object.entries(cases)) {
    await t.test(what, async () => {
      const device = await attestedDevice(authority, { appId: APP_ID, now: h.now, ...options });
      const r = await attestDevice(h, device);
      assert.equal(r.status, 403);
      assert.equal(r.body.error, 'proof_invalid');
    });
  }
  assert.equal(h.d1.rows('install').length, 0);
});

test('ATTEST_ENV=development accepts development keys', async () => {
  const { h, authority } = await setup({ ATTEST_ENV: 'development' });
  const device = await attestedDevice(authority, { appId: APP_ID, now: h.now, aaguid: AAGUID_DEVELOPMENT });
  assert.equal((await attestDevice(h, device)).status, 201);
});

test('under ATTEST=required, install keys can no longer register or take tokens', async () => {
  const h = harbour({ env: { ATTEST: 'optional', APP_ID } });
  const p = await h.phone({ join: false });
  h.env.ATTEST = 'required';
  const install = await h.request('POST', '/v1/install', { body: { publicKey: b64u(p.publicKey) } });
  assert.equal(install.status, 403);
  assert.equal(install.body.error, 'attest_required');
  const t = await p.tokenRequest();
  assert.equal(t.status, 403);
  assert.equal(t.body.error, 'attest_required');
});
