# The app's charts client

The app's side of Google as the main pub source (the owner's call, 17 December 2026), through the harbour's Worker (`docs/google.md`; `docs/harbour-api.md`, "Charts"). One design, merged on 22 December 2026 from three drafts of 19 December and checked against `server/src`, `server/tests/fixtures/charts.json`, `Chart.swift` and its tests. The drafts are in git: `git show c3fefb8:docs/charts-client.md`.

**Not built.** It waits on the owner's answers on Google (`docs/plan.md`, "Waiting on the owner"), and nothing here can run for real until the Worker is deployed. Every choice is Claude's default, the owner's to change; the ones worth his time are under "For the owner".

Apple Maps, the pasted key and the demo behave exactly as they do today.

## In short

- **The survey** sounds fixed map tiles for this source, and works out which tiles from your position rounded to about 100 metres, so what's asked says no more than that. The rest of the survey's rules carry over.
- **One allowance** covers soundings and times: 20 a minute (10 today) and 120 a night, counted in `SurveyBudget`, its night turning at 12:00 UTC as the server's does.
- **The token** is renewed when the server says it has expired, never by the phone's clock.
- **Pubs live 30 minutes.** The chart is surveyed again at 25, and the pub the needle is on is confirmed first.
- **Times** are asked for one pub (the needle's), one passage, after the pick.
- **Settings** gets a third choice, "Google Maps", with consent asked before anything is sent.
- **When Google can't answer**, the plate says why. Apple isn't a fallback.

## What the check found

Faults in the drafts, each fixed in the design below. "Run" means it was run: the server's against the real Worker code with its test harness, the survey's against a scratch copy of `BinnacleCore`.

| Fault | How it shows | The fix |
|---|---|---|
| Both drafts renew the token with under 120 s left. The server ends every token at 12:00 UTC, so one minted at 11:58 ends at 12:00 too, and each call mints another | Run: a phone asking every 20 s spends its key's 3 tokens in 40 s, then gets 429 for 12 hours. Noon UTC is 23:00 in Sydney | Only the server's 401 brings a new token ("The token"). Run: 2 tokens in the UTC day and no refusal, with the clock right, 4 or 20 minutes out either way, or 15 hours fast |
| A run of small tiles narrows down where you are. The survey asks for every tile within 100 m of you, nearest first, so which neighbours are asked, and in what order, can place you to well under 100 m | Read, from `Chart.wanted` | The tiles are worked out from the rounded position ("What's asked says no more than the rounded position") |
| A spent *route* cap would hold the soundings too (both drafts) | Run: with the route cap spent, or the Routes API switched off, times fail and soundings still answer 200. The caps are counted by kind (`charts.js`, `countGoogle`) | Holds are per kind ("When the server refuses") |
| A 502 retried at exactly its `retryAfter` (one draft) | Run: every retry counts, so 120 calls go in an hour, then 429 until noon | The survey's own back-off: 30 s doubling to 5 minutes, about 15 an hour |
| After the 25-minute renewal only the ground underfoot is sounded, since no pick is waiting (`AppModel.wantsFirm`). The needle's own pub goes unconfirmed and lapses at 30 minutes, mid-walk | Run: lost on 5 of 24 long walks | The needle's own pub is sounded too. Run: kept on 24 of 24, for 4.3 requests a renewal against 3.6 |
| A one-hour hold after `not_configured`, waived by Survey again (one draft) | Read: a hold also disables Survey again until it ends (`soundNext` sets `surveyAgainAt`), so it could never be waived | Back-off, not a hold, so Survey again stays live |
| Content lapses only if something wakes the survey, and nothing does while you stand still with the ground charted | Read: `wake(at:)` is only called for a retry, a hold or the minute | A timer of its own for the lapse |
| A time asked from a snapped origin on top of the pub can come back as 0 m in 0 s | Read: `RouteSample.figures` then falls to its floor of 0.1 m/s, which turns 140 m into 23 minutes | No time asked within 150 m |
| Two counters for one allowance: a meter in the client and the survey's budget | Read: they'd drift | `SurveyBudget` alone |

Held up by the check:

- **The origin grid doesn't move.** With the fixed tiles added, all 60 existing `ChartTests` pass unchanged.
- **The picks are right.** Planned from the rounded position on fixed tiles, and sounding the firm disc at every step, the chart's pick matched the true one at every one of 756 steps, and every open pub within arriving distance was charted: Edinburgh, London and Tromsø, centre and suburb, with all, 1 in 3 and 1 in 50 pubs open, and Google's answers in distance order or none.
- **The wire.** The tile's corners match `docs/harbour-api.md` to 1e-12. The charts token's message is the 73 bytes below. All 360,001 thousandths of a degree from −180 to 180 pass the Worker's snapping rule.

The survey model has no allowance, holds, failures or timers in it, so sections 3, 4 and 6 are read against the code, not run. A second reader checked the first version of this page; what they found is folded in.

Two of the drafts' claims didn't hold (counted before the rounding was added). Starting at zoom 10 isn't "as cheap or cheaper in every row": zoom 12 is cheaper in a suburb with pubs open (3 or 4 requests against 7) and dearer with few open (8 against 1). Zoom 10 stays, for the countryside and late at night. And the √2 on the probe size isn't always cheaper: 23 against 33 with 1 in 3 open, 44 against 39 with everything open. It stays, since late at night is when it saves.

## Where the drafts disagreed

| Question | Settled as | Why |
|---|---|---|
| Name of the source | `SourceTraits.googleCharts` | The charts are kept apart from the harbour, so not "harbour" |
| Trust Google's distance order? | No: `nearestFirst: false` | Google's page doesn't say what distance is measured from, and says answers aren't guaranteed consistent (read again 22 December). `false` already means no vouched disc and the square as the area, so the drafts' `shape`, `vouches` and clipped discs aren't needed |
| What is a full answer? | `more`, or `returned` of 20 or more | `more` alone is probably enough (Google sends the token "if the query can return more results"); 20 costs a rare extra split |
| Who counts the allowance? | `SurveyBudget`, on the main actor | It already plans the one wake-up |
| Client's shape | One actor over a small transport protocol | The stub for CI goes in at the transport |
| Settings | A third choice, not a new meaning for "Google Places" | The pasted key's path stays as it is, and consent has a place to be asked |
| The plate's Google credit and the phone's own fix for the town lookup | This source only | The pasted key's path is to stay unchanged. It's for development |
| Fall back to Apple when Google is out? | No | `docs/google.md`, section 4(a) |

## The design

### 1. Fixed tiles (core)

New `ChartGrid.swift`:

- `ChartGrid`: `.aroundOrigin` (today's squares, the default) or `.webMercator`.
- `MercatorTile(z, x, y)`: zoom 10 to 17, nil outside it. `containing(_:zoom:)`, the four edges by the server's own formulas (`google.js`, `tileBounds`), and `description` as `"z/x/y"`, which is all that's sent. The Worker works out the rectangle, so the phone's rounding can't change what Google is asked.
- `ChartRect`: a tile's extent in the chart's metres, with `side`, `centre`, `corners`, `distance(to:)`. On the origin grid it's built from `TileKey`'s own values.

`TileKey` is reused: level 0 is zoom 10 and level 7 is zoom 17, with the tile's own x and y. Children, parents, `Need` and `inFlight` work as they are. **`TileKey`'s own geometry (`side`, `minX`, `centre`, `distance`, `touchesChart`) is wrong for these keys**, so everything in `Chart` goes through `rect(tile)`, and `TileKey`'s geometry gets a comment saying so.

In `Chart.swift`:

- `SourceTraits` gains `grid` and `life` (section 4), both defaulted. `googleCharts = SourceTraits(cap: 20, nearestFirst: false, requestsPerSounding: 1, ring: 0, inFlight: 1, grid: .webMercator, life: 30 * 60)`.
- `SoundingArea` gains `square: MercatorTile?`, nil on the origin grid.
- `Chart.roots`: `[.root]`, or every zoom-10 tile that touches the 10 km disc (2 to 4 in the cities tried, more further north). `wanted` and `soundRadius` visit each root.
- The first sounding is the zoom-10 tile you're in, in place of `.root`.
- `finestTile(at:)` is the zoom-17 tile holding the point.
- A tile counts as small enough to probe up to 625 m × √2 on this grid, which gives zoom 15 in Britain (683 m at Edinburgh, 760 at London).
- The `tile == .root` special case in `area(for:)` and `queryArea` applies to the origin grid only.

A sounding's cost in metres varies with latitude: zoom 17 is 170 m at Edinburgh, 238 at Lisbon, about 305 at the equator. A full zoom-17 tile is taken as charted, as the 156 m tile is today, so near the equator a very busy street could hide a pub. The antimeridian isn't handled, as today.

**What's asked says no more than the rounded position.** For this source, `AppModel` gives the survey the fix snapped to thousandths of a degree, as times does, for the chart's origin and for `need`. A `slack` of 80 m, the furthest a snap can move you anywhere, is added to the ground underfoot, to the nearest pub's distance and to the disc round it, so nothing the true position needs is missed. The pick, the needle, distances and logging still use the true fix. It costs about a quarter more searches; it's the owner's to trade ("For the owner").

Debug logs print `tile.description` in public (`AppModel.soundingReturned`, `soundingFailed`). On this grid that's a real place, so they log the level only.

### 2. The wire (core)

New `ChartsAPI.swift`, apart from `HarbourAPI`, whose tests check that no body carries a coordinate and pin its error list to `wire.json`.

- **Requests.** `SoundRequest(square:openNow:)`. `TimesRequest(from:to:mode:)` takes the raw fix and snaps it itself, `(degrees × 1000).rounded() / 1000`, never −0, so an unsnapped origin can't be built. It's nil for a pub that isn't Google's.
- **Answers.** A place that won't decode is dropped, not the whole answer. `Place.pub` gives the same `Pub` the pasted key's path gives: id `"google:" + id`, times from seconds since 1970, `placeID` nil. `returned` and `more` are kept. A leg is a route, or no route (`null`).
- **`Pub`** gains `attributions: [Attribution]?` (provider and link), optional so old JSON still reads. Google's `googleMapsUri` stays on the wire type: Rendezvous already builds its link from the place ID.
- **The token's message** is `HarbourAPI.signedMessage("binnacle charts v1", …)`. For install ID `AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8` and time 1797015600 it is the 73 bytes `62696e6e61636c65206368617274732076310041414543417751464267634943516f4c4441304f4478415245684d554652595847426b61477877644868380031373937303135363030`.
- **`ChartsAPI.ErrorCode`**: `charts.json`'s 18 codes.

### 3. The allowance (core)

`SurveyBudget.googleCharts` is 40 a survey, 20 a minute, 120 a night. `AppModel.budget(for:)` needs the case, or this source gets Apple's budget, with no night limit. Twenty a minute, not the server's 10 today, because a first bearing in a dense centre took up to 14 in the model: `CHARTS.perMinute` in `server/src/rules.js` changes with it, at no extra cost in requests. The server counts soundings and times together before it asks Google, so both draw on it:

- `takeTime(at:)` takes from the minute and the night, never from the survey's 40. `refundTime()` gives back the night.
- `hold(until:)` sets `blockedUntil` if it's later, without lengthening `throttled`'s next wait. `RouteBudget` gets the same.
- **The night turns at 12:00 UTC** for this source. `SurveyBudget.nightKey(for:now:in:)` gives the server's night here and `ServiceRules.nightKey` for the others, used in the three places `AppModel` compares `budgetNight`. The chart itself is still renewed at 06:00 local.
- The count is in memory only. After a relaunch the server's 429 puts it right, at no cost.

The phone's minute is any 60 seconds, stricter than the server's clock minute. A slow request can still land one call too many in one server minute; that 429 is waited out and given back.

Each source keeps a `RouteBudget` of its own, parked as `parkedBudgets` parks the survey's, so a hold on Google's routes never reaches Apple's and Apple's own throttle survives a switch, as it does today.

### 4. Thirty minutes (core and `AppModel`)

`docs/google.md`, section 3: names, ratings and hours held about 30 minutes. For a source with a `life`:

- **At 25 minutes** the chart is set aside (`ChartPolicy`'s `.aged`, reading `traits.ages`: `life` less 5 minutes, or `Survey.maxAge`). The new one carries the old pubs, as today.
- **Carried pubs lapse** at `carriedUntil`: the old chart's start plus 30 minutes, or the old chart's own `carriedUntil` if it still carried any and that's sooner. One date for all of them, so none is ever kept too long. A chart that couldn't be replaced drops everything at 30.
- **The needle's own pub is confirmed.** While it's carried, the tiles it stands on join the ground underfoot in `Need`, for every caller of `need`.
- **If the needle's pub goes** (it shut, or lapsed) before the chart stands firm, the needle takes a fresh pick, which sounds the firm disc. Today it jumps to the first pub in hand, which here could be a poor one.
- **The chevrons** ask for the firm disc when the chart doesn't stand, since a renewed chart holds fewer pubs.
- **The lapse has a timer of its own.** The survey's wake-up can't do it: it's one slot that a retry or a hold overwrites, and `surveyIfNeeded` stops before any chart work with no fix or a retry pending. The timer drops the pubs whatever else is going on, `start()` does the same before anything else, and `stop()` cancels it. The renewal at 25 minutes does use the survey's wake, the earlier date winning.
- **The plate after a lapse.** With nothing left to offer, the lapse sets `search` to failed with the reason the survey is held or failing, and clears `outOfReachSince`. Otherwise a held survey, which never reaches `soundingFailed`, would leave "Taking a bearing…" up until the hold ends.

Out of signal or spent, the plate reads "Charts out of reach" once the 30 minutes are up. Other sources have no `life` and keep 4 hours.

### 5. The client (app)

New folder `Binnacle/Charts/`. `ChartsService`, one actor, over `ChartsTransport` (live, or the demo's stub).

- **Kept apart from the harbour**: its own ephemeral `URLSession` set up as `HarbourClient`'s, its own install key (`InstallKey.makeOffMain()`), its own Keychain items `charts.install` and `charts.token`, this device only. No harbour token, key or offset is ever used. Its 15 s timeout leaves room for the Worker's 8 s wait on Google.
- **Never logs** a token, square, origin or place; an error code at most.
- **A call**: get the token, send, read the reply. On a 401, drop that token (only if it's still the one held, as `HarbourModel.dropToken` does), mint once and send once more. The server refuses a 401 before counting, so the retry isn't a second call.

**The token.** Mint only with none held, or after a 401. `expiresAt` isn't used: a phone's clock can be hours out and still get a token, by signing again with the server's time. It costs one refused call, uncounted, on the first use of an evening. In use without a break that's 2 tokens a UTC day, and a third only if a call straddles noon. One mint at a time. Registering again once on `install_unknown` and signing again once on `proof_invalid`, as `HarbourModel.newToken` does.

With no token held, `AppModel.start()` asks for one ahead of the first sounding, so a first bearing doesn't wait on three calls in a row.

**App Attest** comes later behind `HarbourProver`, as a second key registered through `/v1/challenge` and `/v1/attest`. Until then the deployed default answers 403 `attest_required` to everyone, so testing needs `CHARTS_INSTALL_KEYS="true"`.

### 6. When the server refuses

`ChartsReply.classify` (core) reads the status, the body and `Retry-After`. Which kind is held matters: searches and routes have separate caps at the Worker and separate quotas at Google.

| Answer | Failure | What waits | How | Given back |
|---|---|---|---|---|
| 429 | `limited(until)` | both | hold to `retryAfter`, plus 0–5 s | yes |
| 503 `charts_spent`, over 2 minutes | `spent(until)` | its own kind | hold, plus 0–5 minutes | no |
| 503 `charts_spent`, 2 minutes or less | `spent(until)` | its own kind | `throttled`: 60 s, doubling to 10 minutes | no |
| 503 `harbour_closed`, or Cloudflare's 1027 page (an hour at most) | `closed(until)` | both | hold, plus 0–5 minutes | no |
| 502 `charts_unavailable` | `unavailable` | its own kind | back-off | no |
| 502 with no `retryAfter`, on times | `unavailable` | that pub | `markUnroutable`, 10 minutes | no |
| 500 `not_configured` | `notReady` | its own kind | back-off | no |
| 403 `attest_required`, 404, 426 `upgrade` | `notReady` | both | back-off | yes |
| 400, 405, 413, 422, any other 403 | `refused` | its own kind | back-off; it's a bug | yes |
| 401 twice, any other 500, a page that isn't JSON, a timeout | `noWord` | its own kind | back-off | no |
| Never reached the server (`PubSource.neverReached`) | `offline` | its own kind | back-off | yes |

- Back-off is `SurveyBudget.failed(at:)` for soundings, which only takes effect through `AppModel.retryAfter` and its wake, and `RouteBudget.throttled(at:)` for times. Where both kinds wait, both are set, whichever call failed.
- A cancelled call (the screen left, the passage thrown) is counted and causes no wait. The route code checks its batch before it throttles, as soundings check their generation.
- A failure while getting the token waits for both kinds and is always given back, since the call itself was never sent. A 429 there means the key's 3 tokens are spent, and runs to 00:00 UTC.
- "Given back" is the night's and the survey's count. The minute keeps it. Where it isn't clear whether the server counted, the phone counts it, so it never thinks it has more than it does.

In `AppModel.soundingFailed`, `PubSourceError.charts` is taken before the refund, not only before the waits: today's refund gives back every failure of any source but `.googlePlaces`, which would undo the "no" rows here. Apple and the pasted key never throw it.

**The words** (`SurveyText`, Claude's defaults), shown on the plate under "Charts out of reach" when there's nothing to offer:

- `spent`: "Google's charts are spent until 08:00."
- `closed`: "The charts are closed until 00:00."
- `limited` over 2 minutes: today's "The night's Google allowance is spent."
- `unavailable`, `noWord`, `refused`, short waits: today's "The charts are out of reach. Trying again shortly."
- `offline`: today's "No signal. The compass will try again."
- `notReady`: "Google's charts aren't open yet." For 426: "Update Binnacle to use Google's charts."

With pubs still on the plate, only `notReady` is said, as a refused key is today; otherwise the notice "Charts out of reach. Using the 21:12 survey." once.

### 7. Times

- `FigureSource` gains `chartsRoutes`, only for Google's pubs while this source is chosen. Its figures come from the route book. The pasted key's path stays on estimates.
- **What's asked**: the needle's own pub, the passage in use. Both passages in one call would cost two Google routes, and if either failed the whole call would.
- **When**: with the needle on the pub, after the pick, no sounding out, none about to go (a survey that's held doesn't block a time), over 150 m from the snapped origin to the pub, `routeBudget.take(1)` first and then `takeTime`. A pick doesn't wait for it: it's taken on estimates, and the time follows.
- **How long it's good for** (`RouteReuse`): 250 m or 15 minutes on foot, 1 km or 10 minutes by road. The book uses a sample to twice that, so never past 30 minutes. Apple's limits don't change.
- The sample's origin is the snapped one, and its straight line is measured from there, so the detour ratio is the one Google routed.
- VoiceOver's own announcement leaves out Google's driving minutes (`docs/google.md`, "VoiceOver"). Walking times are still said.

### 8. Choosing it, and consent

- `PlacesSource` gains `googleCharts`, "Google Maps". It's offered only when the endpoint is real **and** `HarbourEndpoint.hasCharts` is set, a second constant beside `base`, so opening the harbour doesn't offer charts that aren't set up. Until then Settings is as it is today. Once it's offered, the pasted key's choice reads "Google Places key".
- **Consent comes first.** Choosing it asks, before anything is sent: "Use Google Maps for the charts?", saying that Binnacle's server asks Google for open pubs in your map square and for the time to your pub from your position to about 100 metres; that Google sees the server, not your phone; that the server keeps no position, square or pub, only a key for this phone and a count of tonight's calls; and that you can switch back here. Cancel restores the last choice. Stored with a version, in defaults. The final words are the owner's and a lawyer's.
- Under the choice, two rows open Google's terms and its privacy policy.
- **An old key.** Keychain items outlive a deleted app and defaults don't. So a key found when consent is given for the first time is left over: it's sent a `/v1/leave` and wiped, then a new one is made.
- Switching away stops every call and keeps the key.
- `PubSource.Choice` (`appleMaps`, `googleKey`, `googleCharts`) replaces the Bool `searchUsesGoogle`, read at the same three places. `SettingsView.chosenCharts` gains `"charts"`, so closing Settings surveys from the new source.

### 9. The plate, and what Apple sees

- **Google's credit** on the plate, for this source only: a row directly under the pub's lines and above the harbour's, 16 pt high with 10 pt above it, keeping its height in north mode with the logo hidden. Google's own outlined logo, unlit and untinted, labelled "Google Maps". When a place names a data provider, the row is text instead, "Google Maps · Example Data Co": Google's policy says the text must name both, and that the logo alone isn't enough. This is a first version to render and judge, on brass by day and at dusk; the fallback is the white logo on a small navy inset.
- **Nothing of Google's goes to Apple**: no Apple search, no Apple routes, and `logArrival` looks up the town from the phone's own fix.
- `openNow` is true. Late at night that is what keeps a survey to a handful of requests. The cost: Google returns places with no listed hours only when it's false, so by its wording those pubs won't appear.

### 10. In CI

`-charts worker|spent`, with `-demo` only: `ChartsService` over a stub transport that answers in the wire's own shapes, the demo's pubs inside the tile asked for. Nothing is stored. Three shots: the plate with its credit, "spent", and Settings. The plain demo's shots shouldn't change by a pixel. The other failures are tested in the core, not shot.

## Tests

The existing `ChartTests` and `PassageTests` stay as they are.

- **Tiles**: the fixture's square and corners; parsing and edges; children tile their parent; roots cover the disc; every square asked is zoom 10–17; the origin grid's `rect` equals `TileKey`'s values exactly.
- **The survey on them**: a `FakeWorker` beside `FakeSource` (open only, 20 a page, `more`, ordered or shuffled). The pick matches the truth along walks in three cities; the ground underfoot is always charted; a full page vouches for nothing; `more` with 4 results is full, 19 without it isn't.
- **Life**: ages at 25 minutes, 4 hours for the others; carried pubs go at the earlier date, through two charts in a row; the needle's pub is confirmed after a renewal. The timer's own cases (no fix, offline, held) need `AppModel`'s logic in the core first (plan, phase 4) or a phone.
- **The wire** (`ChartsWireTests`, against `charts.json`): both requests, both answers, the spent body, the 18 codes, the 73 bytes; the pasted key's decoder and this one give the same pubs from the fixture's Google answer, `attributions` aside.
- **The rounded position**: two true positions in the same thousandth, with the same chart, ask for the same tiles in the same order.
- **Snapping**: a sweep through `JSONEncoder` and back passes the Worker's rule, on Linux and on macOS.
- **Refusals**: every row of the table above, with a token failure's own rule.
- **The allowance**: 19 soundings and 1 time fill the minute; `takeTime` leaves the survey's 40; a hold on one kind leaves the other; the night turns at 12:00 UTC.
- **The numbers match the server's**: a test reads `server/src/rules.js` and compares the minute, the night, the zooms, the page size and the origin step.
- **The token**: calls every 20 s from 11:55 to 12:10 UTC mint once, with the clock right, 20 minutes out either way and 15 hours fast.
- **The model**: the evening below, printed with `SURVEY_SIM=1`.

## Build order

1. Core: the grid and the traits, with the existing tests unchanged.
2. Core: the wire and the refusals.
3. Core: the allowance, the 30 minutes, `chartsRoutes`; the server's 20 a minute with it.
4. App: the service, its stub, `PubSource`, `AppModel`.
5. App: Settings and consent, the plate's credit, the shots. One CI run for 4 and 5 together.

Steps 1 to 3 need no Mac and change nothing anyone sees.

## What it asks of Google

Modelled on invented towns, with Google assumed to return every open pub in a tile, so estimates, not measurements. An evening is four 1 km walks between pubs in a dense centre, 75 minutes at each.

| | Everything open | 1 in 3 open | 1 in 50 open |
|---|---|---|---|
| First bearing | 13 | 5 | 1 |
| Evening, phone away at the pubs | 56 | 29 | 10 |
| The same with today's 4-hour life | 43 | 22 | 7 |
| Evening, app open throughout | 120 | 66 | 21 |
| Phone away, planned from the exact position | 44 | 23 | 6 |

Add about 16 times (one a leg and one each 250 m). The most in a first bearing anywhere tried was 14. Only the worst case, app open all evening with everything open, passes the night's 120; the phone being put away is far likelier.

- **Cost.** At list price the four-pub evening is about $1.10 to $2.04 (29 or 56 searches at $35 a thousand, 16 routes at $5). `docs/google.md` has $0.20–0.58, which fits a night of one pub (about $0.27 to $0.51 here).
- **Thirty minutes is cheap.** It adds about a third with the phone away at the pubs. With the app open all evening it's about three times. `docs/plan.md` had put it at about four times.
- **The server's soft caps** (250 searches, 300 routes a day, for everyone) cover about 4 to 9 evenings like that. Right for a small TestFlight, and to be raised with Google's own quota before more.

## Still unknown

Only a live test can say: how Google ranks inside a rectangle; whether `openNow` really leaves out pubs with no hours, and how many there are; which query finds pubs best; how long a call takes on a phone.

## Before Google is everyone's source

Not part of this client, and needed first (`docs/google.md`, section 3):

- **The harbour.** It counts by Apple's place IDs, and a Google pub has none, so with Google Maps chosen you can't drop anchor or see counts. Both sides need Google's IDs.
- **The logbook and the badges** keep and test Google's names and coordinates for good.
- Consent at first launch, the location prompt's words and the privacy label.
- App Attest for the charts key.
- Widgets, which show nothing of Google's until then.

## For the owner

None of these holds up anything today. Claude's default is first.

1. **How blurred your position is.** Work out the searches from a position rounded to about 100 metres, for about a quarter more searches. Or from the exact one, cheaper, where the run of small squares could place you more closely than the consent says.
2. **Pubs with no hours listed.** Hide them, by asking Google only for what's open: it keeps late-night searches, and the bill, small. Or show them and pay for more searches.
3. **Out of signal for 30 minutes.** The plate goes to "Charts out of reach", by a cautious reading of Google's terms. A bolder option: the needle keeps pointing at your pub with its name taken off, since Google lets coordinates be kept for 30 days.
4. **How people move to Google.** At first by choosing it in Settings, with consent asked there. It becomes the default, asked at first launch, once the list above is done.
5. **The Google credit on the plate.** Google's outlined logo straight on the brass, or white on a small navy inset. Best decided from the first shots.
