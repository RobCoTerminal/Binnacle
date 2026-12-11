// Looking, showing yourself, going dark, and reporting a problem.

import { b64u } from './bytes.js';
import { boxOf, list, placeOf, slotOf, squareOf, tagOf } from './common.js';
import { stepOf } from './counts.js';
import { slotView } from './hail.js';
import { badRequest, isInt, json, limited, noContent, notAllowed, readBody, rule, strict, tooLarge } from './http.js';
import { RULES, STATE } from './rules.js';

// POST /v1/look — the one call the phone makes while the compass or the
// harbour sheet is on screen: counts for up to 4 map squares, crew notes by
// tag, and bring-aboard slots. No place, pub, position or callsign is in it.
export async function look(c) {
  const tok = await c.auth();
  const wait = c.memory.looks.hit(tok.h, c.now);
  if (wait) throw limited(wait);
  const body = strict(await readBody(c.req, { optional: true }), ['squares', 'tags', 'slots']);
  const squares = list(body.squares, RULES.maxSquares, squareOf, (s) => s.key);
  const tags = list(body.tags, RULES.maxTags, tagOf);
  const slots = list(body.slots, RULES.maxLookSlots, slotOf);
  const step = stepOf(c.now);
  const [counts, notes, hails] = await Promise.all([
    squares.length
      ? c.memory.squares.get({ squares, step, now: c.now, db: c.db, cache: c.cache, origin: c.origin, waitUntil: c.waitUntil })
      : {},
    // A note is served only while its writer's state is live: one primary-key
    // read of the writer's mooring per note, instead of a rewrite per renewal.
    tags.length
      ? c.db.all(
          `SELECT n.tag, n.box FROM note n JOIN mooring m ON m.handle = n.handle
            WHERE n.tag IN (SELECT value FROM json_each(?1)) AND n.expires_at > ?2 AND m.state > 0 AND m.expires_at > ?2`,
          JSON.stringify(tags),
          c.now,
        )
      : [],
    slots.length
      ? c.db.all('SELECT * FROM hail WHERE slot IN (SELECT value FROM json_each(?1)) AND expires_at > ?2', JSON.stringify(slots), c.now)
      : [],
  ]);
  const out = { step, nextStep: step + RULES.step, squares: {}, notes: {}, slots: {} };
  for (const sq of squares) out.squares[sq.key] = counts[sq.key];
  for (const n of notes) out.notes[n.tag] = n.box;
  for (const row of hails) {
    if (row.opener !== tok.h && row.asker !== tok.h) continue;
    out.slots[row.slot] = await slotView(c, row, tok.h);
  }
  return json(200, out);
}

// PUT /v1/mooring — show yourself under way or at anchor, or change what you show.
export async function moor(c) {
  const tok = await c.auth();
  const body = strict(await readBody(c.req), ['state', 'harbour', 'place', 'square', 'ridingUntil', 'expiresAt', 'notes', 'dropTags']);
  const state = { underWay: STATE.underWay, anchored: STATE.anchored }[body.state];
  if (!state || typeof body.harbour !== 'boolean' || !isInt(body.expiresAt)) throw badRequest();
  if (body.ridingUntil !== undefined && !isInt(body.ridingUntil)) throw badRequest();
  // With "crew only" the pub never reaches the server, so a place or square is refused.
  let place = null;
  let square = null;
  if (body.harbour) {
    place = placeOf(body.place);
    square = squareOf(body.square).n;
  } else {
    for (const field of ['place', 'square']) if (field in body) throw notAllowed(field);
  }
  if (body.ridingUntil !== undefined && state !== STATE.anchored) throw rule();
  const notes = list(
    body.notes,
    RULES.maxNotes,
    (n) => {
      if (n === null || typeof n !== 'object' || Array.isArray(n)) throw badRequest();
      strict(n, ['tag', 'box']);
      return { tag: tagOf(n.tag), box: boxOf(n.box) };
    },
    (n) => n.tag,
  );
  const drops = list(body.dropTags, RULES.maxTags, tagOf);
  if (notes.some((n) => drops.includes(n.tag))) throw badRequest();

  const now = c.now;
  const [rows, held] = await c.db.batch([
    ['SELECT * FROM mooring WHERE handle = ?', tok.h],
    [
      `SELECT tag, handle, expires_at FROM note
        WHERE tag IN (SELECT value FROM json_each(?1)
                      UNION SELECT j.value FROM mooring m, json_each(m.tags) j WHERE m.handle = ?2)`,
      JSON.stringify(notes.map((n) => n.tag)),
      tok.h,
    ],
  ]);
  const row = rows[0];
  if (!row) await c.tokenGone(tok);

  const hour = Math.floor(now / 3600);
  const writesHour = row.hour === hour ? row.writes_hour : 0;
  if (writesHour >= RULES.writesPerHour) throw limited((hour + 1) * 3600 - now);
  if (row.writes >= RULES.writesPerHandle) throw limited(row.ends_at - now);

  // The phone's expiry, never past 06:00 local by its own reckoning; capped here
  // at an hour under way, 3 hours at anchor, and the token's end.
  const cap = state === STATE.anchored ? RULES.anchoredCap : RULES.underWayCap;
  const expiresAt = Math.min(body.expiresAt, now + cap, row.ends_at);
  if (expiresAt <= now) throw badRequest();

  // A renewal is the same live state, pub and Seen by with a later expiry: it
  // keeps counts_from, leaves no wake, and keeps the notes it doesn't resend.
  const harbour = body.harbour ? 1 : 0;
  const live = row.state > 0 && row.expires_at > now;
  const renewal = live && row.state === state && row.harbour === harbour && row.place === place && row.square === square;
  const counted = row.harbour === 1 && row.state > 0 && row.counts_from <= now && row.counts_until > now;
  const countsFrom = renewal ? row.counts_from : now + c.delay();
  // Counted until a random 5–20 minutes after it lapses, like a departure.
  const countsUntil = harbour ? expiresAt + c.delay() : expiresAt;

  // Notes: only the writer replaces its own. A tag whose live note another
  // handle wrote is skipped and named in the answer; the rest of the write goes.
  const byTag = new Map(held.map((r) => [r.tag, r]));
  const takenBy = (tag) => {
    const r = byTag.get(tag);
    return r && r.handle !== tok.h && r.expires_at > now;
  };
  const taken = notes.filter((n) => takenBy(n.tag)).map((n) => n.tag);
  const sent = notes.filter((n) => !taken.includes(n.tag));
  const sentTags = new Set(sent.map((n) => n.tag));
  const own = JSON.parse(row.tags).filter((t) => byTag.get(t)?.handle === tok.h);
  // Unsent notes describe the state they were written for: kept through a
  // renewal, deleted with any other change.
  const unsent = own.filter((t) => !sentTags.has(t) && !drops.includes(t));
  const gone = renewal ? drops : [...unsent, ...drops];
  const tags = new Set([...(renewal ? unsent : []), ...sentTags]);
  if (tags.size > RULES.maxNotes) throw rule();

  // The riding light: the phone sends when it lowers itself (3 hours from
  // raising, by the phone's clock), and the server caps that at 3 hours from
  // this write. A write that arrives late, held offline or by the limits, so
  // can't stretch it, and one that arrives after it has lowered leaves it down.
  let ridingUntil = body.ridingUntil === undefined ? null : Math.min(body.ridingUntil, now + RULES.ridingLight);
  if (ridingUntil !== null && ridingUntil <= now) ridingUntil = null;

  const writes = [
    renewal
      ? [
          // Only unindexed columns, so a renewal writes one row.
          `UPDATE mooring SET riding_until = ?1, counts_until = ?2, expires_at = ?3, tags = ?4, hour = ?5,
                  writes_hour = ?6, writes = writes + 1
            WHERE handle = ?7`,
          ridingUntil,
          countsUntil,
          expiresAt,
          JSON.stringify([...tags]),
          hour,
          writesHour + 1,
          tok.h,
        ]
      : [
          `UPDATE mooring SET harbour = ?1, place = ?2, square = ?3, state = ?4, riding_until = ?5, counts_from = ?6,
                  counts_until = ?7, expires_at = ?8, tags = ?9, hour = ?10, writes_hour = ?11, writes = writes + 1
            WHERE handle = ?12`,
          harbour,
          place,
          square,
          state,
          ridingUntil,
          countsFrom,
          countsUntil,
          expiresAt,
          JSON.stringify([...tags]),
          hour,
          writesHour + 1,
          tok.h,
        ],
  ];
  if (counted && !renewal) {
    writes.push([
      'INSERT INTO wake (place, square, state, counts_from, counts_until) VALUES (?, ?, ?, ?, ?)',
      row.place,
      row.square,
      row.state,
      row.counts_from,
      live ? now + c.delay() : row.counts_until,
    ]);
  }
  if (gone.length) {
    writes.push(['DELETE FROM note WHERE handle = ?1 AND tag IN (SELECT value FROM json_each(?2))', tok.h, JSON.stringify(gone)]);
  }
  if (sent.length) {
    // A note lives until the token ends; it's served only while this state is.
    writes.push([
      `INSERT INTO note (tag, handle, box, expires_at)
       SELECT json_extract(value, '$.tag'), ?1, json_extract(value, '$.box'), ?2 FROM json_each(?3) WHERE true
       ON CONFLICT(tag) DO UPDATE SET handle = excluded.handle, box = excluded.box, expires_at = excluded.expires_at
        WHERE note.handle = excluded.handle OR note.expires_at <= ?4`,
      tok.h,
      row.ends_at,
      JSON.stringify(sent),
      now,
    ]);
  }
  await c.db.batch(writes);
  const out = { expiresAt };
  if (ridingUntil) out.ridingUntil = ridingUntil;
  if (taken.length) out.taken = taken;
  return json(200, out);
}

// DELETE /v1/mooring — go dark or weigh anchor. Not held to the write limits,
// and takes no body: anything sent is ignored, so going dark is never refused.
// Ends the state, leaving a wake if it was counted, and deletes this handle's
// notes (from its own list of tags). The row stays, empty, holding the write
// counts until the token ends.
export async function unmoor(c) {
  const tok = await c.auth();
  const [, , cleared] = await c.db.batch([
    [
      `INSERT INTO wake (place, square, state, counts_from, counts_until)
       SELECT place, square, state, counts_from, CASE WHEN expires_at > ?3 THEN ?2 ELSE counts_until END FROM mooring
        WHERE handle = ?1 AND harbour = 1 AND state > 0 AND counts_from <= ?3 AND counts_until > ?3`,
      tok.h,
      c.now + c.delay(),
      c.now,
    ],
    [
      `DELETE FROM note WHERE handle = ?1
          AND tag IN (SELECT j.value FROM mooring m, json_each(m.tags) j WHERE m.handle = ?1)`,
      tok.h,
    ],
    [
      `UPDATE mooring SET harbour = 0, place = NULL, square = NULL, state = 0, riding_until = NULL,
              counts_from = 0, counts_until = 0, expires_at = 0, tags = '[]'
        WHERE handle = ? RETURNING handle`,
      tok.h,
    ],
  ]);
  if (cleared.length === 0) await c.tokenGone(tok);
  return noContent();
}

const CATEGORIES = ['crew', 'under18', 'safety', 'other'];

// POST /v1/report — kept with its date and nothing that says who sent it.
export async function report(c) {
  const tok = await c.auth();
  const body = strict(await readBody(c.req), ['category', 'text', 'replyTo']);
  if (!CATEGORIES.includes(body.category) || typeof body.text !== 'string') throw badRequest();
  if (body.replyTo !== undefined && (typeof body.replyTo !== 'string' || body.replyTo.length === 0)) throw badRequest();
  // Lengths in Unicode code points, as the phone counts them.
  if ([...body.text].length > RULES.reportText || [...(body.replyTo ?? '')].length > RULES.replyTo) throw tooLarge();
  const counted = await c.db.all(
    'UPDATE mooring SET reports = reports + 1 WHERE handle = ? AND reports < ? RETURNING reports',
    tok.h,
    RULES.reportsPerHandle,
  );
  if (counted.length === 0) {
    const row = await c.db.first('SELECT ends_at FROM mooring WHERE handle = ?', tok.h);
    if (!row) await c.tokenGone(tok);
    throw limited(row.ends_at - c.now);
  }
  await c.db.run(
    'INSERT INTO report (id, created_at, category, body, reply_to) VALUES (?, ?, ?, ?, ?)',
    b64u(c.random(16)),
    c.now - (c.now % 86400),
    body.category,
    body.text,
    body.replyTo ?? null,
  );
  return json(202, { received: true });
}
