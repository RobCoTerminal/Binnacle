# Google Places as the main pub source

The owner's ask, 17 December 2026: "Find the best way to use Google Maps as well, because it's more popular, it has more pubs and more information" (`docs/decisions.md`). This is the answer: researched from Google's, Apple's and Cloudflare's own pages on 17 December 2026, then checked again claim by claim against those pages. Leans are Claude's, and the owner can change them. Prices are list prices in US dollars. Request counts per night are Claude's estimates; the survey's model hasn't been run with an open-only source. The Worker's side is written and tested, not deployed: `POST /v1/charts/token`, `/v1/charts/sound` and `/v1/charts/times` in `server/` (`server/src/charts.js`, `google.js`; described in `docs/harbour-api.md`, "Charts"). Its choices differ from the leans below in three places: a chart square is a Web Mercator tile `z/x/y` (zoom 10–17), so the app's survey has to sound fixed tiles rather than squares laid around the user; an origin not already in whole thousandths of a degree is refused, not snapped; and by default only App Attest keys get a charts token (`CHARTS_INSTALL_KEYS="true"` lets install keys in for testing). The app's charts client isn't written yet.

## In short

- **How:** the harbour's Cloudflare Worker (`server/`) becomes the only thing that talks to Google. It holds the key as a Worker secret, builds every Google request itself, and serves only phones that pass App Attest. The key is never in the repo, CI, the app or chat.
- **Why not the alternatives:** a key inside the app is ruled out by Google ("Web service API keys are not expected to be publicly exposed"; the iOS restriction is a header, and "Bypassing this restriction is straightforward", cloud.google.com/docs/authentication/api-keys). Google's own iOS SDK with Firebase App Check is Google's first preference, but it covers search only: the Routes API, which gives walking and driving times, has no iOS SDK, so a server is needed in any design.
- **What it costs:** about $0.20–0.58 per active user per night, with a hard ceiling per phone of $4.20 a night set on the server. At six nights a month per user (an assumption), about $1,085–3,365 a month per 1,000 users, $70–280 at 100 users. Each Enterprise SKU has 1,000 free requests a month; the old $200 monthly credit is gone. A cheaper variant (a free IDs-only search, then details for the candidates only) may cost $340–700 per 1,000 users and needs a live test. Workers Paid ($5 a month) once charts go live.
- **What the terms ask:** the "Google Maps" logo on the plate (no map is needed); no Apple route times or Apple geocoding of Google pubs; names, ratings and hours held about 30 minutes, place IDs kept indefinitely, coordinates at most 30 days; the logbook, badges, widgets, share cards, harbour and VoiceOver need changes (below).
- **Apple Maps:** Claude's lean is to take it off the plate in release builds. Apple's own licence bars showing its map data without an Apple map, which today's Apple-default plate already does, and adding an Apple map would put a non-Google map beside Google content, which Google's terms bar.
- **The owner's part:** a Google Cloud project with billing, two APIs, an API-restricted key, daily quota caps and budget alerts; the key pasted once into Cloudflare as a secret; and one answer: is the billing address in the EEA? Live behaviour (below) can be tested first on Google's free Demo Key or a small dev project.

## 1. Architecture

**The Worker as the only client of Google (Claude's lean).**

- The key never ships, and rotating it needs no app update.
- The Worker builds each Google request. Google: "Construct your Google Maps Platform requests on the proxy server. Don't allow clients to relay arbitrary API calls… Always require authentication for client access to the proxy servers" (developers.google.com/maps/api-security-best-practices). A stolen token can't buy dearer fields or reach other APIs.
- Limits per phone live on the server: today the night's count is in memory, and a relaunch starts it again (the plan's Known risks).
- Google sees Cloudflare's address, not the phone's. The Worker must always send a location, or Text Search biases by IP, which would be Cloudflare's.
- It reuses what `server/` has: App Attest, nightly tokens, rate limits, logs off.

What it costs: it needs the domain and the Developer Program's Team ID (both under way); one more hop per request (unmeasured); no Google if the Worker is down; and it changes the server's promise ("never takes or stores a position", `server/README.md`), so the charts route needs its own identity, its own disclosure and no logging.

**The routes** (Claude's leans):

- `POST /v1/charts/sound`: a chart square on a fixed grid, and whether only open places are wanted. The Worker makes the fixed Google call, trims the answer, sends `Cache-Control: no-store` and keeps nothing.
- `POST /v1/charts/times`: an origin snapped to about 0.001° (roughly 60–110 m, so walking times stay within about a minute) and a place ID; it calls the Routes API for walking and driving.
- Tokens: App Attest, then a nightly token, as the harbour's. Charts get their own identity, never linked to a harbour handle. Widgets can't use App Attest ("Action, extensible SSO, and watchOS extensions are supported. All other extension types are not supported", developer.apple.com/documentation/devicecheck/establishing-your-app-s-integrity), so the app mints the token and shares it through a keychain access group, and the Worker gives widget calls their own tight limit.
- Limits: strict counters in a Durable Object or D1 (Cloudflare's rate-limit binding is "approximate"): 10 a minute and 120 a night per phone, a soft global daily cap under Google's hard quota, and Google's quota error passed on as `charts_spent` with a retry time.
- Plan: on Workers Free, D1's 100,000 rows written a day is already the harbour's first limit (about 1,300 users a night, `server/README.md`); move to Workers Paid when charts go live.
- The routes say what the app wants, not which Google call answers it, so the call can change without an app update.

**No IP restriction on the key.** Google: "IP restrictions might be impractical in… cloud environments that rely on dynamic IP addresses." Cloudflare's published ranges "are shared across customers", and dedicated egress addresses are Enterprise-only. The key is protected by being secret, by its API restriction, by quotas, and by two-factor sign-in on both accounts.

## 2. Which Google calls

**Search: Text Search (New)** (developers.google.com/maps/documentation/places/web-service/text-search), at the same $35 per 1,000 as Nearby Search:

- `openNow: true`: "return only those places that are open for business at the time the query is sent". Nearby Search has no such filter, so late at night closed pubs fill its 20 results; the plan's model needs about 20 Nearby requests for a city centre's first bearing.
- `rankPreference: DISTANCE`, `pageSize: 20` (at most 60 results across pages), `locationRestriction` set to the chart square (rectangles only).
- Types: Text Search takes one type ("You can specify only one type"), and `pub` and `bar` are separate types, with `irish_pub`, `brewpub`, `beer_garden`, `sports_bar` and `cocktail_bar` added in February 2026. A live test decides between `pub` without strict filtering, `bar` with it, or a text query alone. Nearby takes a list of types, which keeps it the fallback.
- Fields (Enterprise): `places.id, displayName, location, rating, userRatingCount, currentOpeningHours.openNow, currentOpeningHours.nextCloseTime, currentOpeningHours.nextOpenTime, businessStatus, primaryType, types, shortFormattedAddress, googleMapsUri, attributions`, and `nextPageToken`. Never `reviews`, `servesBeer`, `routingSummaries` or any other Atmosphere field: they raise every request to $40.
- The pick (4.2 or better with 40 ratings) stays on the phone; `minRating` steps only in halves and can't count ratings.
- Google's place ID is already kept, in `Pub.id` ("google:" prefix, `GooglePlaces.swift`).

**Times: the Routes API, Essentials tier** ($5 per 1,000, 10,000 free a month): `computeRoutes`, traffic-unaware, walking and driving, to the chosen pub only, its destination given by place ID; refreshed after about 250 m (Claude's default). Traffic-aware times move it to $10. `computeRoutes` costs the same as the matrix for one pub and works on the free Demo Key, which the matrix doesn't.

**The cheaper variant to test:** a Text Search asking only for IDs, which Google bills at nothing ("unlimited usage at no cost for IDs Only"), with `openNow` and `minRating`, then Place Details Enterprise ($20 per 1,000) for candidates in order until one passes the pick. About three to five times cheaper; the cost is that "the nearest" rests on Google's ordering, not the chart's own distances. Whether the filters apply to the free search is untested.

**Cost per active user per night** (list price):

| Plan | Requests a night | Cost |
|---|---|---|
| Today's Nearby design, ordinary city | 7 | $0.25 |
| Today's Nearby design, late, city centre | 20 | $0.70 |
| Ceiling per phone | 120 | $4.20 |
| Text Search with open-now, plus times (estimate) | 5–15 searches, 4–10 routes | $0.20–0.58 |
| IDs, then details (estimate) | 3–6 details, plus routes | $0.08–0.17 |

Per 1,000 users a month at six nights each: today's design $1,435–4,025; Text Search $1,085–3,365; IDs then details $340–700 plus routes. At 10,000 users, Text Search's searches alone are $9,065–23,065 a month. Sources: developers.google.com/maps/billing-and-pricing/pricing and …/march-2025.

## 3. What the terms ask

Sources: the Google Maps Platform Terms of Service (modified 26 August 2026, cloud.google.com/maps-platform/terms), the Service Specific Terms (modified 16 December 2026, …/terms/maps-service-terms) and the Places policies (developers.google.com/maps/documentation/places/web-service/policies). These are Claude's readings, not a lawyer's.

**Attribution with no map.** Allowed: "Customer may use Google Maps Content from the Places API in Customer Applications without a corresponding Google Map" (SST 15.1; 20.1 for Routes). Attribution is required (ToS 3.2.2(b)), as the logo "whenever possible": 16–19 dp high, clear space 10 dp left, right and top and 5 dp below, unmodified, with the accessibility label "Google Maps"; white or grey on a plain plate, outlined on textured art. So no brass tint, no engraving, no Suffix. The text fallback is a sans (SF Pro), 12–16 pt, regular weight. It sits at the top or foot of the same container as the Google content, and one logo covers the plate when the times are Google's too. Recommended, and possibly required by law: a line on how the pick is made (open now, 4.2 or better with 40 ratings, nearest).

**No Apple routing or geocoding of Google pubs.** ToS 3.2.3(a): "Customer will not export, extract, or otherwise scrape Google Maps Content for use outside the Services." The code already sends only Apple pubs to Apple for times (`FigureSource.choose`, `Passage.swift`). `PlaceLookup` reverse-geocodes the pub's coordinate with CLGeocoder (deprecated in iOS 26, "Use MapKit"); use the phone's own fix instead. Tapping through opens Google Maps by a Maps URL: no key, no charge.

**Keeping data.** No caching "except as expressly permitted" (ToS 3.2.3(b)); no copying of business names (3.2.3(a)(iii)); place IDs may be stored indefinitely and refreshed free after 12 months; coordinates for up to 30 days (SST 15.3). "Cache" isn't defined, so whether the in-memory chart counts can't be settled; Claude's lean is a 30-minute life for names, ratings and hours (`Survey.maxAge` is 4 hours today).

**Disclosure and consent.** The app's terms must say it includes Google Maps features and content, with links to maps.google.com/help/terms_maps/ and policies.google.com/privacy (ToS 3.2.2(a)(i)). Users must be told in advance that their location is combined with another provider's data, with "express, prior, revocable consent" (4.4(c)(iii)), and Apple's guidelines ask the same (5.1.5, 5.1.2(i), which also says an app "may not require users to enable… location services… to use the app"). So once Google is the source, the location prompt says the position goes to Google Maps, through Binnacle's server, to find open pubs and walking times. Privacy label, Claude's lean: Precise Location, for App Functionality, not linked, not tracking.

**What has to change in the app:**

- **Logbook.** It keeps each pub's name and coordinate for good. Keep the place ID (already in `LogEntry.pubID`) and the phone's own fix; fetch names fresh, at a cost per view. Whether a name the user confirmed counts as the user's own data is unsettled.
- **Badges.** Evaluate them on the phone's own arrival fix, never Google's coordinate: ToS 3.2.3(c)(iv) bars "point-in-polygon analysis" on Places coordinates, and the Orkney box (Scapa Flow), Sixty North, the Arctic Circle, Boxing the Compass, Shore Leave and the seasons do just that.
- **Widgets.** Keep the ID and coordinates, fetch names and hours through the Worker under their own budget (WidgetKit allows "40 to 70 refreshes" a day); a Lock Screen needle with no Google name needs no attribution (a reading).
- **Share cards.** A pub's name stays opt-in and carries the white Google Maps logo, or the card leaves it out (a reading).
- **Rendezvous card.** Carry the place ID; friends without the app get a Maps URL with `query_place_id`.
- **Harbour.** Google place IDs instead of Apple's, and a longer limit than 64 characters (Google: "there is no maximum length for place IDs"; `server/src/common.js`, `HarbourAPI.isPlaceID`); crew notes carry the place ID, not a coordinate.
- **VoiceOver.** ToS 3.2.3(a)(iv) and (c)(vi) bar converting driving times to synthesized speech; announcing a pub as assistive technology is low risk by Claude's reading, unsettled.
- **Territories.** Leave out the China mainland and Vietnam storefronts (ToS 3.2.1(c)(v)).
- **EEA billing address.** If the billing address is in the European Economic Area, stricter terms apply, and finding a nearby business isn't among their permitted uses of Places content (cloud.google.com/terms/maps-platform/eea/maps-service-terms; …/eea-places-api-permitted-uses). The UK isn't in the EEA.
- **4.4(c)(ii).** "Customer will not provide to Google… any European End User's Personal Data" (EEA, Switzerland and the UK). A snapped square with no identifier, sent from Cloudflare, is argued not to be personal data; that is a lawyer's question, and the Routes origin is sent in any design.

## 4. Apple Maps' role

Apple's licence, Developer Program License Agreement, Attachment 6 §2.4 (developer.apple.com/support/terms/apple-developer-program-license-agreement/): "You may not surface Map Data within Your Application… without displaying the corresponding Apple map provided through the Apple Maps Service." Map Data includes coordinates and points of interest. Today's plate shows Apple's pubs and route times with no map, so the app is already in that position; how strictly Apple enforces it is unknown.

- **(a) Claude's lean:** Apple off the plate in release builds. Google gives the pubs and the times. When Google can't answer, the chart in hand stands for its 30 minutes, then the quiet "out of reach" line. The Apple provider stays for the demo. One set of terms, one kind of place ID.
- **(b) Apple as a fallback:** it needs a small Apple map whenever Apple is the source, and that map beside Google content meets ToS 3.2.3(e): "Customer will not use the Google Maps Core Services with or near a non-Google Map." Two sets of terms at risk instead of one.
- The risk in (a): if the project's daily quota runs out, the compass is out for everyone until midnight Pacific time (08:00 in the UK). The caps per phone and the Worker's soft cap guard against it.

## 5. What the owner does, in order

1. Google Cloud: a project (say `binnacle-places`), with two-factor sign-in.
2. Billing: a billing account linked to it. Tell Claude whether its address is in the EEA.
3. Enable only Places API (New) and Routes API.
4. A key, `worker-server`, restricted to those two APIs, with no application restriction (section 1).
5. Quotas, the hard cap ("To put a hard cap on usage of an API, lower its per-day quota"): for TestFlight, Claude's leans are Text Search 300 a day (at most $10.50), Place Details 200, Routes counted in its own unit.
6. Budget alerts, for example at $25 and $100 ("A budget alert notifies you about costs, but it doesn't cap usage").
7. Cloudflare, once the domain is bought: deploy the Worker (`server/README.md`), add the key as the secret `GOOGLE_PLACES_KEY`, turn on two-factor sign-in, and require App Attest once the Team ID exists; Workers Paid with a spending limit when charts go live.
8. App Store Connect: leave out the China mainland and Vietnam; privacy label as above.
9. The website: terms naming Google Maps with the two links, and a privacy policy saying the position goes to Google through Binnacle's server.

**Before that, to test** what's still unknown, without the Worker: Google's free Demo Key (100 requests a day per API; ratings may be withheld) or a small `binnacle-dev` project capped at 32 requests a day per Enterprise method, which stays inside the free 1,000 a month. Claude can run the tests without seeing the key if it's saved as a network secret for `places.googleapis.com` and `routes.googleapis.com` (header `X-Goog-Api-Key`).

## 6. Still unknown

- How Text Search ranks by distance inside a rectangle; which type to filter on; whether the free IDs-only search applies `openNow` and `minRating`; whether the Demo Key returns ratings.
- Whether an empty answer is billed; Google's default per-minute quota and its error when the daily quota is spent.
- The Worker's added latency, and App Attest's CPU time against Workers Free's 10 ms.
- The real number of requests a night (an open-only stand-in source in `ChartTests` would model it).
- The terms readings marked above, Apple's enforcement of §2.4, and the EEA answer.
