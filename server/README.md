# The harbour's server

The server behind the harbour, Binnacle's opt-in social layer (`docs/social.md`): a Cloudflare Worker with a D1 database, written for Cloudflare's free plan. It holds the night's states and answers counts: rounded into words, delayed, and cached per map square for 10 minutes. It also carries crew notes and bring-aboard slots that are sealed on the phones, which it can't read. It never takes or stores a position. `docs/harbour-api.md` is the contract with the app.

Status: written and tested, **not deployed**. Nothing goes live until the owner has bought the domain and says so.

## What's here

| Path | What |
|---|---|
| `src/index.js` | The Worker's entry point |
| `src/worker.js` | Routing, errors, the per-request context |
| `src/keys.js` | Install keys, App Attest, tokens, leaving |
| `src/harbour.js` | Looking, showing yourself, going dark, reports |
| `src/hail.js` | Bringing aboard |
| `src/counts.js` | Counts per map square: the query, the words, the caching |
| `src/sweep.js` | The two crons |
| `src/rules.js` | Every number in one place: the owner's 3-hour riding light, and the defaults |
| `src/attest.js`, `asn1.js`, `cbor.js`, `apple-root.js` | App Attest verification with WebCrypto, and Apple's root certificate |
| `schema.sql` | The D1 tables |
| `wrangler.toml` | The deploy settings, as a template with placeholders |
| `public/` | The bring-aboard landing page (`/aboard`), served as a static asset |
| `tests/` | `node --test` tests, with stand-ins for D1 (Node's built-in SQLite) and the Cache API |

Plain JavaScript modules, WebCrypto, no build step and no packages. Wrangler is only the deploy tool.

## Tests

```sh
cd server
npm test        # or: node --test
```

Node 22.13 or later, nothing to install. They cover the rules in `docs/harbour-api.md` ("Server rules"): counts in words with nothing below three, the random delays, the riding light's 3 hours, every expiry and cap, caching per square and step, each rate limit's 429, strict bodies that turn away any position field, what's stored after a night's traffic (no addresses, user agents or install IDs beside anything), one live handle per install, bringing aboard, leaving, the sweeps, and App Attest against a test certificate authority. A test also checks that Apple's root certificate in `src/apple-root.js` is intact.

`tests/fixtures/wire.json` is the wire both sides build to: the bodies the phone sends, the answers it reads and every error code. `tests/wire.test.js` sends those bodies to the Worker, and BinnacleCore's `HarbourWireTests` checks that the app's own types encode them exactly. Change it with both sides.

## Deploying, once the domain is bought

Wrangler runs on Node, and the MacBook keeps only the Command Line Tools, so run these from a Claude cloud session or any machine with Node 22. `npx wrangler@4` fetches Wrangler for the session; nothing is added to the repo.

1. **The domain on Cloudflare.** Buy it through Cloudflare Registrar, or point its nameservers at Cloudflare. The free plan is enough.
2. **Sign in.** On your own machine, `npx wrangler@4 login` opens a browser. In a cloud session, make an API token instead (dashboard → My Profile → API Tokens → "Edit Cloudflare Workers" template, plus D1 Edit) and give it to the session as a secret, never in chat or the repo. Wrangler reads `CLOUDFLARE_API_TOKEN` and, if you have more than one account, `CLOUDFLARE_ACCOUNT_ID`.
3. **The database**, in Western Europe, near UK users:
   ```sh
   npx wrangler@4 d1 create binnacle-harbour --location weur
   ```
   Put the `database_id` it prints into `wrangler.toml`, and your domain into the route (`harbour.<your domain>`). Neither is a secret (the domain is public, and a database ID is no use without your login), so committing them is your call. If you'd rather not, keep the filled-in copy as `wrangler.deploy.toml`, which `server/.gitignore` keeps out of git, and add `--config wrangler.deploy.toml` to each command below.
4. **The tables:**
   ```sh
   npx wrangler@4 d1 execute binnacle-harbour --remote --file schema.sql
   ```
5. **Two secrets**, each 32 random bytes, typed into Wrangler and never written down:
   ```sh
   openssl rand -base64 32 | npx wrangler@4 secret put TOKEN_KEY
   openssl rand -base64 32 | npx wrangler@4 secret put CHALLENGE_KEY
   ```
   `TOKEN_KEY` signs the night's tokens; changing it makes every phone ask for a new one, which is harmless. `CHALLENGE_KEY` signs App Attest challenges.
6. **Deploy:** `npx wrangler@4 deploy`. The custom domain, its certificate and the two crons come with it.
7. **The edge's rate limit**, in the dashboard: your domain → Security → WAF → Rate limiting rules → one rule (the free plan's one): URI path starts with `/v1/`, 100 requests per 10 seconds per IP, block for 10 seconds. It's high because a pub's Wi-Fi can put many phones behind one address.
8. **Check it:** `curl -i https://harbour.<your domain>/v1/look -X POST` answers 401 `{"error":"token_missing"}` with `Cache-Control: no-store`, and `https://harbour.<your domain>/aboard` shows the landing page.

The spec's build order puts a staging subdomain first: `wrangler.toml` has an `[env.staging]` section. Create `binnacle-harbour-staging` the same way, fill in its two lines, and add `--env staging` to steps 4 to 6. Staging's two crons make four of the account's five.

Logs are off (`[observability] enabled = false`), and the Worker never logs a request body. `npx wrangler@4 tail` shows only the one-line message of an unexpected error.

## Settings

| Name | Kind | What |
|---|---|---|
| `DB` | D1 binding | The database |
| `TOKEN_KEY`, `CHALLENGE_KEY` | Secrets | Above. Required; without `TOKEN_KEY` the API answers 500 `not_configured` |
| `ATTEST` | Variable | `off` (the starter build's install keys only), `optional` (either), `required` (App Attest only) |
| `APP_ID` | Variable | `<team ID>.<bundle ID>`, once both exist. App Attest checks it, and it makes `/.well-known/apple-app-site-association` for the bring-aboard links |
| `ATTEST_ENV` | Variable | `production`, or `development` for keys from Xcode debug builds |
| `MIN_CLIENT` | Variable | The lowest app build allowed; older builds get 426 "Update Binnacle" on everything but going dark (`DELETE /v1/mooring`) and leaving. `0` allows any |
| `CLOSED` | Variable | `true` closes the harbour: every call but Leave answers 503, and the app reads "No word from the harbour" |

Variables can be changed in the dashboard (Workers → binnacle-harbour → Settings → Variables) or in `wrangler.toml` and deployed again.

**App Attest**, once the Developer Program team ID and the real bundle ID exist: set `APP_ID`, then `ATTEST = "optional"` for TestFlight, and `required` from the first public build (a default, yours to change). Under `required`, install keys can't register or take tokens. The phone falls back to an install key where App Attest isn't supported only under `optional`.

**Reports** are read in the dashboard: Storage & Databases → D1 → binnacle-harbour → Console:
```sql
SELECT date(created_at, 'unixepoch') AS day, category, body, reply_to FROM report ORDER BY created_at DESC;
```
Each has its date, category, text and an optional reply address, and nothing that says who sent it. They're deleted after 90 days. The published contact address is `harbour@<domain>`.

## What the free plan allows

Cloudflare's numbers, read 11 December 2026 (sources in `docs/social.md`, "The server"):

| | Free plan, per day (resets 00:00 UTC) | The harbour's use |
|---|---|---|
| Worker requests | 100,000 | About 25 per active user a night: about 4,000 users |
| CPU | 10 ms per request | In Node: a token check 0.06 ms, an assertion 0.4 ms, an attestation 2.6 ms. Not yet measured on Workers |
| D1 rows read | 5 million | Roughly 650 per user, about 450 of them the sweeps' scans: about 7,500 users |
| D1 rows written | 100,000 | About 75 per user, deletes and index entries included: **about 1,300 users a night**, the first limit reached |
| D1 storage | 500 MB a database | Rows live hours; a few MB |
| Cron Triggers | 5 per account | 2 (4 with staging) |
| WAF rate limiting | 1 rule | 1 |
| Static assets | free and unlimited | `/aboard` |

The per-user figures rest on the spec's assumptions (6 openings, 20 minutes on screen, a crew of 4, 6 state changes, 2 renewals). The writes were counted in a simulated night against the tests' SQLite, adding the index entries and deletes D1 bills; the reads are worked out. `docs/harbour-api.md` ("What each call costs") has the breakdown. Sweeping every 30 minutes instead of 10 (`CRON_SWEEP` in `src/rules.js` and the cron in `wrangler.toml`) would cut the sweeps' reads by two thirds, if reads ever matter more than writes. When a daily limit runs out, the harbour answers 503 and the app reads "No word from the harbour" until 00:00 UTC, which is 01:00 in a UK summer. Cloudflare's own Error 1027 page holds the app off for an hour at a time instead, since it isn't the harbour's own word. Phones keep their own state and send it again after.

## What would move it to the $5 plan

The paid plan (Workers Paid, $5 a month) needs no code change: upgrade the account in the dashboard and set a spending limit at the same time. Daily limits become monthly allowances: 10 million requests, 30 million CPU milliseconds, 25 billion D1 rows read and 50 million written. That carries about 13,000 active users a night on average, then about $0.00008 a user-night.

Defaults for when to move, yours to change:

- D1's rows written passing about **70,000 in a UTC day** (dashboard → D1 → binnacle-harbour → Metrics), which is 70% of the free allowance.
- The harbour opening beyond a friends' TestFlight.
- Workers reporting requests over the 10 ms CPU limit (dashboard → Workers → binnacle-harbour → Metrics → CPU time), most likely on App Attest's attestation.

Past tens of thousands of users a night, busy areas would move to a Durable Object per larger map square. Not needed before then.

## Not verified

- How D1 counts writes to a `WITHOUT ROWID` primary key and a partial index, and rows read by scans and key lookups; check the dashboard's D1 metrics against the figures above in the first week. And how D1 reports a used-up daily allowance (the Worker reads any D1 message about a limit or quota as "closed until 00:00 UTC").
- Whether the Cache API works on the free plan (its page names no plan limit), and whether its calls count toward a request's 50 subrequests.
- Whether cron runs count as requests: the sweeps would use 144 a day.
- That Workers static assets apply `public/_headers`.
- CPU per call on Workers, especially App Attest's attestation.
- App Attest against a real iPhone and Apple's live chain: the tests use their own certificate authority built to Apple's documented format.
- The format of Apple Place IDs (the server accepts 1–64 characters of `A–Z a–z 0–9 . _ -`).
