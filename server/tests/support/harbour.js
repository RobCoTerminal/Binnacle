// A harbour for tests: the Worker with a fake clock, the D1 and Cache API
// stand-ins, and phones that register install keys and sign like CryptoKit.
// Requests to Google go to `outbound`, a stand-in; without one they fail, so
// no test ever reaches the network.

import assert from 'node:assert/strict';
import { b64u, unb64u, utf8 } from '../../src/bytes.js';
import { makeWorker } from '../../src/worker.js';
import { FakeCache } from './cache.js';
import { FakeD1 } from './d1.js';

// 19:00 UTC on 11 December 2026: a 10-minute step boundary on a winter evening.
export const EVENING = Date.UTC(2026, 11, 11, 19, 0, 0) / 1000;

export const PUB = 'I63802885C8189B2B';
export const OTHER_PUB = 'I5F1E0A7C2B9D4411';
export const SQUARE = '2025.1268';
export const SQUARE_N = 2025 * 4096 + 1268;

// The handle inside a token.
export const handleOf = (token) => JSON.parse(new TextDecoder().decode(unb64u(token.split('.')[1]))).h;

export const randomTag = () => b64u(crypto.getRandomValues(new Uint8Array(16)));
export const randomBox = (n = 256) => b64u(crypto.getRandomValues(new Uint8Array(n)));

const noNetwork = async () => {
  throw new Error('no network in tests');
};

export function harbour({ start = EVENING, env = {}, delay, attestRoots, outbound = noNetwork } = {}) {
  let now = start;
  const clock = () => now;
  const d1 = new FakeD1();
  const cache = new FakeCache(clock);
  const make = () =>
    makeWorker({
      now: clock,
      cache: () => cache,
      randomInt: typeof delay === 'number' ? () => delay : delay,
      attestRoots,
      outbound,
    });
  let worker = make();
  const environment = {
    DB: d1,
    TOKEN_KEY: 'test-only-token-key-not-a-secret-0123456789',
    CHALLENGE_KEY: 'test-only-challenge-key-not-a-secret-012345',
    ATTEST: 'off',
    APP_ID: '',
    ATTEST_ENV: 'production',
    MIN_CLIENT: '0',
    CLOSED: 'false',
    ...env,
  };
  const waits = [];
  const ctx = { waitUntil: (p) => waits.push(p) };

  async function request(method, path, { body, token, headers = {} } = {}) {
    const init = { method, headers: { 'Binnacle-Client': '1.0 (100)', ...headers } };
    if (token) init.headers.Authorization = `Bearer ${token}`;
    if (body !== undefined) {
      init.body = typeof body === 'string' ? body : JSON.stringify(body);
      init.headers['Content-Type'] = 'application/json';
    }
    const res = await worker.fetch(new Request(`https://harbour.example.test${path}`, init), environment, ctx);
    await Promise.all(waits.splice(0));
    const text = await res.text();
    let parsed = null;
    try {
      parsed = text ? JSON.parse(text) : null;
    } catch {
      parsed = text;
    }
    return { status: res.status, headers: res.headers, body: parsed };
  }

  async function phone({ join = true } = {}) {
    const keys = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
    const publicKey = new Uint8Array(await crypto.subtle.exportKey('raw', keys.publicKey));
    const registered = await request('POST', '/v1/install', { body: { publicKey: b64u(publicKey) } });
    assert.equal(registered.status, 201);
    const p = {
      installId: registered.body.installId,
      publicKey,
      token: null,
      async signed(purpose, time = now) {
        const message = utf8(`binnacle ${purpose} v1\0${p.installId}\0${time}`);
        const sig = new Uint8Array(await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, keys.privateKey, message));
        return { installId: p.installId, time, signature: b64u(sig) };
      },
      tokenRequest(time) {
        return p.signed('token', time).then((body) => request('POST', '/v1/token', { body }));
      },
      async join() {
        const r = await p.tokenRequest();
        assert.equal(r.status, 200, JSON.stringify(r.body));
        p.token = r.body.token;
        return r;
      },
      moor: (body) => request('PUT', '/v1/mooring', { body, token: p.token }),
      dark: (body) => request('DELETE', '/v1/mooring', { body, token: p.token }),
      look: (body) => request('POST', '/v1/look', { body, token: p.token }),
      report: (body) => request('POST', '/v1/report', { body, token: p.token }),
      hail: (method, slot, suffix = '', body) => request(method, `/v1/hail/${slot}${suffix}`, { body, token: p.token }),
      async leave(extra = {}, { withToken = true } = {}) {
        const body = { ...(await p.signed('leave')), ...extra };
        return request('POST', '/v1/leave', { body, token: withToken ? p.token : undefined });
      },
      // Shorthands for the common writes.
      anchor: (extra = {}) =>
        p.moor({ state: 'anchored', harbour: true, place: PUB, square: SQUARE, expiresAt: now + 2 * 3600, ...extra }),
      underWay: (extra = {}) =>
        p.moor({ state: 'underWay', harbour: true, place: PUB, square: SQUARE, expiresAt: now + 45 * 60, ...extra }),
    };
    if (join) await p.join();
    return p;
  }

  // A phone's charts side: a key of its own, registered apart from any harbour
  // key, and the night's charts token signed with it.
  async function chartsPhone({ join = true } = {}) {
    const key = await phone({ join: false });
    const c = {
      key,
      token: null,
      tokenRequest: (time) => key.signed('charts', time).then((body) => request('POST', '/v1/charts/token', { body })),
      async join() {
        const r = await c.tokenRequest();
        assert.equal(r.status, 200, JSON.stringify(r.body));
        c.token = r.body.token;
        return r;
      },
      sound: (body, headers) => request('POST', '/v1/charts/sound', { body, token: c.token, headers }),
      times: (body, headers) => request('POST', '/v1/charts/times', { body, token: c.token, headers }),
    };
    if (join) await c.join();
    return c;
  }

  async function phones(n) {
    const out = [];
    for (let i = 0; i < n; i++) out.push(await phone());
    return out;
  }

  return {
    d1,
    cache,
    env: environment,
    request,
    phone,
    phones,
    chartsPhone,
    sweep: () => worker.scheduled({ cron: '*/10 * * * *', scheduledTime: now * 1000 }, environment, ctx),
    noon: () => worker.scheduled({ cron: '0 12 * * *', scheduledTime: now * 1000 }, environment, ctx),
    // A new isolate in the same Cloudflare location: empty memory, same D1 and cache.
    restart() {
      worker = make();
    },
    get now() {
      return now;
    },
    advance(seconds) {
      now += seconds;
    },
    // Moves to the next 10-minute step boundary, at least `seconds` from now.
    advanceToStep(seconds = 0) {
      now += seconds;
      now += (600 - (now % 600)) % 600;
    },
  };
}
