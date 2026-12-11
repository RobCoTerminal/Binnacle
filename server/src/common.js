// Validators and SQL shared by the routes.

import { unb64u } from './bytes.js';
import { parseSquare } from './counts.js';
import { badRequest, rule, tooLarge } from './http.js';
import { RULES } from './rules.js';

const PLACE = /^[A-Za-z0-9._-]{1,64}$/; // an Apple Place ID, opaque

export function placeOf(v) {
  if (typeof v !== 'string' || !PLACE.test(v)) throw badRequest();
  return v;
}

export function squareOf(v) {
  const sq = parseSquare(v);
  if (!sq) throw badRequest();
  return sq;
}

const bytesOf = (v, length) => {
  const b = unb64u(v);
  if (!b || b.length !== length) throw badRequest();
  return v;
};

export const tagOf = (v) => bytesOf(v, 16); // a crew note's tag
export const slotOf = (v) => bytesOf(v, 16); // a bring-aboard slot

// A sealed box: base64url, 1–400 bytes.
export function boxOf(v) {
  if (typeof v !== 'string') throw badRequest();
  const b = unb64u(v);
  if (!b || b.length === 0) throw badRequest();
  if (b.length > RULES.maxBox) throw tooLarge();
  return v;
}

// An optional array of at most `max` items, each checked by `each`, with no
// item twice. More than `max` is 422 "rule".
export function list(v, max, each, key = (x) => x) {
  if (v === undefined) return [];
  if (!Array.isArray(v)) throw badRequest();
  if (v.length > max) throw rule();
  const out = v.map(each);
  if (new Set(out.map(key)).size !== out.length) throw badRequest();
  return out;
}

// The handles a request ends: those its install holds through device rows
// (under today's and the previous salt), plus any named directly. ?1 is
// {"macs": [...], "handles": [...]}.
const HANDLES = `(SELECT handle FROM device WHERE mac IN (SELECT value FROM json_each(?1, '$.macs'))
                  UNION SELECT value FROM json_each(?1, '$.handles'))`;

// Ends handles: a wake for any counted mooring, then their notes, slots and
// moorings. Run before the device rows go, since HANDLES reads them. A state
// still live leaves a wake counted until `countsUntil`; one that has lapsed but
// is still counted keeps the counts_until it already had.
export function endHandles(who, now, countsUntil) {
  return [
    [
      `INSERT INTO wake (place, square, state, counts_from, counts_until)
       SELECT place, square, state, counts_from, CASE WHEN expires_at > ?3 THEN ?2 ELSE counts_until END FROM mooring
        WHERE handle IN ${HANDLES} AND harbour = 1 AND state > 0 AND counts_from <= ?3 AND counts_until > ?3`,
      who,
      countsUntil,
      now,
    ],
    [
      `DELETE FROM note WHERE handle IN ${HANDLES}
          AND tag IN (SELECT j.value FROM mooring m, json_each(m.tags) j WHERE m.handle IN ${HANDLES})`,
      who,
    ],
    [`DELETE FROM hail WHERE opener IN ${HANDLES} OR asker IN ${HANDLES}`, who],
    [`DELETE FROM mooring WHERE handle IN ${HANDLES}`, who],
  ];
}

// Device rows by their key alone, so the delete is a primary-key lookup, never
// a scan of the table. ?1 is a JSON array of MACs.
export const deleteDevices = (macs) => [
  'DELETE FROM device WHERE mac IN (SELECT value FROM json_each(?1))',
  JSON.stringify(macs),
];

// The salt turns at 12:00 UTC. Day n runs from n days after 1970-01-01T12:00Z.
export const saltDay = (t) => Math.floor((t - RULES.saltHour * 3600) / 86400);
export const saltStart = (day) => day * 86400 + RULES.saltHour * 3600;
export const SALTS_SQL = 'SELECT day, key FROM salt WHERE day IN (?1, ?1 - 1)';
