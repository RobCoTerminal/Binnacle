# Google Places as the main pub source

The owner's ask, 17 December 2026: "Find the best way to use Google Maps as well, because it's more popular, it has more pubs and more information" (`docs/decisions.md`). This is the answer: researched from Google's, Apple's and Cloudflare's own pages on 17 December 2026, then checked again claim by claim against those pages. Leans are Claude's, and the owner can change them. Prices are list prices in US dollars. Request counts per night are Claude's estimates; the survey's model has since been run with an open-only source (22 December 2026, `docs/charts-client.md`, "What it asks of Google"): they fit a night of one pub, and four pubs in a dense centre come to about $1.10–2.04. The Worker's side is written and tested, not deployed: `POST /v1/charts/token`, `/v1/charts/sound` and `/v1/charts/times` in `server/` (`server/src/charts.js`, `google.js`; described in `docs/harbour-api.md`, "Charts"). Its choices differ from the leans below in three places: a chart square is a Web Mercator tile `z/x/y` (zoom 10–17), so the app's survey has to sound fixed tiles rather than squares laid around the user; an origin not already in whole thousandths of a degree is refused, not snapped; and by default only App Attest keys get a charts token (`CHARTS_INSTALL_KEYS="true"` lets install keys in for testing). The app's charts client isn't built yet; its design is `docs/charts-client.md`.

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
- **Share cards.** A pub's name stays opt-in and carries the white Google Maps logo, or the card leaves it out (a reading). Built on 18 December 2026; where it sits and why is under "The cards' credit", below.
- **Rendezvous card.** Carry the place ID; friends without the app get a Maps URL with `query_place_id`.
- **Harbour.** Google place IDs instead of Apple's, and a longer limit than 64 characters (Google: "there is no maximum length for place IDs"; `server/src/common.js`, `HarbourAPI.isPlaceID`); crew notes carry the place ID, not a coordinate.
- **VoiceOver.** ToS 3.2.3(a)(iv) and (c)(vi) bar converting driving times to synthesized speech; announcing a pub as assistive technology is low risk by Claude's reading, unsettled.
- **Territories.** Leave out the China mainland and Vietnam storefronts (ToS 3.2.1(c)(v)).
- **EEA billing address.** If the billing address is in the European Economic Area, stricter terms apply, and finding a nearby business isn't among their permitted uses of Places content (cloud.google.com/terms/maps-platform/eea/maps-service-terms; …/eea-places-api-permitted-uses). The UK isn't in the EEA.
- **4.4(c)(ii).** "Customer will not provide to Google… any European End User's Personal Data" (EEA, Switzerland and the UK). A snapped square with no identifier, sent from Cloudflare, is argued not to be personal data; that is a lawyer's question, and the Routes origin is sent in any design.

**The cards' credit** (18 December 2026). The Places policies page (developers.google.com/maps/documentation/places/web-service/policies, "Last updated 2026-12-16 UTC", read again on 18 December 2026; its attribution section reads word for word as the 14 December version first read) says, in its own words:

- "Attribution should take the form of the Google Maps logo whenever possible. In cases where space is limited, the text Google Maps is acceptable." "It must always be clear to end users which content is provided by Google Maps."
- "Use the official Google Maps logo files." "Don't modify the logo in any way." "Maintain the aspect ratio of the logo to prevent distortion." "Use the outlined logo on a busy background, like a map or image." "Use the non-outlined logo on a plain background, like a solid color or subtle gradient."
- "Minimum logo height: 16dp", "Maximum logo height: 19dp", "Minimum logo clear space: 10dp on left, right and top, 5dp on the bottom".
- "Maintain an accessible contrast between the logo and the background." "Include an accessibility label with the text Google Maps."
- For the words instead: "Don't change the capitalization of Google Maps", "Don't wrap Google Maps onto multiple lines", "Don't localize Google Maps into another language"; font "Roboto. Loading the font is optional", fallback "Any sans serif body font already used in your product"; style "Normal", weight "400", colour "White, black (#1F1F1F), or gray (#5E5E5E). Maintain accessible (4.5:1) contrast against the background", size "Minimum font size: 12sp", "Maximum font size: 16sp".
- Under "Visual requirements": "Position attribution near the top or bottom of the content, and within the same visual container. For a single line of content, attribution can be positioned to the right or left." "Visually distinguish Google Maps Platform Content from other content by using UI cues such as a border, background color, shadow, or sufficient whitespace." "Don't misrepresent Google Maps by attributing it with non-Google Maps Platform content." "Verify that the attribution is always visible and legible. Never remove, hide, obscure, or modify it." And under its examples: "Don't obscure the Google Maps attribution or mix it with content from other sources".

What the cards do, by Claude's reading (not a lawyer's), as Claude's defaults the owner can change:

- Only a card that prints a Google pub's name carries the credit: a pin card with the pub named (opt-in), and the Rendezvous card for a Google pub (`CardLines.credit`, `Rendezvous.attribution`). A pin remembers where its pub came from (`EarnedBadge.pubSource`, from the log entry's `google:` place ID), so an Apple pub's card carries none.
- The logo: Google's own white, non-outlined file, unmodified, from the page's "Download the Google Maps attribution assets" (Google_Maps_Attribution_Assets.zip at developers.google.com/static/maps/documentation/images/, its files dated 7 October 2024; `GoogleMaps_Logo_White.svg`, 98 x 18, SHA-256 727012e1…3503ec), in `Binnacle/Assets.xcassets/Cards/GoogleMapsLogoWhite.imageset` as a vector. The card's ground is a navy gradient under a fine grain at soft light, which Claude reads as a "subtle gradient", so the non-outlined logo; white on navy is well past 4.5:1.
- Where: centred directly under the last line of the Google content it credits, in the card's flow of words. On a pin card that's the pub line; on the Rendezvous it's the address, since the pub's name and address are both Google's. The logo's top is 10 pt under that line's ink, it's 16 pt high (about 87 pt wide), and the 5 pt under it are kept clear. Below that, a pin card has the flow's usual gap to the sign-off (20 pt on a Post, 22 on a Story), and the Rendezvous has the bearing's fix, 12 to 14 pt further down. So the logo sits 10 pt from what it credits and about 25 pt (Story 27) or more above Binnacle's sign-off. Nothing else is within 10 pt to either side or above it, or 5 pt below. On a story it's above the sign-off, so out of the 113 pt band at the foot that a reply field may cover (`KeepsakeFormat.safe`). VoiceOver reads "Google Maps" where it's printed, after the pub's line (on the Rendezvous, after the address), and the logo carries that label.
- Why there, by Claude's reading, not a lawyer's: the logo first sat centred under the sign-off, at the card's foot. On a pin card that put it about 40 pt under the pub line, past the imprint rule and the serial, so it read as crediting the whole card: Binnacle's pin, title, citation and sign-off as well as the pub's name. The policy asks that it be clear which content is Google's, that the credit sit near the top or bottom of that content, and that Google not be credited with content that isn't Google's. Directly under the Google lines, with space and the sign-off's rule below it, it reads as the pub's credit. The Google lines are set apart from Binnacle's by their style (caps under an italic citation, or a large name) and the space round them, which Claude reads as the policy's "sufficient whitespace". The side position Google allows for a single line isn't used: a pub line is often two lines, and every line on the card is centred on one axis.
- What it costs: the flow is 31 pt taller (10 + 16 + 5), so the hero above it has 31 pt less room. On a pin card with a long pub line on a Post the pin gets smaller: `pin-fit` (Boxing the Compass at "The Royal Hotel and Station Bar, Brora") goes from a 132 pt frame to 98 with the core tests' stand-in measure (Story 207 to 173). On the Rendezvous the bearing now starts under the logo rather than under the words, and the compass gives up the room: on a Post 150 to 137 pt for a short name and 136 to 105 for the 40-character fit card (Story 159 to 128). It shrinks down to 84 pt on either format before the bearing goes under its 30 pt from the fix to the bezel's edge (32 to the line's end, 2 pt inside it; `CardMetrics.rendezvousCompass`, Claude's default; 84 pt is the smallest compass whose bezel engraving still reads as two lines). The compass used to stop at 100 pt (Story 120), and then the bearing gave first, so ordinary long Google cards got short bearings. On a Post, "The Royal Hotel and Station Bar, Brora" over "Fountain Square, Brora KW9 6NX" had 26.8 pt, and over the two-line "11 Commercial Quay, Rotterdam-Delfshaven" 14.5 pt; on a Story, 24.5 pt. Now they get a 94.5 pt compass with the usual 32 pt bearing to the line's end, an 84 pt compass with 30.5, and a 112.5 pt compass with 32. These numbers are all with the stand-in measure. The second card is already at the floor: its bearing is 28.5 pt to the bezel's edge, 1.5 under the rule, and a longer card shortens it further. The 72-character "The Grand Old Duke of York Inn and Restaurant at Kirkby Lonsdale Station", on three lines over that two-line address, leaves a Post's compass at 84 pt and the bearing at 19.5 pt (3.5 under the old rule, 32 for an Apple pub). Past the floor the bearing shortens, as it did before. A Story fits that card at 124.5 pt with the full bearing. No card in CI is that long.
- Without the logo in the bundle: the words "Google Maps" in white, SF Pro (the system's sans) regular 12 pt, on one line, in the logo's place.
- Code: `CardMetrics.creditGap`, `creditHeight`, `creditClearBelow` and `creditText`, `CardPlan.Credit` and the room the flow makes for it (BinnacleCore), `CardCredit`, drawn by `CardWords` (`Binnacle/Screens/CardSheet.swift`). `CardSheetTests.testGooglesCreditSitsDirectlyUnderTheContentItCredits` checks the clear space and that nothing overlaps, on both formats, for pin and Rendezvous cards and the long-name fit cards.
- In CI (`ShareCards.exportForCI`): `pin-fit` (a pin named at a Google pub), `rendezvous`, `rendezvous-fit` and `rendezvous-numbered` carry the logo; `pin-named` doesn't, because the demo's log holds Apple pubs, and nor do `rendezvous-apple`, the promotion or the record. The first CI run of the rebuilt cards is what shows actool took the SVG and where the logo lands.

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

- How Text Search ranks by distance inside a rectangle (Google's page doesn't say what distance is measured from, read again 22 December 2026); which type to filter on; whether the free IDs-only search applies `openNow` and `minRating`; whether the Demo Key returns ratings.
- Whether an empty answer is billed; Google's default per-minute quota and its error when the daily quota is spent.
- The Worker's added latency, and App Attest's CPU time against Workers Free's 10 ms.
- The real number of requests a night. Modelled on invented towns in `docs/charts-client.md`; only use will tell.
- The terms readings marked above, Apple's enforcement of §2.4, and the EEA answer.
