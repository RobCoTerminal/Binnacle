// Responses, errors and strict request bodies.

import { RULES } from './rules.js';

export class HttpError extends Error {
  constructor(status, code, extra = {}) {
    super(code);
    this.status = status;
    this.code = code;
    this.extra = extra;
  }
}

export const fail = (status, code, extra) => new HttpError(status, code, extra);
export const badRequest = () => fail(400, 'bad_request');
export const notAllowed = (field) => fail(400, 'field_not_allowed', { field });
export const rule = () => fail(422, 'rule');
export const tooLarge = () => fail(413, 'too_large');
export const limited = (retryAfter) => fail(429, 'rate_limited', { retryAfter: Math.max(1, Math.ceil(retryAfter)) });

const API_HEADERS = {
  'Content-Type': 'application/json; charset=utf-8',
  'Cache-Control': 'no-store',
  'X-Content-Type-Options': 'nosniff',
};

export function json(status, body, headers = {}) {
  return new Response(JSON.stringify(body), { status, headers: { ...API_HEADERS, ...headers } });
}

export function noContent() {
  return new Response(null, { status: 204, headers: { 'Cache-Control': 'no-store' } });
}

export function errorResponse(err) {
  const headers = {};
  if (err.extra.retryAfter !== undefined) headers['Retry-After'] = String(err.extra.retryAfter);
  return json(err.status, { error: err.code, ...err.extra }, headers);
}

// Reads a JSON object of at most 16 KB, without buffering more than that.
export async function readBody(request, { optional = false } = {}) {
  const declared = Number(request.headers.get('Content-Length'));
  if (declared > RULES.maxBody) throw tooLarge();
  let bytes = new Uint8Array(0);
  if (request.body) {
    const reader = request.body.getReader();
    const chunks = [];
    let total = 0;
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.length;
      if (total > RULES.maxBody) {
        await reader.cancel();
        throw tooLarge();
      }
      chunks.push(value);
    }
    bytes = new Uint8Array(total);
    let at = 0;
    for (const c of chunks) {
      bytes.set(c, at);
      at += c.length;
    }
  }
  if (bytes.length === 0) {
    if (optional) return {};
    throw badRequest();
  }
  let value;
  try {
    value = JSON.parse(new TextDecoder('utf-8', { fatal: true }).decode(bytes));
  } catch {
    throw badRequest();
  }
  if (value === null || typeof value !== 'object' || Array.isArray(value)) throw badRequest();
  return value;
}

// Refuses any field the call doesn't expect, naming it. This is what keeps a
// coordinate, accuracy, speed, heading or time out of the harbour: there is
// nowhere for one to go, and a body that carries one is turned away whole.
export function strict(body, allowed) {
  for (const key of Object.keys(body)) {
    if (!allowed.includes(key)) throw notAllowed(key);
  }
  return body;
}

export const isInt = (v) => Number.isSafeInteger(v);
