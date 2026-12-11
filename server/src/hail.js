// Bringing aboard. A slot is 16 random bytes from the opener's phone. The
// server sees only slots, the asker's X25519 public key and sealed boxes; the
// words and names are inside the boxes. One ask; only the opener replies and
// only the asker confirms. A slot lives for its ttl, or until the opener has
// read the confirm.

import { boxOf } from './common.js';
import { badRequest, fail, json, limited, noContent, readBody, strict } from './http.js';
import { unb64u } from './bytes.js';
import { RULES } from './rules.js';

// What GET /v1/hail/{slot} returns: only the parts that exist. Once the opener
// has read a confirm, the slot is deleted.
export async function slotView(c, row, handle) {
  const out = {};
  if (row.ask_pub) out.ask = { pub: row.ask_pub, box: row.ask_box };
  if (row.reply) out.reply = row.reply;
  if (row.confirm) out.confirm = row.confirm;
  out.expiresAt = row.expires_at;
  if (row.confirm && row.opener === handle) await c.db.run('DELETE FROM hail WHERE slot = ?', row.slot);
  return out;
}

async function handleRow(c, tok) {
  const row = await c.db.first('SELECT slots, ends_at FROM mooring WHERE handle = ?', tok.h);
  if (!row) await c.tokenGone(tok);
  if (row.slots >= RULES.slotsPerHandle) throw limited(row.ends_at - c.now);
  return row;
}

// Why a conditional write didn't land: 404 lapsed or unknown, 403 the wrong
// side, else 409 already done.
async function refuse(c, slot, mayAct) {
  const row = await c.db.first('SELECT opener, asker, expires_at FROM hail WHERE slot = ?', slot);
  if (!row || row.expires_at <= c.now) throw fail(404, 'not_found');
  if (!mayAct(row)) throw fail(403, 'not_yours');
  throw fail(409, 'slot_used');
}

// PUT /v1/hail/{slot} — A opens a slot: ttl 300 for a code, 900 for a link.
export async function openSlot(c, slot) {
  const tok = await c.auth();
  const body = strict(await readBody(c.req), ['ttl']);
  if (!RULES.slotTtls.includes(body.ttl)) throw badRequest();
  await handleRow(c, tok);
  const expiresAt = c.now + body.ttl;
  const [made] = await c.db.batch([
    [
      `INSERT INTO hail (slot, opener, expires_at) VALUES (?1, ?2, ?3)
       ON CONFLICT(slot) DO UPDATE SET opener = excluded.opener, asker = NULL, ask_pub = NULL, ask_box = NULL,
              reply = NULL, confirm = NULL, expires_at = excluded.expires_at
        WHERE hail.expires_at <= ?4
       RETURNING slot`,
      slot,
      tok.h,
      expiresAt,
      c.now,
    ],
    ['UPDATE mooring SET slots = slots + 1 WHERE handle = ?', tok.h],
  ]);
  if (made.length === 0) throw fail(409, 'slot_used');
  return json(201, { expiresAt });
}

// POST /v1/hail/{slot}/ask — B, after scanning A's code. Counts toward B's
// slots whether or not it lands, which also limits probing.
export async function ask(c, slot) {
  const tok = await c.auth();
  const body = strict(await readBody(c.req), ['pub', 'box']);
  const pub = unb64u(body.pub);
  if (!pub || pub.length !== 32) throw badRequest();
  boxOf(body.box);
  await handleRow(c, tok);
  const [asked] = await c.db.batch([
    [
      `UPDATE hail SET asker = ?1, ask_pub = ?2, ask_box = ?3
        WHERE slot = ?4 AND asker IS NULL AND opener != ?1 AND expires_at > ?5
       RETURNING expires_at`,
      tok.h,
      body.pub,
      body.box,
      slot,
      c.now,
    ],
    ['UPDATE mooring SET slots = slots + 1 WHERE handle = ?', tok.h],
  ]);
  if (asked.length === 0) await refuse(c, slot, (row) => row.opener !== tok.h);
  return json(201, { expiresAt: asked[0].expires_at });
}

// POST /v1/hail/{slot}/reply — A, once the words match and A taps Bring aboard.
export async function reply(c, slot) {
  const tok = await c.auth();
  const body = strict(await readBody(c.req), ['box']);
  boxOf(body.box);
  const done = await c.db.all(
    `UPDATE hail SET reply = ?1
      WHERE slot = ?2 AND opener = ?3 AND ask_pub IS NOT NULL AND reply IS NULL AND expires_at > ?4
     RETURNING expires_at`,
    body.box,
    slot,
    tok.h,
    c.now,
  );
  if (done.length === 0) await refuse(c, slot, (row) => row.opener === tok.h);
  return json(201, { expiresAt: done[0].expires_at });
}

// POST /v1/hail/{slot}/confirm — B, on Bring aboard or Not them (sealed).
export async function confirm(c, slot) {
  const tok = await c.auth();
  const body = strict(await readBody(c.req), ['box']);
  boxOf(body.box);
  const done = await c.db.all(
    `UPDATE hail SET confirm = ?1
      WHERE slot = ?2 AND asker = ?3 AND reply IS NOT NULL AND confirm IS NULL AND expires_at > ?4
     RETURNING expires_at`,
    body.box,
    slot,
    tok.h,
    c.now,
  );
  if (done.length === 0) await refuse(c, slot, (row) => row.asker === tok.h);
  return json(201, { expiresAt: done[0].expires_at });
}

// GET /v1/hail/{slot} — A or B polls.
export async function readSlot(c, slot) {
  const tok = await c.auth();
  const wait = c.memory.polls.hit(tok.h, c.now);
  if (wait) throw limited(wait);
  const row = await c.db.first('SELECT * FROM hail WHERE slot = ? AND expires_at > ?', slot, c.now);
  if (!row) throw fail(404, 'not_found');
  if (row.opener !== tok.h && row.asker !== tok.h) throw fail(403, 'not_yours');
  return json(200, await slotView(c, row, tok.h));
}

// DELETE /v1/hail/{slot} — A or B closes it.
export async function closeSlot(c, slot) {
  const tok = await c.auth();
  const row = await c.db.first('SELECT opener, asker FROM hail WHERE slot = ?', slot);
  if (!row) return noContent();
  if (row.opener !== tok.h && row.asker !== tok.h) throw fail(403, 'not_yours');
  await c.db.run('DELETE FROM hail WHERE slot = ?', slot);
  return noContent();
}
