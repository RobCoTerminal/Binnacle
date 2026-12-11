// Counts per map square: what strangers see. Words, never integers, nothing
// below three, as of the start of the current 10-minute step, and cached per
// square and step so that many readers cost one query.

import { RULES } from './rules.js';

// "x.y": Web Mercator tile numbers at zoom 12, 0–4095 each, with no leading zeros
// so that each square has one cache key.
const SQUARE = /^(0|[1-9]\d{0,3})\.(0|[1-9]\d{0,3})$/;

export function parseSquare(text) {
  const m = typeof text === 'string' ? SQUARE.exec(text) : null;
  if (!m) return null;
  const x = Number(m[1]);
  const y = Number(m[2]);
  if (x > 4095 || y > 4095) return null;
  return { key: `${x}.${y}`, n: x * 4096 + y };
}

export const squareKey = (n) => `${Math.floor(n / 4096)}.${n % 4096}`;

export const stepOf = (now) => now - (now % RULES.step);

export function anchoredWord(n) {
  return n >= RULES.severalFrom ? 'several' : n >= RULES.countFloor ? 'few' : 'nothing';
}

export function headingWord(n) {
  return n >= RULES.severalFrom ? 'several' : n >= RULES.countFloor ? 'some' : 'nothing';
}

// Counted rows as of ?1 (the step's start): moorings seen by the harbour from
// their counts_from until their counts_until (a random 5–20 minutes after they
// lapse), and wakes until their counts_until. The riding light needs three
// anchored rows that are live, not lapsed rows or wakes, so one person's own
// comings and goings can't light it. Places under the floor are dropped in SQL;
// the Worker turns the rest into words.
export const SQUARES_SQL = `
SELECT square, place,
       SUM(state = 2) AS anchored, SUM(state = 1) AS heading, SUM(moored) AS moored, MAX(riding) AS riding
  FROM (SELECT square, place, state, (state = 2 AND expires_at > ?1) AS moored,
               (state = 2 AND expires_at > ?1 AND riding_until > ?1) AS riding
          FROM mooring
         WHERE square IN (SELECT value FROM json_each(?2)) AND harbour = 1
           AND state > 0 AND counts_from <= ?1 AND counts_until > ?1
        UNION ALL
        SELECT square, place, state, 0, 0
          FROM wake
         WHERE square IN (SELECT value FROM json_each(?2))
           AND counts_from <= ?1 AND counts_until > ?1)
 GROUP BY square, place
HAVING SUM(state = 2) >= ?3 OR SUM(state = 1) >= ?3`;

// rows → { "x.y": { place: { anchored, heading, riding } } }, with an empty
// object for every square asked about that has nothing to report.
export function answersFrom(rows, squares) {
  const out = Object.fromEntries(squares.map((s) => [s.key, {}]));
  for (const r of rows) {
    const anchored = anchoredWord(r.anchored);
    const heading = headingWord(r.heading);
    if (anchored === 'nothing' && heading === 'nothing') continue;
    const riding = anchored !== 'nothing' && r.moored >= RULES.countFloor && r.riding === 1;
    out[squareKey(r.square)][r.place] = { anchored, heading, riding };
  }
  return out;
}

// Square answers for one step: from the isolate's memory, then the Cache API
// (per Cloudflare location), then one D1 query for every square still missing.
export class SquareCounts {
  constructor() {
    this.memory = new Map(); // "x.y@step" → answer
    this.pending = new Map(); // "x.y@step" → Promise<answer>
    this.memoryStep = 0;
  }

  async get({ squares, step, now, db, cache, origin, waitUntil }) {
    if (step !== this.memoryStep) {
      this.memory.clear();
      this.memoryStep = step;
    }
    const out = {};
    const waits = [];
    let missing = [];
    for (const sq of squares) {
      const id = `${sq.key}@${step}`;
      if (this.memory.has(id)) out[sq.key] = this.memory.get(id);
      else if (this.pending.has(id)) waits.push(this.pending.get(id).then((a) => (out[sq.key] = a)));
      else missing.push(sq);
    }
    if (missing.length && cache) {
      const found = await Promise.all(missing.map((sq) => this.fromCache(cache, cacheUrl(origin, sq.key, step))));
      missing = missing.filter((sq, i) => {
        if (!found[i]) return true;
        out[sq.key] = found[i];
        this.remember(`${sq.key}@${step}`, found[i]);
        return false;
      });
    }
    if (missing.length) {
      const query = db
        .all(SQUARES_SQL, step, JSON.stringify(missing.map((sq) => sq.n)), RULES.countFloor)
        .then((rows) => answersFrom(rows, missing));
      for (const sq of missing) {
        const shared = query.then((all) => all[sq.key]);
        shared.catch(() => {}); // a failure reaches whoever waits on it, not the isolate
        this.pending.set(`${sq.key}@${step}`, shared);
      }
      try {
        const all = await query;
        const maxAge = step + RULES.step + RULES.cacheGrace - now;
        for (const sq of missing) {
          out[sq.key] = all[sq.key];
          this.remember(`${sq.key}@${step}`, all[sq.key]);
          if (cache) waitUntil(this.toCache(cache, cacheUrl(origin, sq.key, step), all[sq.key], maxAge));
        }
      } finally {
        for (const sq of missing) this.pending.delete(`${sq.key}@${step}`);
      }
    }
    await Promise.all(waits);
    return out;
  }

  remember(id, answer) {
    if (this.memory.size > 4096) this.memory.clear();
    this.memory.set(id, answer);
  }

  async fromCache(cache, url) {
    try {
      const hit = await cache.match(new Request(url));
      return hit ? await hit.json() : null;
    } catch {
      return null;
    }
  }

  async toCache(cache, url, answer, maxAge) {
    try {
      const body = JSON.stringify(answer);
      await cache.put(
        new Request(url),
        new Response(body, {
          headers: { 'Content-Type': 'application/json', 'Cache-Control': `public, max-age=${Math.max(1, maxAge)}` },
        }),
      );
    } catch {
      // Caching is an optimisation; a failed put costs only another query.
    }
  }
}

// A made-up GET URL on the harbour's own host, which is never routed: the Cache
// API needs a URL as its key.
export const cacheUrl = (origin, key, step) => `${origin}/_cache/v1/${key}/${step}`;
