# The harbour API

The HTTP API between Binnacle and the harbour server, version 1. `docs/social.md` has the design and the reasons; this is the contract both sides build to. The server is `server/`: a Cloudflare Worker with a D1 database, sized for the free plan. Nothing is deployed until the owner has bought the domain and says so. Numbers that `docs/social.md` lists as defaults are defaults here too.

The same Worker also carries the charts calls, the app's only way to Google (`docs/google.md`). They have their own token and identity and share nothing with the harbour but the Worker, the key registration and the proof format: see "Charts".

## Basics

- Base URL `https://harbour.<domain>/v1/`, HTTPS only.
- JSON in and out, UTF-8. Request bodies are at most 16 KB.
- Binary values (keys, tags, boxes, slots, signatures) are base64url without padding.
- Times are whole seconds since 1970, UTC. The server never needs local time: the phone works out 06:00 and noon itself, and the server only caps durations.
- Every request carries `Binnacle-Client: <version> (<build>)`. It isn't stored. Builds below the server's minimum get 426, except on `DELETE /v1/mooring` and `POST /v1/leave`: a phone told to update can still go dark at once, and leave.
- Every request except install, challenge, attest, token and the charts token carries `Authorization: Bearer <token>`. On leave it's optional. The charts calls carry a charts token, which the harbour's calls refuse, and the other way round.
- Bodies are strict. A field the server doesn't expect is refused with 400 `field_not_allowed`, which names it. So a coordinate, accuracy, speed, heading or time field can't be stored by mistake.
- Every `/v1/` response carries `Cache-Control: no-store`. The server's own caching is internal (see "Caching and jitter").
- A map square is `"x.y"`: Web Mercator tile numbers at zoom 12 (0–4095 each), computed on the phone from a pub's coordinate, never from a fix.
- A place is an Apple Place ID (`MKMapItem.identifier`, iOS 18), sent as an opaque string of 1–64 characters from `A–Z a–z 0–9 . _ -` (the exact format is unverified). The charts calls take Google's place IDs and their own square (see "Charts").
- The phone's clock is used only for expiries and signed times. A phone whose clock is wrong is told the server's time when it signs (see "Tokens").

## Calls

| Call | Proof | What |
|---|---|---|
| `POST /v1/install` | none | Register an install key (the starter build) |
| `POST /v1/challenge` | none | A challenge for App Attest |
| `POST /v1/attest` | none | Register an App Attest key |
| `POST /v1/token` | signature or assertion | The night's token |
| `POST /v1/look` | token | Counts, crew notes and bring-aboard replies |
| `PUT /v1/mooring` | token | Show yourself, or change what you show |
| `DELETE /v1/mooring` | token | Go dark or weigh anchor |
| `PUT /v1/hail/{slot}` | token | Open a bring-aboard slot |
| `POST /v1/hail/{slot}/ask`, `/reply`, `/confirm` | token | The bring-aboard exchange |
| `GET /v1/hail/{slot}` | token | Poll a slot |
| `DELETE /v1/hail/{slot}` | token | Close a slot |
| `POST /v1/report` | token | Report a problem |
| `POST /v1/leave` | signature or assertion, and the token if it has one | Leave the harbour; deletes everything |
| `POST /v1/charts/token` | signature or assertion, with the charts key | The night's charts token (see "Charts") |
| `POST /v1/charts/sound` | charts token | The places in one chart square, from Google |
| `POST /v1/charts/times` | charts token | Walking and driving times to one place, from Google |
| `GET /aboard` | none | The link's landing page, a static asset |
| `GET /.well-known/apple-app-site-association` | none | The universal-link file, made by the Worker from `APP_ID`; 404 until it's set |

## Status codes and errors

An error body is `{"error": "<code>"}`, with `"retryAfter": <seconds>` and a `Retry-After` header where waiting helps, `"field": "<name>"` for `field_not_allowed`, and `"serverTime": <seconds>` for a refused signed time.

| Status | `error` | When | The phone |
|---|---|---|---|
| 200, 201, 202, 204 | | Done | |
| 400 | `bad_request`, `field_not_allowed` | Malformed, or a field that isn't allowed | Doesn't retry; it's a bug |
| 401 | `token_missing`, `token_expired`, `token_invalid`, `token_replaced` | | Gets a new token once, then retries once |
| 403 | `attest_required`, `install_unknown`, `not_yours`, `proof_invalid` | Wrong proof, or someone else's slot. `attest_required`: an install key under `ATTEST=required`, or asking for a charts token unless `CHARTS_INSTALL_KEYS` is `true` (see "Charts"). `proof_invalid`: a signature, assertion, attestation or challenge that doesn't verify, or a signed time already used or more than 5 minutes off; a refused time also carries `"serverTime"` | `install_unknown`: registers again. `proof_invalid` on a token or leave: signs once more, its time moved by `serverTime` less its own clock (`HarbourReply.resign`); a second refusal is final. Otherwise "No word from the harbour" |
| 404 | `not_found` | A slot that's unknown or lapsed; challenge and attest while App Attest is off | "This code has run out." |
| 405 | `method_not_allowed` | A known path with the wrong method | |
| 409 | `slot_used` | A slot already asked, or already open | |
| 413 | `too_large` | Over 16 KB, a box over 400 bytes, or a report over its length | |
| 422 | `rule` | A riding light while under way; more than 4 squares, 24 tags or 24 notes; a chart square outside zooms 10–17 | |
| 426 | `upgrade` | Build below the minimum (never on going dark or leaving) | "Update Binnacle to use the harbour." Going dark still works; lowering the riding light goes dark |
| 429 | `rate_limited` | A limit below | Waits `retryAfter`, plus jitter |
| 500 | `not_configured`, `server_error` | A secret missing (for the charts calls, `GOOGLE_PLACES_KEY` too, or Google refusing it), or a bug | "No word from the harbour" |
| 502 | `charts_unavailable` | Charts only: Google failed, didn't answer in 8 s, or answered something unusable. `retryAfter` 30 where waiting helps | The charts client isn't built yet (`docs/charts-client.md`): a failed sounding, retried by the survey's own back-off, never at each `retryAfter`, since every try counts |
| 503 | `harbour_closed` | D1's daily limit reached (`retryAfter` runs to the next 00:00 UTC); any other D1 failure (60 s); or the owner's `CLOSED` switch (3600 s), which leaves Leave, key registration and the charts open | "No word from the harbour" until then |
| 503 | `charts_spent` | Charts only: the soft cap for everyone, or Google's quota. `retryAfter` runs to midnight Pacific, or 60 s after Google's per-minute quota | No Google until then; the chart in hand stands (`docs/google.md`, section 4) |
| Cloudflare's own page | Error 1027 | The Worker's daily requests are used up | Read as closed for an hour at most, and never past 00:00 UTC: a page isn't the harbour's own word |

These are all the codes there are. `server/tests/fixtures/wire.json` lists the harbour's, and both test suites check it: the server's that the harbour's code sends no other, the core's that `HarbourAPI.ErrorCode` knows each one. The charts calls' codes, the harbour's that apply plus `charts_spent` and `charts_unavailable`, are listed in `server/tests/fixtures/charts.json`, apart, so the harbour's list is unchanged. The server's test checks that list is exactly what the charts' own code and the harbour code they run through (routing, proofs, tokens, bodies) can send, less the two codes only harbour calls send there (`not_found` and `token_replaced`).

Any answer that isn't JSON from the harbour (Cloudflare's pages, a captive Wi-Fi portal) reads as "No word from the harbour". A Cloudflare page is read as the 1027 page only if it says "error code: 1027", or "Error 1027" and "Cloudflare".

## Proving it's the app

### The starter build: install keys

App Attest needs the app's team ID and bundle ID, which come with the Developer Program. Until then, and in the Simulator and CI, the phone proves only that it holds a key.

1. On the first request after joining, the phone makes a P-256 signing key in the Secure Enclave (CryptoKit) and registers its public key:

   `POST /v1/install`
   ```json
   {"publicKey": "<65-byte X9.63 uncompressed key>"}
   ```
   `201 {"installId": "<base64url SHA-256 of the key>"}`. The same key again returns 200 with the same ID.
2. Token requests and leaving are signed with that key (below). CryptoKit's `rawRepresentation` of a signature is r‖s, which WebCrypto verifies as it is.

What this proves: that the caller holds the key, not that it's Binnacle on an iPhone. What keeps the damage small: the edge's rate limit per IP, 3 tokens a day per install, one live handle per install, buckets that top out at "several", and a needle that never reads counts.

### App Attest

When the app has its team ID and bundle ID, the server's `ATTEST` setting goes from `off` to `optional` (either proof) and then `required` (the default from the first public build).

1. `POST /v1/challenge` → `200 {"challenge": "<32 bytes>", "expiresAt": 1765484700}`. Stateless: the time (8 bytes), 8 random bytes and the first 16 bytes of their HMAC under `CHALLENGE_KEY`, good for 5 minutes, with no D1 row. Challenge and attest answer 404 while `ATTEST` is `off` or `APP_ID` is unset.
2. The phone calls `DCAppAttestService.generateKey`, then `attestKey(_:clientDataHash:)` with SHA-256 of the challenge's 32 bytes.
3. `POST /v1/attest`
   ```json
   {"keyId": "<Apple's key ID>", "attestation": "<CBOR>", "challenge": "<from step 1>"}
   ```
   `201 {"installId": "<the key ID, base64url>"}`. The server follows Apple's validation steps [App Attest]: the certificate chain to Apple's App Attestation root, the nonce, the key ID, the app ID hash (team ID and bundle ID), a zero counter and the production or development AAGUID. It stores the public key and counter. CBOR and ASN.1 are parsed by hand with WebCrypto. In Node one verification takes about 2.6 ms of CPU (an assertion 0.4 ms); on Workers it's still to be measured against the free plan's 10 ms. `ATTEST_ENV` is `production`, or `development` for keys from Xcode debug builds.
4. Token requests and leaving carry assertions instead of signatures.

If `isSupported` is false: under `optional`, the phone uses an install key; under `required`, the harbour says "The harbour needs a feature this iPhone doesn't have." The demo makes neither call. The charts take no install key by default, under any `ATTEST` (see "Charts").

## Tokens

`POST /v1/token`, with an install key:
```json
{"installId": "...", "time": 1765484400, "signature": "<P-256 over the message>"}
```
or with App Attest:
```json
{"installId": "...", "time": 1765484400, "assertion": "<CBOR>"}
```
The message is the bytes `binnacle token v1`, a zero byte, the install ID, a zero byte and the time in decimal. For an assertion, its SHA-256 is the client data hash.

The server checks that `time` is within 300 s of its clock and later than the last time it accepted from this install (for an assertion, that the counter went up), and that this install has had fewer than 3 tokens today. A time it refuses is 403 `proof_invalid` with `"serverTime"`, so a phone whose clock is off signs once more with the server's time (`HarbourAPI.signedTime(now:serverOffset:)`).

`200`:
```json
{"token": "v1.<payload>.<mac>", "expiresAt": 1765534800}
```

- The payload is base64url JSON: `h`, a random 16-byte handle; `d`, an HMAC of the install ID under the day's salt; `e`, the expiry. The mac is HMAC-SHA256 under the server's token key, so a token is checked without D1.
- Issuing a token also makes the handle's empty mooring row (state dark), which holds its write, slot and report counts.
- A token lasts 14 hours. The phone asks for one on first need each night (the night turns at noon local), and again when the one it holds has under an hour left. It keeps the token in the Keychain and never logs it.
- **One live handle per install.** A new token ends the install's previous handle: its mooring ends (leaving a wake if it was counted) and its notes are deleted. Writes from an older token then get 401 `token_replaced`. Device rows are found by their key (one or two HMACs, one per live salt), never by scanning the table.
- The salt is random, kept in D1, and replaced at 12:00 UTC. The one before is kept 14 hours more, until 02:00 UTC, because a token made before noon can still be live: a new token looks for device rows under both, so one live handle holds across noon. Then the sweep deletes it.
- **What the salt does and doesn't hide.** A device row (`d` to handle) lasts until its token expires. While it does, anyone who can read D1 (the owner, Cloudflare, or someone who breaks in) and holds an install ID can recompute `d` and find that install's handle, and so its state tonight. The salt doesn't prevent that; it limits it to the token's life. Once the device row and the salt are gone, nothing in D1 links a handle to an install.

## Looking

`POST /v1/look`: the one call the phone makes while the compass or the harbour sheet is on screen.

```json
{
  "squares": ["2025.1268", "2026.1268"],
  "tags": ["Q2xhc3NpZmllZC1ub3Rlcw", "..."],
  "slots": []
}
```

- `squares`: 0–4, only those for which the phone holds no answer from the current step.
- `tags`: 0–24, this night's tags for confirmed crew.
- `slots`: 0–2 bring-aboard slots this phone opened by link (or asked through one).
- Tags and slots are 16 bytes. A list with the same item twice is 400.
- No place, pub, position or callsign is ever in a look.

`200`:
```json
{
  "step": 1765484400,
  "nextStep": 1765485000,
  "squares": {
    "2025.1268": {
      "I63802885C8189B2B": {"anchored": "few", "heading": "some", "riding": true},
      "I5F1E0A7C2B9D4411": {"anchored": "nothing", "heading": "several", "riding": false}
    },
    "2026.1268": {}
  },
  "notes": {"Q2xhc3NpZmllZC1ub3Rlcw": "<box>"},
  "slots": {}
}
```

- A place is listed only if it has something to report. `anchored` is `nothing`, `few` or `several`; `heading` is `nothing`, `some` or `several`. A place that isn't listed reads "nothing to report". There are no integers about people anywhere.
- `riding` is true only where three or more anchored states are live there (not wakes, and not states that have lapsed but are still counted), and one of them has its light up. So one person's own comings and goings can't light an empty pub. This holds against honest phones: someone with several keys and faked anchors can still make three (see "Count manipulation" in `docs/social.md`).
- Answers are as of `step`, the start of the current 10-minute step (UTC-aligned), and don't change before `nextStep`.
- `notes` holds the box for each tag whose writer's state is live. A tag with none is crew who are dark, or whose state has lapsed.
- `slots` holds, for each slot asked about, what `GET /v1/hail/{slot}` would return. A slot that has lapsed, or that this phone has no part in, is left out.

## Showing yourself

`PUT /v1/mooring`

```json
{
  "state": "anchored",
  "harbour": true,
  "place": "I63802885C8189B2B",
  "square": "2025.1268",
  "ridingUntil": 1765495200,
  "expiresAt": 1765491600,
  "notes": [{"tag": "Q2xhc3NpZmllZC1ub3Rlcw", "box": "<sealed note>"}],
  "dropTags": []
}
```

- `state` is `underWay` or `anchored`. Dark is a `DELETE`.
- `harbour` is Seen by. `place` and `square` are sent only when it's true, and refused (400) when it's false, so with "crew only" the server never learns the pub.
- `ridingUntil`: only while the riding light is up, and only with `anchored` (422 otherwise). It's when the light lowers itself by the phone's clock: 3 hours from raising, never past the anchor or 06:00 local.
- `expiresAt` is the phone's, never past the next 06:00 local. The server caps it at now + 60 minutes under way, now + 3 hours anchored, and the token's end. One already past is 400.
- `notes`: up to 24, one per confirmed crew member, each box at most 400 bytes. Each replaces this handle's note under that tag. A note is served only while this handle's state is live, so none outlasts the state it describes. A tag whose live note another handle wrote is skipped and named in `taken`, and the rest of the write goes through, so a crew member can't stop you showing yourself by writing under your tag first. The server keeps the list of each handle's live tags, at most 24 (422 past that).
- Notes not sent again are kept through a renewal and deleted by any other write, because they describe the state before it. So a renewal can leave out notes that haven't changed, while the server still holds them (`MooringRequest.renews`).
- `dropTags`: up to 24 of this handle's tags to delete now: Remove from crew, or the previous night's.

`200`:
```json
{"expiresAt": 1765491600, "ridingUntil": 1765495200, "taken": ["..."]}
```

- `ridingUntil` is there only while the light is up; `taken` only when a tag was skipped.
- **The riding light.** The server takes the phone's `ridingUntil` and caps it at 3 hours from this write, so a write that arrives late (held offline, or by the limits) can't stretch the light. A time already past leaves it down. The answer's `ridingUntil` is the server's: the phone takes an earlier one, and with none in the answer it lowers its own (`HarbourSelf.apply`). It also ends with the anchor.
- **Counting.** A write that changes the pub, the state or Seen by, or that comes after the state lapsed, starts a new `counts_from`, a random 300–1200 s ahead. A state seen by the harbour stays counted until `counts_until`, a random 300–1200 s after it expires, so a lapse gives away no more than weighing anchor. If the row a write replaces is still counted, it leaves a wake: the old place and state, with no handle, counted until a random 300–1200 s later (or, for a state that had lapsed, until its own `counts_until`).
- **Renewals** (the same live state, pub and Seen by, with a later expiry) keep `counts_from`, leave no wake, keep the notes, and write only columns no index holds, so they cost one row. The phone renews an anchor near the pub when under an hour is left (`HarbourRules.renewWithin`), so about once an hour.
- **Limits:** 12 writes an hour and 40 per handle; 429 past them. The phone holds the latest state and sends it when allowed.

`DELETE /v1/mooring`

No body; anything sent is ignored, so going dark is never refused. `204`. Ends the state and deletes every note this handle wrote (from the server's list of its tags), leaving a wake if the state was counted. The row stays, empty, holding the write counts until the token expires. Deletes aren't held to the write limits, so going dark and weighing anchor always go through. The phone retries a failed one until it succeeds or the state would have lapsed anyway.

The phone keeps its own state until 06:00; there's no call to read it back.

## Bringing aboard

A slot is 16 random bytes made by A's phone, carried in A's code (or a link's fragment) with A's X25519 public key. The words and keys are in `docs/social.md`; the server sees only slots, public keys and sealed boxes.

| Call | Who | Body | Answer |
|---|---|---|---|
| `PUT /v1/hail/{slot}` | A, showing a code or making a link | `{"ttl": 300}`, or 900 for a link | `201 {"expiresAt": ...}`; 409 if it exists; 10 per handle |
| `POST /v1/hail/{slot}/ask` | B, after scanning | `{"pub": "<B's X25519 key, 32 bytes>", "box": "<B's offered name, sealed>"}` | `201 {"expiresAt": ...}`; 409 if already asked; 404 if lapsed; 403 `not_yours` for A's own code. Counts toward B's 10, landed or not |
| `POST /v1/hail/{slot}/reply` | A, after the words match and A taps Bring aboard | `{"box": "<A's offered name and ok, sealed>"}` | `201 {"expiresAt": ...}`; 403 `not_yours` for anyone but A; 409 before an ask or a second time |
| `POST /v1/hail/{slot}/confirm` | B, on Bring aboard or Not them | `{"box": "<ok or no, sealed>"}` | `201 {"expiresAt": ...}`; 403 `not_yours` for anyone but B; 409 before a reply or a second time |
| `GET /v1/hail/{slot}` | A or B | | `200 {"ask": {...}, "reply": "...", "confirm": "...", "expiresAt": ...}`, with only the parts that exist; 403 for anyone else |
| `DELETE /v1/hail/{slot}` | A or B | | 204, also for a slot already gone; 403 for anyone else |

- Each phone makes the other crew once it has seen the other's ok. No wait, at any hour. "Not them" on either side ends it on both.
- In person, each phone polls every 3 s for the first minute, then every 10 s, each ±0.5 s at random around its slot (3 s, 6 s … 60 s, 70 s … 300 s), so the jitter never adds up: at most 44 polls a side in 5 minutes. A link's slot rides on looks.
- The server deletes a slot once A has read the confirm, or at its ttl.
- `GET /aboard` is a static page: "Binnacle Compass · True bearing to the pub" and the App Store link. The payload after `#` never reaches the server.

## Reports

`POST /v1/report`
```json
{"category": "crew", "text": "…", "replyTo": "someone@example.com"}
```

- `category`: `crew` (someone in my crew), `under18` (someone I think is under 18), `safety`, `other`.
- `text`: up to 2,000 characters. `replyTo`: optional, up to 254. Both are counted in Unicode code points, as the server counts them, and the phone cuts at a whole character so a flag or accented letter isn't split. Longer is 413.
- `202 {"received": true}`. 5 per handle.
- Stored with its date (00:00 UTC that day, not the moment) and nothing that says who sent it; deleted after 90 days. A person reads them in the Cloudflare dashboard's D1 console, so there's no admin endpoint to attack. The published contact address is `harbour@<domain>`.

## Removal and blocking

- **Remove from crew is the block** (Guideline 1.2). The phone drops the friend's keys and label, puts their tag in `dropTags` on its next write (at once if you're showing), and stops asking for their notes. Nothing tells them; they see "Dark". Coming back takes a new bring-aboard with matching words.
- Strangers can't reach anyone, so there's no stranger block list. The server can't tell who anyone is, so there's no ban list either: one install's reach is bounded by its limits.

## Leaving

`POST /v1/leave`, with the same kind of proof as a token request (and the token, if the phone holds one), over the bytes `binnacle leave v1`, a zero byte, the install ID, a zero byte and the time in decimal (its own label, so a token request's proof can't be replayed to leave):
```json
{"installId": "...", "time": 1765484400, "signature": "..."}
```

`204`. Deletes the install (or attested key), its device row, the handle's mooring (leaving a wake if it was counted), its notes (from the server's list of its tags) and any slot it opened or asked. A `tags` field from an older build is accepted and ignored. The token is optional here: with the install's proof, the server finds the live handle through the device row, so a leave held while offline still goes through after its token has lapsed. Leaving is never refused for an old build or while the harbour is closed, and leaving twice is 204. The phone wipes its keys, crew, labels, callsign, state and token, and puts the harbour behind consent again. If the phone is offline it keeps this one request pending and sends it on a later launch; it's the only request allowed without consent.

## Charts

The compass's pubs and passage times from Google, through this Worker alone (`docs/google.md`, "Architecture"). The Worker holds the key as the secret `GOOGLE_PLACES_KEY`, builds every Google request itself from what the phone sends, and never relays a call. The phone never sees the key. Google sees Cloudflare's address, a chart square or an origin snapped to 0.001°, and a place ID; never the phone's own address or fix. Without the key, every charts call answers 500 `not_configured` and the harbour works as before.

### Their own identity

A phone uses the charts whether or not it has joined the harbour, and nothing ties its charts to a harbour handle.

- **A key of its own.** The app registers a second key for the charts, apart from its harbour key, with the calls it already has: `POST /v1/challenge` and `/v1/attest` with a second App Attest key. The server can't tell the two keys apart and doesn't try; with two keys, no row links them. `POST /v1/leave`, signed with the charts key, deletes it.
- **App Attest keys only, by default.** An install key costs nothing to make, so limits counted per key wouldn't hold back a script, and fresh keys could spend the soft cap for everyone. So a charts token goes only to an App Attest key, under any `ATTEST`, as `docs/google.md` has it ("serves only phones that pass App Attest"). That's Claude's default, the owner's to change: `CHARTS_INSTALL_KEYS` set to `true` lets install keys (`POST /v1/install`) take charts tokens too, for testing before App Attest is on, from the Simulator, or on staging. `ATTEST=required` still refuses them. While `ATTEST` is `off`, no App Attest key can register, so with `CHARTS_INSTALL_KEYS` unset the charts token answers 403 `attest_required` to every phone; a phone where App Attest isn't supported gets no charts either.
- **The token.** `POST /v1/charts/token` takes the body `POST /v1/token` takes, signed over the bytes `binnacle charts v1`, a zero byte, the install ID, a zero byte and the time: its own label, so neither kind of proof buys the other kind of token. The same checks apply: the signed time, App Attest's counter, and the key's 3 tokens a UTC day. An install key is refused with 403 `attest_required`, as above, before anything is claimed.

  `200`:
  ```json
  {"token": "c1.<payload>.<mac>", "expiresAt": 1797066000}
  ```
- The payload is base64url JSON: `p`, the night's charts ID, and `e`, the expiry. `p` is an HMAC of the install ID under the day's salt, behind the label `charts`, so it's never a device MAC and there's no handle. The mac is HMAC-SHA256 under the token key over `c1.` and the payload, so a charts token never passes for a harbour token, nor the other way round (401 `token_invalid`).
- A charts token lasts 14 hours, never past 12:00 UTC, when the salt turns. Every token one key takes in a night carries the same `p`, so a new token never resets the night's counts. After noon the phone takes a new one, with a new `p`.
- Taking one writes no device row or mooring, and leaves the harbour's handle as it was.

### Sounding a chart square

`POST /v1/charts/sound`
```json
{"square": "15/16095/10207", "openNow": true}
```

- `square` is a Web Mercator tile, `"z/x/y"`, zoom 10 to 17 (about 22 km to 170 m a side at Edinburgh's latitude), with no leading zeros. Every phone uses the same fixed grid, so a square says which tile and nothing finer. A zoom outside 10–17 is 422 `rule`; anything else malformed is 400. The survey's own tiles (`Chart.swift`) are squares from 20 km down to 156 m laid out around the chart's origin, which would give the origin away, so for the charts the survey would sound Web Mercator tiles instead: an app change, not made yet.
- `openNow`: true for open places only, false for all.
- Any other field is 400 `field_not_allowed`: the phone can't change the query, the fields, the page or the types.

The Worker sends one Text Search (New), `POST https://places.googleapis.com/v1/places:searchText`, with `X-Goog-Api-Key` and `X-Goog-FieldMask` set to exactly `docs/google.md`'s Enterprise fields:

```
places.id,places.displayName,places.location,places.rating,places.userRatingCount,places.currentOpeningHours.openNow,places.currentOpeningHours.nextCloseTime,places.currentOpeningHours.nextOpenTime,places.businessStatus,places.primaryType,places.types,places.shortFormattedAddress,places.googleMapsUri,places.attributions,nextPageToken
```

and the body

```json
{
  "textQuery": "pub",
  "includedType": "pub",
  "strictTypeFiltering": false,
  "openNow": true,
  "rankPreference": "DISTANCE",
  "pageSize": 20,
  "locationRestriction": {"rectangle": {
    "low": {"latitude": 55.97379820507658, "longitude": -3.175048828125},
    "high": {"latitude": 55.979945357882315, "longitude": -3.1640625}}}
}
```

- The rectangle is the tile's south-west and north-east corners, worked out by the Worker. It's always sent, so Google never biases by the caller's address, which would be Cloudflare's.
- The query is one constant, `CHARTS.search` in `server/src/rules.js`. `textQuery` "pub", `includedType` "pub" and no strict type filtering is Claude's default until a live test settles which finds pubs best (`docs/google.md`, section 6); changing it needs no app update.
- Never `reviews` or any Atmosphere field.

`200`, trimmed to what the app reads:
```json
{
  "places": [
    {
      "id": "ChIJ_test_anchor_and_lantern",
      "name": "The Anchor and Lantern",
      "latitude": 55.9761,
      "longitude": -3.1702,
      "address": "1 Lantern Wynd, Leith",
      "rating": 4.5,
      "ratingCount": 812,
      "isOpen": true,
      "closesAt": 1797030000,
      "type": "pub",
      "types": ["pub", "bar", "point_of_interest", "establishment"],
      "googleMapsUri": "https://maps.google.com/?cid=1000000000000000001",
      "attributions": [{"provider": "Example Data Co", "providerUri": "https://example.com/data"}]
    }
  ],
  "returned": 4,
  "more": true
}
```

- A place is left out with no name or location, or when Google marks it closed for now or for good, as the app's `GooglePlaces.decodeAnswer` does today. `returned` is how many Google sent before that, which is how the survey judges a full answer. `more` says Google had another page; the Worker doesn't fetch it (the survey splits a full square instead) and never passes the page token on.
- A field Google didn't send is left out. `closesAt` and `opensAt` are seconds since 1970. `id` is Google's place ID, without the app's `google:` prefix.

### Times to a place

`POST /v1/charts/times`
```json
{"origin": {"latitude": 55.975, "longitude": -3.172}, "place": "ChIJ_test_anchor_and_lantern", "modes": ["walk", "drive"]}
```

- `origin` is in whole thousandths of a degree (about 60–110 m), snapped on the phone: `(degrees × 1000).rounded() / 1000`. A finer one is refused with 400, never snapped on the server, so a build that forgot to snap is caught in testing rather than sending its fix. Any other field in it is 400 `field_not_allowed`.
- `place` is a Google place ID: 1–512 characters of `A–Z a–z 0–9 _ -` (Google sets no maximum length).
- `modes` is `walk`, `drive` or both.

For each mode the Worker sends one `computeRoutes`, `POST https://routes.googleapis.com/directions/v2:computeRoutes`, with the field mask `routes.duration,routes.distanceMeters` and the body
```json
{"origin": {"location": {"latLng": {"latitude": 55.975, "longitude": -3.172}}}, "destination": {"placeId": "ChIJ_test_anchor_and_lantern"}, "travelMode": "DRIVE", "routingPreference": "TRAFFIC_UNAWARE"}
```
Walking takes no routing preference. Traffic-unaware keeps driving on the Essentials tier.

`200`, with only the modes asked:
```json
{"walk": {"seconds": 164, "metres": 212}, "drive": {"seconds": 119, "metres": 640}}
```
A mode Google found no route for is `null`.

### Limits

- **Per phone**, by the night's charts ID, counted strictly in D1: 10 calls a minute (UTC minutes) and 120 a night (until 12:00 UTC), sounds and times together. Past either, 429 `rate_limited` with `retryAfter` to the next minute or to noon. A call is counted before the soft cap below is checked and before Google is asked, so one that Google fails, or that the soft cap refuses with `charts_spent`, still counts; one refused for its body or by these limits doesn't, and doesn't touch the soft cap. A phone that keeps calling past `charts_spent` therefore meets 429 `rate_limited` once its 10 a minute are used (and, if it keeps on, its 120 a night). The 120 is `docs/google.md`'s ceiling of $4.20 a phone a night.
- **For everyone**, a soft cap per Google day (from midnight Pacific, when Google's daily quotas reset): `CHARTS_SEARCHES_A_DAY` Text Searches (unset: 250) and `CHARTS_ROUTES_A_DAY` Routes requests (unset: 300; one per mode). Past it, 503 `charts_spent` with `retryAfter` to midnight Pacific, and Google isn't asked. Set them under the project's hard quotas in Google Cloud (`docs/google.md`, section 5).
- The numbers are `CHARTS` in `server/src/rules.js`, Claude's defaults from `docs/google.md`'s leans, the owner's to change. Widgets' own, tighter limit (`docs/google.md`, "Tokens") isn't built.

### When Google fails

Google's own error never reaches the phone, and the key goes only in the request header to Google: never into an answer or a log.

| Google | The phone gets |
|---|---|
| 429, or `RESOURCE_EXHAUSTED` (a quota) | 503 `charts_spent`; `retryAfter` to midnight Pacific when Google's error speaks of a daily quota, else 60 s |
| 401 or 403 (the key refused: restricted to other APIs, the API not enabled, or billing off), or a 400 that names the key (a wrong or deleted key: an `ErrorInfo` reason starting `API_KEY_`, such as `API_KEY_INVALID`, or `INVALID_ARGUMENT` with "API key" in its message) | 500 `not_configured` |
| 5xx, no answer within 8 s, or an answer that isn't JSON | 502 `charts_unavailable`, `retryAfter` 30 |
| Any other 4xx (an unknown place, a request Google no longer takes) | 502 `charts_unavailable`, no `retryAfter`: waiting won't help |

### Kept and logged

Nothing. No square, origin, place ID or answer is written to D1, cached or logged, and Workers logs are off. D1 holds only the two counters in "Storage". Each response is `no-store`.

`server/tests/fixtures/charts.json` holds these bodies, stand-in Google answers, the answers the Worker gives to them, and every error code a charts call can answer. The app's charts client should check its types against it, as `HarbourWireTests` does against `wire.json`.

## Expiry

| What | On the phone | On the server |
|---|---|---|
| Under way | 45 minutes, never past 06:00 local | capped at 60 minutes a write |
| At anchor | 2 hours, renewed near the pub once under an hour is left, never past 06:00 | capped at 3 hours a write |
| Riding light | 3 hours from raising, never past the anchor or 06:00 | the phone's time, capped at 3 hours from each write |
| Moving on | 30 minutes | inside sealed notes; never seen |
| Crew notes | the state's expiry | served while the writer's state is live; deleted by the next sweep after it lapses, by a write that isn't a renewal and doesn't send it again, or at the token's end |
| A lapsed state | | counted a random 5–20 minutes more, then cleared by the sweep |
| Wake | | a random 5–20 minutes |
| An empty mooring row (write counts) | | until its token expires |
| Code; link slot | 5 minutes; 15 minutes | its ttl |
| Token | renewed with under an hour left | 14 hours |
| Device row | | until its token expires |
| Salt | | replaced at 12:00 UTC; deleted at 02:00 UTC, when no token made with it can be live |
| Install | until Leave | until Leave, or 180 days unused |
| Report | | 90 days |
| A square's answer | until `nextStep` | cached until `nextStep` + 60 s |
| Charts token | | 14 hours, never past 12:00 UTC |
| A phone's charts counts (`charts_phone`) | | until the first sweep after 12:00 UTC |
| The day's charts counts (`charts_day`) | | until the first sweep after midnight Pacific |
| A chart square's answer, a route | the app's to keep (`docs/google.md` leans to 30 minutes for names, ratings and hours) | never kept |

## Rate limits

| Where | What | Limit |
|---|---|---|
| Cloudflare's edge | All of `/v1/` | One WAF rate limiting rule (the free plan's one, by IP over 10 s): 100 requests per 10 s, then blocked for 10 s. High because a pub's Wi-Fi or a mobile network can put many phones behind one address |
| Install | Tokens | 3 a day (UTC), harbour and charts tokens together for a key used for both |
| Handle | Mooring writes | 12 an hour, 40 per handle; deletes exempt |
| Handle | Bring-aboard slots | 10 per handle |
| Handle | Reports | 5 per handle |
| Look | Size | 4 squares, 24 tags, 2 slots |
| Look | Frequency | not counted in D1. The phone's schedule, the edge rule, and a best-effort check in the isolate's memory (6 a minute per handle) |
| Handle | Polling a slot (`GET /v1/hail/{slot}`) | 30 a minute, in the isolate's memory |
| IP address | Install, challenge, attest | 20 a minute, in the isolate's memory only; the address is never written anywhere |
| Charts ID | Charts calls, sounds and times together | 10 a minute and 120 a night (to 12:00 UTC), strict, in D1 |
| Everyone | Google requests | `CHARTS_SEARCHES_A_DAY` Text Searches (250) and `CHARTS_ROUTES_A_DAY` routes (300) per Google day, then 503 `charts_spent` until midnight Pacific |

## Caching and jitter

**On the server.**

- A square's answer is computed as of the step's start and kept with the Cache API under a made-up GET key, `https://harbour.<domain>/_cache/v1/{x}.{y}/{step}`, with `Cache-Control: public, max-age` set to the time to `nextStep` plus 60 s. The cache is per Cloudflare location [Cache API], so D1 runs a square's query about once per square, per step, per location.
- In front of the Cache API, each isolate keeps the current step's answers in memory, and concurrent misses for a square share one query.
- Misses for up to 4 squares go to D1 as one query.
- Notes and slots are never cached.

**On the phone** (`HarbourSchedule` in BinnacleCore):

- Looks only while the scene is active and the compass or the sheet is on screen. None from the stand view (it shows only your own light), none in the background, and none before consent.
- With crew: the next look 90–150 s after the last, uniformly at random (210–270 s in Low Power Mode). After 3 looks in a row with no crew showing, one look per step, until one shows again (a default). Without crew: one look per step, at a random 0–120 s into it, and one on opening if the answer it holds is from an earlier step. Phones that refresh in step make bursts [TN3162], and the spread also spreads the cache misses.
- A look asks only for squares whose answer is from an earlier step, so most looks with crew carry tags alone. With nothing to ask, there's no look.
- Retries wait 30 s, doubling to 5 minutes, each ±20% at random. `Retry-After` is honoured, plus 0–30 s at random. After `harbour_closed` or Cloudflare's 1027 page, nothing until the time given, plus 0–300 s at random so the phones don't all return in the same second. The 1027 page holds the phone off for an hour at most.
- A tally is shown for at most 5 minutes after a failed look, then "No word from the harbour".

## Storage

D1, created with the location hint `weur`. The tables are in `server/schema.sql`, which is the reference; in short:

| Table | One row per | Holds | Gone |
|---|---|---|---|
| `install` | install key or App Attest key | its public key, the last signed time, App Attest's counter, the day's token count | on Leave, or after 180 days unused |
| `salt` | day | the random key that hides installs in device rows | 02:00 UTC, 14 hours after the next one |
| `device` | live handle | HMAC(salt, install ID) → handle | when its token expires |
| `mooring` | live handle | state, riding light, `counts_from`, `counts_until`, expiry, the handle's live note tags, write, slot and report counts; the place and square only when seen by the harbour | its state clears once it has lapsed and is no longer counted; the row goes when its token expires |
| `wake` | counted departure | place, square, state, `counts_from` and `counts_until`; no handle | at `counts_until` |
| `note` | crew note | tag, writer's handle, sealed box, the token's end | at the sweep after its writer's state lapses, or at the token's end |
| `hail` | bring-aboard slot | opener and asker handles, the asker's public key, sealed boxes | at its ttl, or once A has read the confirm |
| `report` | report | the date, category, text and an optional reply address | after 90 days |
| `charts_phone` | phone's charts ID tonight | its charts calls this minute and tonight; no square, origin, place, handle or key | at the first sweep after 12:00 UTC |
| `charts_day` | kind of Google request (`search` or `route`) and Google day | how many were made, for the soft cap | at the first sweep after midnight Pacific |

- Tables are `WITHOUT ROWID` where they have a natural key, and the only secondary indexes are on map squares (`mooring` partially, `WHERE harbour = 1`), because D1 counts each index entry written as a row written [D1 pricing].
- Binary values are stored as their base64url text, which the API already uses; with one spelling per value, a tag or slot can't be two keys.
- A wake keeps the `counts_from` of the row it replaces, so an answer as of a step's start is the same however late in the step it's computed.

A square's query, for up to 4 squares at once, as of the step's start `?1`, dropping places under three (`?3`); the Worker turns the rest into words, and lights the riding light only where `moored` (live anchored states) is three or more and `riding` is 1:

```sql
SELECT square, place,
       SUM(state = 2) AS anchored, SUM(state = 1) AS heading, SUM(moored) AS moored, MAX(riding) AS riding
  FROM (SELECT square, place, state, (state = 2 AND expires_at > ?1) AS moored,
               (state = 2 AND expires_at > ?1 AND riding_until > ?1) AS riding
          FROM mooring
         WHERE square IN (SELECT value FROM json_each(?2)) AND harbour = 1
           AND state > 0 AND counts_from <= ?1 AND counts_until > ?1
        UNION ALL
        SELECT square, place, state, 0, 0 FROM wake
         WHERE square IN (SELECT value FROM json_each(?2)) AND counts_from <= ?1 AND counts_until > ?1)
 GROUP BY square, place
HAVING SUM(state = 2) >= ?3 OR SUM(state = 1) >= ?3;
```

- Renewals update only `riding_until`, `counts_until`, `expires_at`, `tags` and the write counts, which no index holds, and don't rewrite notes, so they cost one row.
- A look's notes come from `note` joined to the writer's `mooring` row by primary key, so a note whose writer has lapsed or gone dark isn't served even before the sweep deletes it.
- No table holds an IP address, user agent or key ID beside a mooring, note, slot or report. Workers logs are off, and no request body is logged.

**Crons** (UTC [Cron Triggers]; two of the free plan's five):

- Every 10 minutes: delete the notes of states that have lapsed; clear lapsed states once they're no longer counted (with their place and square); and delete lapsed wakes, slots and device rows, moorings whose token has ended, the previous salt once 14 hours have passed since noon, and charts counts whose night or Google day is over. States and wakes go at the current step's start, so the step's answer doesn't change. The tables are small, so the sweeps scan them; expiry indexes would cost a row written for every row written, and come only if the reads ever run out first. The scans are most of the harbour's reads (below).
- Sweeping every 30 minutes instead would cut those reads by two thirds. Answers already filter by time, so only how long lapsed rows sit in D1 would change: up to 30 minutes past their end instead of 10. Every 10 minutes is the default, the owner's to change.
- 12:00 UTC: a new salt; reports over 90 days and installs unused for 180 days deleted. Token counts start again by themselves on a new day, so the cron writes nothing for them. A token request after noon makes the salt itself if the cron hasn't run.

## What each call costs

Rows are D1 rows; every call is one Worker request.

| Call | Rows read | Rows written |
|---|---|---|
| Token | 2–3 | 3 (install, device, empty mooring), more when it ends an old handle |
| Look | 2 per tag (the note and its writer's mooring row), plus a cache miss's share of its square | 0 |
| `PUT /v1/mooring`, renewal | 2, +1 per held note | 1, +1 per note sent |
| `PUT /v1/mooring`, any other write | 2, +1 per held note | 2 for the row and its square index, +1 per note sent or deleted, +2 per wake |
| `DELETE /v1/mooring` | 3, +1 per note | 2, +1 per note, +2 per wake |
| A whole bring-aboard | about 45 a side (polls) | 5 |
| Report | 1 | 2 |
| Charts token | 2–3 | 1 (the key's install row) |
| `POST /v1/charts/sound` or `/times` | about 2 | 2 (the phone's count and the day's) |
| Sweeps, every 10 minutes | every row of `mooring` (twice), `device`, `note` (and each note's writer, by key), `wake`, `hail` and `salt` | 1 per row deleted or cleared, +1 per index entry |

An active user's night (assumed in `docs/social.md`: 6 openings, 20 minutes on screen, a crew of 4, 6 state changes and 2 renewals, then going dark): about 25 requests; about 75 rows written; and roughly 650 rows read, of which the sweeps are about 450 (the mooring row twice and the device row once for the token's 14 hours, and each of 4 notes twice for the hours it's live). The writes were counted in a simulated night of five such users against the tests' SQLite, adding an index entry for each wake and each write that names the square, and counting deletes, as D1's pricing page describes. The reads are worked out, not measured. On the free plan, the writes run out first, at about 1,300 user-nights a day; the requests would carry about 4,000 and the reads about 7,500.

## Configuration

- Bindings: `DB` (D1). Secrets, set with `wrangler secret put` and never committed: `TOKEN_KEY`, `CHALLENGE_KEY` and, for the charts, `GOOGLE_PLACES_KEY`. Variables: `ATTEST` (`off`, `optional`, `required`), `APP_ID` (team ID and bundle ID, once they exist), `ATTEST_ENV` (`production` or `development`), `MIN_CLIENT`, `CLOSED` (`true` closes the harbour's calls with 503; Leave, key registration and the charts go on), and, optional, `CHARTS_SEARCHES_A_DAY` and `CHARTS_ROUTES_A_DAY` (the soft caps, 250 and 300 unset) and `CHARTS_INSTALL_KEYS` (`true` lets install keys take charts tokens, for testing; unset, only App Attest keys do).
- The committed `wrangler.toml` holds no account ID or database ID; the owner fills them in when he deploys (`server/README.md`). It has a `staging` environment for the staging subdomain.
- The route is a custom domain, `harbour.<domain>`, set to fail closed, with `workers_dev` off. `/aboard` is a static asset (`server/public/`); the universal-link file is made by the Worker from `APP_ID`, so one setting serves App Attest and links.
- Observability and logs off. The Worker logs only the one-line message of an unexpected error; Google's failures are answered, never logged.

## Shared with the app

The phone's side of this contract is in `BinnacleCore/Sources/BinnacleCore/`, platform-free, with tests (`Harbour*Tests.swift`). Change both together.

- `HarbourAPI.swift`: every body above as a Codable struct, the error codes, the signed token and leave messages and the signed time, base64url, the Place ID, tag and slot formats, how the phone reads each status (`HarbourReply`), the riding light's answer (`HarbourSelf.apply`) and when a renewal can leave notes out (`MooringRequest.renews`). A test encodes every body and fails on any coordinate, distance, bearing, route or arrival field, and on any number that isn't a time.
- `server/tests/fixtures/wire.json`: the bodies the phone sends and the answers it reads, byte for byte, and every error code. `HarbourWireTests.swift` encodes the core's own types and must produce it; the server's `tests/wire.test.js` sends it to the Worker and must get those answers. Change it with both sides.
- `HarbourCounts.swift`: the buckets (nothing below 3, 3–5, 6 and up) and the tally's decoding, which rejects integers and drops a riding light where nothing is anchored.
- `Harbour.swift`: the map square (Web Mercator zoom 12, `"x.y"`), the state and its timers, the server caps mirrored, 06:00 and noon local, the 10-minute step and 00:00 UTC.
- `HarbourSchedule.swift`: when the phone looks, retries and polls, when it asks for a token, and the write limits mirrored (`WriteBudget`).
- `server/tests/fixtures/charts.json`: the charts calls' bodies, answers and error codes. The app's charts client isn't written yet; when it is, it should check its types against this file.
- `HarbourCrew.swift` and `HarbourCallsign.swift`: what only the two phones share (the HKDF and tag labels, the three words, the invite's `v1.<key>.<slot>` form, the sealed notes' plaintexts and padding, the callsign lists). The server never reads them.

## Server rules (the tests)

`node --test` in `server/`, with no npm packages. Node's built-in `node:sqlite` (Node 22) stands in for D1 behind a small adapter (`prepare`, `bind`, `first`, `all`, `run`, `batch`), with a fake cache, clock and random source. Each rule below has tests in `server/tests/` (counts, expiry, tokens, limits, privacy, notes, hail, leave, attest, wire, charts, charts-limits); Google is a stand-in that records each request as the Worker built it, so no test reaches the network; App Attest is tested against a test certificate authority built to Apple's format, and Apple's own root certificate is checked to be intact.

1. A square's answer lists only places with something to report, in words, never integers, and nothing below three.
2. Only rows seen by the harbour count, from `counts_from` until `counts_until`, a random 300–1200 s after they expire; wakes count until their `counts_until`; every delay is random within 300–1200 s.
3. `riding` is true only where three or more live anchored rows are counted and one of them has `riding_until` after the step's start. Wakes and lapsed rows never light it.
4. Answers are as of the step's start, and cached per square and step.
5. One live handle per install: a new token ends the old handle's mooring and notes. Device rows are found by key, never by a scan.
6. Bodies are strict: unknown fields are 400; a crew-only write with a place or square is 400. Going dark takes no body.
7. Caps: under way 60 minutes and anchored 3 hours a write; the riding light at most 3 hours from each write, and down once its time has passed; tokens 14 hours.
8. Limits as in "Rate limits", each with its 429 and `retryAfter`.
9. A note is served only for its exact tag and only while its writer's state is live; it's replaced or deleted only by the handle that wrote it, and a tag someone else holds is skipped and named, never a reason to refuse the write.
10. A renewal writes one row: no notes, and no indexed column.
11. A slot is single-use: one ask; only its opener replies and only its asker confirms; ttl 300 or 900 s.
12. No IP address, user agent or key ID is written beside a mooring, wake, note, slot or report.
13. Leaving deletes the install, its device row, mooring, notes and slots.
14. Sweeps delete what has lapsed, and the noon cron what it lists.
15. Every response is `no-store`; every error is JSON with a code from the shared list; 429 and 503 carry `Retry-After`; a refused signed time carries `serverTime`.
16. The phone's bodies in `tests/fixtures/wire.json` are accepted as they are.
17. Charts: each Google request is exactly as "Charts" shows it: the URL, the key in `X-Goog-Api-Key`, the field mask (no review or Atmosphere field), the body and the tile's rectangle; walking with no routing preference, driving traffic-unaware.
18. Charts answers are trimmed to the server's own shape and `no-store`; no square, origin, place or answer is stored or logged; each call writes two rows.
19. A charts token carries no handle or device MAC; harbour and charts tokens and proofs never pass for each other; taking one leaves the harbour's handle as it was; one key's night has one charts ID however many tokens it takes. By default only App Attest keys take one: an install key gets `attest_required` under any `ATTEST`, before anything is claimed, unless `CHARTS_INSTALL_KEYS` is `true` (and `ATTEST` isn't `required`).
20. Charts limits: 10 a minute and 120 a night per charts ID, each with its 429 and `retryAfter`, reset at the next minute and at 12:00 UTC; the soft caps per Google day, then `charts_spent` until midnight Pacific without asking Google. A call the soft cap refuses still counts against the phone.
21. Google's quota errors become `charts_spent`; a refused key (401, 403, or a 400 that names the key) `not_configured`; its other failures `charts_unavailable`; neither the key nor Google's body is ever in an answer. Without `GOOGLE_PLACES_KEY` every charts call is `not_configured`. Bad bodies and unsnapped origins are refused before anything is counted.

## Not verified

- How D1 counts writes to a `WITHOUT ROWID` primary key and a partial index, and rows read by a scan and by a primary-key lookup. The cost figures above assume one row per row touched and per index entry, which wants checking against the dashboard's metrics in the first week.
- Whether the Cache API works on the free plan: its page mentions custom domains and names no plan limit. Whether Cache API calls count toward a request's 50 subrequests (a look makes at most a handful).
- Whether cron runs count toward the 100,000 requests a day. If they do, the sweeps use 144 and the noon cron 1.
- The status Cloudflare returns when the WAF rule blocks (the phone treats any non-harbour answer as "no word").
- The format of Apple Place IDs, and App Attest's validation details as they stand today; Apple's validation page wasn't readable when this was written.
- CPU per call on Workers, and whether App Attest verification fits in 10 ms there (about 2.6 ms in Node).
- That Workers static assets apply `server/public/_headers`.
- Charts, against the real Google: everything `docs/google.md` (section 6) lists as unknown, which a stand-in can't settle. How Text Search ranks by distance inside a rectangle, and whether `textQuery` "pub" with `includedType` "pub" and no strict filtering finds pubs best. Google's wording when a quota is spent (the Worker reads "per day" or "daily" in its error to wait until midnight Pacific, otherwise 60 s). What `computeRoutes` answers for an unknown place ID. What Places and Routes answer for a wrong or deleted key: the Worker expects 400 `INVALID_ARGUMENT` with the `ErrorInfo` reason `API_KEY_INVALID` and "API key not valid", as googleapis.com answers for other APIs, and reads it as `not_configured`; if they answer some other way, it would read as `charts_unavailable`. The length and characters of Google place IDs (the server takes 1–512 of `A–Z a–z 0–9 _ -`).
- That App Attest gives one app install a second key for the charts (Apple's docs describe generating keys per user account, so more than one; not tried on a device). By default the charts take only App Attest keys, so they depend on it. And that Workers' `Intl` knows `America/Los_Angeles` (Node's does).
- The Worker's added latency on a charts call, and whether 8 s is the right wait for Google.

## Sources

- [App Attest] https://developer.apple.com/documentation/devicecheck/validating-apps-that-connect-to-your-server ; https://developer.apple.com/documentation/devicecheck/establishing-your-app-s-integrity
- [TN3162] https://developer.apple.com/documentation/technotes/tn3162-understanding-cloudkit-throttles
- [D1 pricing] https://developers.cloudflare.com/d1/platform/pricing/
- [Cache API] https://developers.cloudflare.com/workers/runtime-apis/cache/
- [Cron Triggers] https://developers.cloudflare.com/workers/configuration/cron-triggers/
- The free plan's other limits are cited in `docs/social.md`, "The server".
