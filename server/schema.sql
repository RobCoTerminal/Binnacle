-- The harbour's D1 database. Create it with
--   wrangler d1 execute binnacle-harbour --remote --file schema.sql
--
-- No column holds a coordinate, distance, bearing, speed, accuracy, IP address,
-- user agent or name. Binary values (keys, handles, tags, slots, boxes) are
-- base64url text. Times are whole seconds since 1970, UTC.
--
-- D1 counts each index entry written as a row written, so tables are
-- WITHOUT ROWID where they have a natural key, and the only secondary indexes
-- are on map squares. A renewal's UPDATE names no indexed column, and the crew
-- notes aren't rewritten for it, so it costs one row. The sweeps scan the
-- small tables; expiry indexes would cost a write each and come only if the
-- harbour outgrows the free plan's reads, which last longer than its writes.

-- An install key (kind 1, the starter build) or an App Attest key (kind 2).
CREATE TABLE IF NOT EXISTS install (
  id         TEXT PRIMARY KEY,            -- base64url SHA-256 of the key, or App Attest's key ID
  public_key TEXT NOT NULL,               -- 65-byte uncompressed P-256 point
  kind       INTEGER NOT NULL,            -- 1 install key, 2 App Attest
  last_time  INTEGER NOT NULL DEFAULT 0,  -- the last signed time accepted for a token
  counter    INTEGER NOT NULL DEFAULT 0,  -- App Attest's counter
  tokens_day INTEGER NOT NULL DEFAULT 0,  -- the UTC day of the last token
  tokens     INTEGER NOT NULL DEFAULT 0,  -- tokens that day
  last_used  INTEGER NOT NULL             -- deleted after 180 days unused
) WITHOUT ROWID;

-- The salt that hides installs in device rows. A new one each day at 12:00 UTC;
-- the one before is kept only while tokens made with it can still be live.
CREATE TABLE IF NOT EXISTS salt (
  day INTEGER PRIMARY KEY,                -- days since 1970-01-01T12:00Z
  key TEXT NOT NULL
) WITHOUT ROWID;

-- One live handle per install. Gone when its token expires.
CREATE TABLE IF NOT EXISTS device (
  mac        TEXT PRIMARY KEY,            -- HMAC(the day's salt, install id)
  handle     TEXT NOT NULL,
  expires_at INTEGER NOT NULL
) WITHOUT ROWID;

-- One row per live handle, made with its token and gone when the token expires.
-- The place and map square are filled in only while the person is seen by the
-- harbour; with "crew only" the server never learns the pub.
CREATE TABLE IF NOT EXISTS mooring (
  handle       TEXT PRIMARY KEY,
  ends_at      INTEGER NOT NULL,          -- the token's expiry
  harbour      INTEGER NOT NULL DEFAULT 0,-- 1: seen by the harbour
  place        TEXT,                      -- Apple Place ID, only when harbour = 1
  square       INTEGER,                   -- x * 4096 + y at zoom 12, only when harbour = 1
  state        INTEGER NOT NULL DEFAULT 0,-- 0 dark, 1 under way, 2 anchored
  riding_until INTEGER,                   -- the riding light: the phone's time, at most 3 hours from each write
  counts_from  INTEGER NOT NULL DEFAULT 0,-- a random 5–20 minutes after the write
  counts_until INTEGER NOT NULL DEFAULT 0,-- a random 5–20 minutes after expires_at, when seen by the harbour
  expires_at   INTEGER NOT NULL DEFAULT 0,
  tags         TEXT NOT NULL DEFAULT '[]',-- this handle's live note tags (JSON)
  hour         INTEGER NOT NULL DEFAULT 0,-- the UTC hour of writes_hour
  writes_hour  INTEGER NOT NULL DEFAULT 0,
  writes       INTEGER NOT NULL DEFAULT 0,
  slots        INTEGER NOT NULL DEFAULT 0,
  reports      INTEGER NOT NULL DEFAULT 0
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS mooring_square ON mooring(square) WHERE harbour = 1;

-- A departure that's still counted: no handle, counted for a random 5–20 minutes.
CREATE TABLE IF NOT EXISTS wake (
  id           INTEGER PRIMARY KEY,
  place        TEXT NOT NULL,
  square       INTEGER NOT NULL,
  state        INTEGER NOT NULL,
  counts_from  INTEGER NOT NULL,          -- copied from the mooring it replaces
  counts_until INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS wake_square ON wake(square);

-- A sealed note for one crew member. Served only for its exact tag, and only
-- while its writer's state is live, so a renewal needn't rewrite it; replaced
-- or deleted only by the handle that wrote it. The sweep deletes it once its
-- writer's state has lapsed.
CREATE TABLE IF NOT EXISTS note (
  tag        TEXT PRIMARY KEY,            -- 16 bytes
  handle     TEXT NOT NULL,
  box        TEXT NOT NULL,               -- at most 400 bytes, sealed on the phone
  expires_at INTEGER NOT NULL             -- the writer's token's end
) WITHOUT ROWID;

-- A bring-aboard slot: one ask, one reply from its opener, one confirm from its asker.
CREATE TABLE IF NOT EXISTS hail (
  slot       TEXT PRIMARY KEY,            -- 16 random bytes from the opener's phone
  opener     TEXT NOT NULL,               -- handle
  asker      TEXT,                        -- handle
  ask_pub    TEXT,                        -- the asker's X25519 public key
  ask_box    TEXT,
  reply      TEXT,
  confirm    TEXT,
  expires_at INTEGER NOT NULL
) WITHOUT ROWID;

-- Report a problem. Nothing says who sent it. Read in the Cloudflare
-- dashboard's D1 console; deleted after 90 days.
CREATE TABLE IF NOT EXISTS report (
  id         TEXT PRIMARY KEY,
  created_at INTEGER NOT NULL,            -- the UTC date (00:00), not the moment
  category   TEXT NOT NULL,
  body       TEXT NOT NULL,
  reply_to   TEXT
) WITHOUT ROWID;

-- Charts (src/charts.js): how many charts calls a phone has made tonight, under
-- its night's charts ID. The ID is an HMAC of its charts key's install ID under
-- the day's salt, with its own label: never a harbour handle or device MAC, and
-- no other table names it. No square, origin, place or answer is kept. Deleted by
-- the sweep once its night has turned (12:00 UTC).
CREATE TABLE IF NOT EXISTS charts_phone (
  id        TEXT PRIMARY KEY,             -- the night's charts ID, from the charts token
  night     INTEGER NOT NULL,             -- the salt day it counts for
  minute    INTEGER NOT NULL,             -- the UTC minute of in_minute
  in_minute INTEGER NOT NULL,
  in_night  INTEGER NOT NULL
) WITHOUT ROWID;

-- Charts: Google requests by everyone, per kind and Google day (midnight
-- Pacific, when Google's daily quotas reset), for the soft caps. Deleted by
-- the sweep once its day is over.
CREATE TABLE IF NOT EXISTS charts_day (
  kind TEXT NOT NULL,                     -- 'search' or 'route'
  day  INTEGER NOT NULL,                  -- the Pacific date, days since 1970
  used INTEGER NOT NULL,
  PRIMARY KEY (kind, day)
) WITHOUT ROWID;
