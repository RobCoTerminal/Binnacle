// The scheduled handler's work. Every 10 minutes: delete the notes of states
// that have lapsed, clear states no longer counted, and delete lapsed wakes,
// slots, device rows, moorings whose token has ended, a salt no live token can
// use, and charts counts whose night or Google day is over. At 12:00 UTC: the
// day's new salt, reports over 90 days and installs unused for 180 days.

import { b64u } from './bytes.js';
import { saltDay, saltStart } from './common.js';
import { stepOf } from './counts.js';
import { googleDay } from './google.js';
import { RULES } from './rules.js';

export async function sweep(db, now) {
  // States and wakes go at the current step's start, not now, so a square's
  // answer for this step stays the same however late its cache misses come.
  const step = stepOf(now);
  const day = saltDay(now);
  await db.batch([
    // Notes are served only while their writer's state is live; once it has
    // lapsed they go. One primary-key read of the writer's mooring per note.
    [
      `DELETE FROM note WHERE expires_at <= ?1
          OR NOT EXISTS (SELECT 1 FROM mooring m WHERE m.handle = note.handle AND m.state > 0 AND m.expires_at > ?1)`,
      now,
    ],
    // A lapsed state stays counted until its counts_until, then is cleared.
    [
      `UPDATE mooring SET harbour = 0, place = NULL, square = NULL, state = 0, riding_until = NULL, counts_from = 0,
              counts_until = 0, tags = '[]'
        WHERE state > 0 AND expires_at <= ?1 AND counts_until <= ?1`,
      step,
    ],
    ['DELETE FROM mooring WHERE ends_at <= ?', now],
    ['DELETE FROM wake WHERE counts_until <= ?', step],
    ['DELETE FROM hail WHERE expires_at <= ?', now],
    ['DELETE FROM device WHERE expires_at <= ?', now],
    ['DELETE FROM salt WHERE day < ?1 - 1 OR (day = ?1 - 1 AND ?2 >= ?3)', day, now, saltStart(day) + RULES.tokenTtl],
    ['DELETE FROM charts_phone WHERE night < ?', day],
    ['DELETE FROM charts_day WHERE day < ?', googleDay(now).day],
  ]);
}

export async function noon(db, now, random) {
  await db.batch([
    ['INSERT INTO salt (day, key) VALUES (?, ?) ON CONFLICT(day) DO NOTHING', saltDay(now), b64u(random(32))],
    ['DELETE FROM report WHERE created_at < ?', now - RULES.reportDays * 86400],
    ['DELETE FROM install WHERE last_used < ?', now - RULES.installDays * 86400],
  ]);
}
