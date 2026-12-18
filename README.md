# Binnacle

A brass ship's compass for iPhone that points to the nearest well-regarded pub. You walk where the needle points and log the pub when you arrive. Rank and enamel pins come from the places you've been. Drinks are never counted.

Binnacle is a working name. The app is native SwiftUI for iOS 26 and later (the iPhone 11 and later, and the iPhone SE from its 2nd generation), iPhone only, with no third-party dependencies.

## Status

- `BinnacleCore` passes all 396 of its tests on Linux. It holds the geometry, pub ranking, logbook rules, rank, pins, promotions, papers and the words on share cards (`Keepsakes.swift`), Google Places decoding, the survey's chart (`Chart.swift`), the compass's physics, sky and the light its brass shaders read (`docs/instrument.md`), the switchboard's rules (passages, route figures, the switches' detents and every line of its copy), and the harbour's rules (`Harbour*.swift`: states and timers, counts in words, callsigns, crew words and sealed notes, the API's bodies, when the phone asks the server, and every word the harbour says). The harbour's server (`server/`) passes its 174 tests with `node --test`, Google's charts routes among them. `scripts/check.sh` runs both, and type-checks the app against stand-ins for Apple's frameworks, in under a minute on Linux; CI's Linux job runs it on every push that touches code.
- The survey (see [Where the pubs come from](#where-the-pubs-come-from)) replaces the search every 250 m or 4 minutes. Its shots are `compass-sounding` and `compass-again`. It first built in CI in run 48857584109 (commit `4e3c8ba`), and with three more reviews' fixes in run 48874293340 (commit `80c0b47`). MapKit's real answers on a phone are still untested: on Linux the model's survey and pick flow has only been run against invented towns.
- Pins, ribbons and rank insignia are struck and lit by the room light, promotions come with papers, and keepsakes share as Story or Post images. Its shots are `promotion`, `keepsake`, `keepsake-post`, `specimens`, `award-day`, and the exported cards in `cards/`. It first built in run 48857584109 too. That run's shots showed faults in the plate, the share cards, the paper, the award sheet's buttons and the specimens tray, and run 48874293340 shows them fixed. On 18 December the share cards were rebuilt to a new design, without the chart border, with one caps style and Google's logo under the Google lines it credits (`docs/cards.md`), and first drawn in run 50236439048, which also showed the compass's Metal shaders drawing in an exported card, so the cards now carry the app's turned-brass compass.
- The app builds in Xcode 26.3 against the iOS 26.2 SDK, in the Swift 6 language mode. That's checked on every push to `main` that touches the app, by `.github/workflows/build.yml`, which also takes demo-mode screenshots of every screen on an iPhone 17 Pro simulator (at the default and the accessibility extra-large text size, and in day and dusk light), a few screens under Bold Text, Increase Contrast, Reduce Motion and Reduce Transparency, a few on an iPhone SE and a Pro Max, and a 15-second demo video. They're in each run's `screenshots` and `video` artifacts.
- The last good CI run, and the one in progress, are at the top of `docs/plan.md`, "Where things stand". `docs/log.md` has the runs and what they showed. Run 48700865761 confirmed the SE and Pro Max layouts; the build log's one deliberate Swift warning is `CLGeocoder`'s deprecation.
- The turned brass (bezel, crown, pointer and lubber mark, in `Binnacle/Design/Brass.metal`; see `docs/metal-spec.md`) builds and renders in CI: run 48739960583 compiled it with Apple's Metal compiler and no warnings. Of the spec's device checks, D2 and D4 are settled, D1 is settled by run 50196529024's art probe (SwiftUI composites shader output gamma-encoded, as the brass assumes), and D3 (GPU cost) needs a phone.
- The switchboard ([The board](#the-board)) built cleanly in Xcode 26.3 in run 48791325324, with its new shots: `switches`, `switches-north`, `passenger`, `terms`, `compass-north`, `compass-road` and `compass-estimates`. The fixes from reviewing those shots and the code (`docs/log.md` lists them) built cleanly in run 48810390525; at the accessibility extra-large size the dial measures 243 pt in all three of `compass`, `switches` and `switches-north`, up from 188, and no longer resizes when a switch is thrown.
- The harbour (`docs/social.md`) is in the app: the header lantern, the plate's harbour row, Drop anchor, the join card, the harbour sheet, bring aboard, Settings → Harbour and the riding light's stand view. Its shots are the eight `harbour-*`, and it first built in run 48955551347 (commit `405ee86`). The server (`server/`) isn't deployed. Until the owner has the domain, the app sends nothing and says the harbour isn't open yet (`HarbourEndpoint`). `-harbour demo` shows it with invented crew.
- The app is set in the owner's Suffix Serif (17 December), in builds that carry the licensed fonts, by `docs/type.md`'s role map: the compass card and the plate's and board's live figures are in Charter, the bezel's face (Claude's defaults). A build without the fonts shows the system's type the app had before, as `-type now` does (demo only). Suffix Serif first rendered in run 48902555701.
- The Almanac widget (Lock Screen and Home Screen: tonight's moon at its true phase and tilt, sunset, lamp lit, the moon's rise or set and sunrise where you are) and the Take a Bearing control are built, and first built in CI in run 50168846419 (commit `1abf6c2`); their faces are shot as `widgets`, `widgets-lock` and `widgets-tinted`. A widget can't be placed in a simulator, so how they look placed, in StandBy and on Always On waits for a phone. The sky's rise and set times agree with the US Naval Observatory's to within a minute.
- The generated art is in the app (`design/art/`, [Ranks and pins](#ranks-and-pins)), first built in run 50196529024 (commit `85b6bac`): its shots matched the shader's port within 1.5 L* under the day, dusk and night skies, and showed three things to fix: the enamel's sheen under a light from straight above, Increase Contrast, and code-drawn Scapa Flow's gilt beside the set. Stage 2 fixed them in run 50236439048 (commit `d061017`): a soft spot of gloss under a high light, a dark line where enamel meets metal under Increase Contrast, and Scapa Flow's gilt within ΔE 1.3 of the set's. Run 50274972688 cleared the specks stage 2 left on six pins' rims and most of its darkened texels along the enamel's edges. Its probe is `art-probe`.
- The Rendezvous card is built, and first built in run 50168846419: a long press on the plate's pub sends a card naming the pub and its street, with a map link in the message for friends without the app, and nothing about the sender. Its shot is `rendezvous`, its cards `story-rendezvous` and `post-rendezvous` in `cards/`.
- UI tests with Apple's accessibility audit (`BinnacleUITests/`) first ran in run 50236439048, where the default pass ran out of time on the compass screens. Since run 50274972688 every test runs, in about 20 minutes; its audit found two faults in the app, a picker cutting its value at the largest text size and the promotion paper's serial at 3.7:1, under the 4.5:1 bar (Claude's default), both fixed and seen fixed in run 50366107284, which let through the issues that read as the design's, each with its reason (Claude's defaults: `KnownIssues.swift`, `docs/log.md`).
- It hasn't run on a real iPhone yet, so the compass heading, the motion physics, haptics and real-world logging are untested.
- `Binnacle.xcodeproj` was written by hand in the Xcode 16 format, and `xcodebuild` accepts it. If the Xcode app itself won't open it, see [If the project won't open](#if-the-project-wont-open).
- No local Xcode is used. App builds, tests and screenshots all run in CI, and the owner tests on the phone through TestFlight. `CLAUDE.md` has the working rules.
- `docs/plan.md` starts with where things stand: read it first. It then sets out the remaining work, in order, up to TestFlight.

## Running it

This project's own builds run in CI, but anyone with a Mac can run it locally. You need Xcode 16 or later. For your own phone, a free Apple ID is enough to sign the app. TestFlight and the App Store need an Apple Developer Program membership.

1. Open `Binnacle.xcodeproj`.
2. In the Binnacle target, open Signing & Capabilities. Choose your Team and change the bundle identifier from `com.example.binnacle` to your own.
3. Run it on an iPhone.

The simulator has no compass. There the needle follows your GPS course, which only changes while a walk is simulated (Features → Location → City Walk).

### Demo mode

The shared scheme has two launch arguments, both switched off. Open Product → Scheme → Edit Scheme → Run → Arguments.

- Tick `-demo` to run on five invented pubs around Leith. The heading sways gently and there's a 15-entry logbook to look at. Demo mode skips onboarding and leaves your real logbook alone.
- Add `-screen logbook`, `-screen settings`, `-screen award`, `-screen arrival` or `-screen onboarding` to open that screen at launch.
- Add `-sky day` or `-sky dusk` to light the demo compass by the noon sun or the afterglow instead of the moon, and `-tour` to have it knocked and retargeted on a timer.
- `-needle north` and `-passage road` set the board's switches for a launch (the demo counts the passenger order as accepted), `-routes off` shows the straight-line estimates used when no route is to hand, and `-screen switches|passenger|terms` opens the board, the passenger order or the draft terms.
- `-survey sounding` or `-survey again` holds the demo's survey at 3 of 7: before the first bearing, or with a pub on the plate.
- `-screen promotion` shows the current rank's promotion, `-screen keepsake` (with `-format post` for the 4:5 card) the keepsake sheet for the last pin earned, and `-screen specimens` every pin, the seal and the insignia. `-export-cards` empties `Library/Caches/Cards/` and writes the share cards there as PNGs, with the cards CI uses to check that long names fit and a pair of compass cards that shows whether the compass's shaders draw in an exported image.
- `-art code` draws every pin, insignia, seal and paper in code, as before the generated set (`design/art/`), to compare with the same screen without it; `-screen art-probe` opens the probe CI reads to check how the generated pieces' shader receives its colour and normal maps.
- The app is set in the owner's Suffix Serif, with the compass card and the plate's and board's live figures in Charter, the bezel's face (`docs/type.md`). `-type now` shows the system's type it had before, which is also what a build without the licensed fonts shows: Suffix Serif is only in builds that carry them (CI's, with the `BINNACLE_FONTS_KEY` secret; `fonts/README.md`). `-type a`, `-type b` or `-type c` sets the type study's three pairings (Charter throughout; Charter with Gill Sans caps; Georgia with Charter caps). CI shoots the compass, Settings, the board and the logbook in `now` beside the plain shots when the build has the licensed fonts (without them the plain shots are already the system's type).
- `-accuracy reduced` shows the compass as with Precise Location off: the status line offers Turn on Precise Location.
- `-screen icon`, with `-icon whole`, `card` or `close`, shows the compass alone on the wool, new and still, for CI to shoot the app icon from (`icon-whole`, `icon-card` and `icon-close`, each also cropped to a 1024 px square).
- `-screen rendezvous` opens the Rendezvous sheet for the demo's first pub, and `-screen widgets`, with `-widgets home`, `lock` or `tinted`, shows the Almanac widget's faces at fixed moments in Leith.
- `-harbour demo` or `-harbour riding` runs the demo harbour, as Settings' Demo harbour switch gives it: invented crew and counts, sending nothing, and `riding` at anchor with the riding light up. `-screen harbour`, `harbour-you`, `harbour-join`, `bring-aboard` or `riding-light` opens its sheet, the sheet at You, the join card, bring aboard over the sheet, or the phone laid face up for the stand view. The sheet and bring aboard need `-harbour`, the stand view needs `-harbour riding`, and the join card shows only before joining, so without `-harbour`.

The full list, kept current, is the comment on `LaunchOptions` in `Binnacle/Model/Support.swift`.

## Where the pubs come from

On the first fix the compass surveys the pubs around you, out to 10 km from where you opened it, and works from that chart all evening. It doesn't download the 10 km. Each search covers one square of a grid that's finer near you, and only the squares the needle needs are searched: the ground underfoot, so an arrival can be logged; enough round you that no better pub can be missed; and, with Apple Maps, half a kilometre more, though never with a survey's last 10 requests, which are kept for the ground underfoot and the pick. In the countryside one search can chart the whole disc. Standing still asks for nothing once that's charted.

It surveys again when what the needle needs reaches the edge of the charted waters, at 06:00, after four hours, when a survey's allowance is spent and, once its last search is back, the ground under you still isn't charted (carrying the old pubs, within the minute's limit and Google's night's), when Settings changes the source, and when you tap Settings → Charts → Survey again (once a minute at most, and not before there's a position or once Google's allowance for the night is spent; the row says why). A new chart carries the old one's pubs only until it stands firm round you, so the plate never goes blank and nothing from an older survey is kept past that, unless the new one can't be sounded at all (offline), when the older survey stays in use and Settings says so. A new Google key keeps the chart and its pubs and drops any search still out with the old key; a search that's due then doesn't wait out an earlier failure. If Google turns a key away, the compass says so at each try, even with pubs on the plate. The compass surveys, picks and logs only from a fix taken since the screen came back, not from where the app was last used: a fix more than 10 seconds old when it arrives is ignored, since Core Location often hands over a cached one first. With Precise Location off, approximate fixes come only a few times an hour, so any is taken to survey and pick from, however old; logging still needs a fresh one, within 60 m and certain to 65 m, which an approximate fix shouldn't be able to give. Opened more than 1 km from where it was last used, or after more than 30 minutes away, the needle takes a fresh pick; otherwise it keeps its pub. Opening it for a moment, too briefly for a position, doesn't restart the 30 minutes. The chart is held in memory only, never written to the phone, so a relaunch surveys afresh. Settings reads it out: "Surveyed 21:12 · 5.4 sea miles round you · 5 pubs."

A first bearing waits at most 6 seconds for the chart to stand firm. If it's taken before then (a slow connection, or Google's ten requests a minute), the survey goes on sounding round you, and once the chart stands the needle moves, once, if that turned up a better pub. A failed search is tried again after 30 seconds, then 1, 2, 4 and 5 minutes, and every 5 minutes after that until one comes back; searches that fail together count as one try. A throttled search waits 1 minute, doubling to 10, and searches throttled together count as one. A failed Apple search (a throttled one included), or a Google one that never reached Google (no signal), isn't counted against the allowance; Google's other failures are, since whether Google bills them isn't known.

Apple Maps is the default. Each square is searched for "pub", then "bar" if "pub" found fewer than 10. A square where "bar" wasn't asked isn't taken as proof that a bar carried from the last chart has gone. It costs nothing and needs no key, and it returns no ratings or opening hours, so the compass simply points to the nearest one. Apple doesn't say how many results a search returns, so an answer counts as full, and its square is split, when it's as long as the longest seen so far (at least 10).

Google Places is optional and adds ratings, review counts and opening hours. With it, the compass skips pubs that are closed or will shut before you get there. It also prefers a well-regarded pub (4.2 or better from at least 40 reviews) over the nearest one when the walk is only a little longer.

To use Google Places:

1. In Google Cloud, enable Places API (New) and create an API key.
2. Restrict the key. Under application restrictions choose iOS apps and add your bundle identifier. Under API restrictions choose Places API (New). The app sends the `X-Ios-Bundle-Identifier` header, so the restriction holds.
3. In the app, go to Settings → Charts, choose Google Places and paste the key. It's stored in the Keychain.

Google bills per request. With ratings and opening hours, Nearby Search is billed at its Enterprise rate: 1,000 free a month, then $35 per 1,000 at list price (read 11 December 2026). In a modelled city centre a first bearing takes about 7 requests, or about 20 late at night with few pubs open. A survey stops at 40 requests and a night at 120, $4.20 at list price; the night's count is kept in memory for each source, so switching the source in Settings and back doesn't start it again, but a relaunch does. If Google ever turns the "pub" type away and "bar" answers, the app asks for bars from the start for the rest of the run, so that only costs one extra request. Settings shows what the last survey asked. Pasting a key into Settings suits development only. For release, the planned design keeps the key only in Cloudflare, as the harbour Worker's secret `GOOGLE_PLACES_KEY`, with the phone asking the Worker (`docs/google.md`, Claude's lean): Google advises against a key inside an app.

## The board

Pull up the lip under the compass, or tap it, for two switches. **Needle**: the pint points at the chosen pub; N turns Binnacle into a plain compass, its pointer on true north and the plate reading the heading. Arrivals still log exactly as before. **Passage**: the boots rank pubs by walking time; the ship, for passengers only, ranks them by time on the road, after a one-time confirmation: "You're the passenger. Whoever drives doesn't drink." The needle always shows the straight-line bearing. Times come from Apple Maps for the four nearest pubs, cached and rate-limited, and from straight-line estimates (×1.25 at 80 m a minute on foot, ×1.4 at 300 m a minute by road) when offline, throttled, or once the search goes to Google Places (chosen in Settings with a key; chosen without one, the search and its routes stay with Apple Maps). The ship goes back to on foot at 06:00. Settings → Terms and disclaimers holds the draft terms.

## Direction and defaults

The owner sets the direction, and `CLAUDE.md` has it in his words. Binnacle is a fun, quirky, tasteful app that complements going out and the social side, and it doesn't encourage day drinking or excessive drinking. "We don't allow or condone drinking and driving": the ship is for friend groups and passengers, with terms and disclaimers. Social features, badges, achievements and sharing are wanted, tasteful and opt-in.

The rest are choices Claude made along the way. They're defaults, not rules, and the owner can change or drop any of them. Some core tests check them, and a test changes with its default:

- It counts places, never drinks.
- Only evening visits count toward rank and pins, from 17:00 to 05:59 local time. Daytime visits go in the log but don't count.
- Only the first two pubs of a night count.
- Logging needs a GPS fix within 60 m of the pub, taken since the compass was opened, and each pub can be logged once a night.
- There are no streaks, no daily goals and no notifications.
- The first launch asks you to confirm you're of legal drinking age.
- The ship is for passengers. Nothing in Binnacle gives driving directions or says to drive, and the ship never widens the search.
- The survey is the same on foot and by road, offers nothing farther than 12 km away, and never runs in the background.

The thresholds live in `ServiceRules` in `BinnacleCore/Sources/BinnacleCore/Logbook.swift`.

## Ranks and pins

Rank follows the number of different pubs you've logged, from Landsman at none to Admiral at 200. There are 12 pins. Four are visible from the start, and the other eight stay sealed under wax until earned. Home port is the first pub that counted.

| Pin | Earned by |
|---|---|
| First Watch | A first pub in the log |
| Charted Waters | Pubs in five different towns (the map's town for each entry, or its district or county where it names no town; an entry with neither doesn't count) |
| Old Hand | Five years since the first entry: a counted entry on or after the fifth anniversary of the first counted entry's night (a first night of 29 February falls due on 1 March) |
| Shore Leave | A pub 50 km or more from home port |
| Overland (sealed) | Setting off on foot, with the needle on the pub, for a pub 3 km or more away, and logging it |
| Boxing the Compass (sealed) | Pubs to the north, east, south and west of home port, each at least 1 km out |
| All Weathers (sealed) | A pub in each season (flipped for the southern hemisphere) |
| Courtesy Flag (sealed) | Pubs in two countries |
| Northern Waters (sealed) | A pub in Scotland |
| Scapa Flow (sealed) | A pub in Orkney |
| Sixty North (sealed) | A pub at 60° N or beyond |
| Arctic Circle (sealed) | A pub inside the Arctic Circle |

Each promotion comes with a paper: a Certificate of Service for the ratings, a Warrant for the boatswain, a Commission for officers, each made out to "the keeper of this compass, having kept a true log", with no count of pubs. The logbook shows the rank and its paper, with no countdown to the next. It appears after the log that earns it, and afterwards from the rank insignia in the logbook. Only promotions are milestones; nothing counts nights, drinks or a streak.

Pins are champlevé enamel on gilt brass with the emblem struck in relief, lit by the same light as the compass. Pins not yet earned show as their empty place; sealed orders stay under wax. Any earned pin, the current paper and the service record can be shared as a Story (1080 × 1920) or a Post (1080 × 1350) through the share sheet: WhatsApp, Messages, Instagram, Save Image and the rest. A card never shows home port, a date or time of a night, a precise place, or any entry from the log. A pin's citation may name a region (Scapa Flow's reads "A pub in Orkney, where the fleet once lay."), and the service record shows how many countries and pins, never how many pubs. A pin's card names its pub only if you switch Name the pub on. The service record shows the year the compass was commissioned and nothing more precise.

The compass card is drawn in code as a stand-in. The pins (all but Scapa Flow, which is held and drawn in code), the rank insignia's bases, the seal and the paper are the generated set in `design/art/`, which the owner asked for on 17 December: each is relit by the room light from its own normal map, so it takes the same sky as the compass, and the code-drawn pieces stay as the fallback (`-art code` shows them). Whether to commission a human engraver or illustrator for the compass card, pins and icon is his call. The engraver's brief is `docs/engraver-brief.md`.

## Project layout

```
Binnacle/               the app
  BinnacleApp.swift
  Design/               theme, compass, pins and insignia, all drawn in code; Metal glass and brass
  Model/                app state, location and heading, pub sources, route times, demo data
  Harbour/              the harbour's client, keys and Keychain, crew, invite codes and scanner, demo harbour
  Screens/              compass, switchboard, logbook, award and promotion paper, settings, terms, onboarding, share cards and the keepsake sheet, specimens, the harbour sheet, join card, bring aboard and Settings → Harbour
  Assets.xcassets       app icon, accent and launch colours
  PrivacyInfo.xcprivacy
BinnacleWidgets/        the widget extension: the Almanac widget and the Take a Bearing control
Shared/                 compiled into the app and the extension: palette, fonts, the Almanac's faces, the control's intent
BinnacleCore/           platform-free Swift package: the rules, with tests
BinnacleUITests/        UI tests: every screen in demo mode, Apple's accessibility audit, the launch time
Support/Info.plist      launch screen, the binnacle:// link and the Precise Location purpose (NSLocationTemporaryUsageDescriptionDictionary, which build settings can't set); the rest of Info.plist comes from build settings
Support/Widgets-Info.plist  the widget extension's point and its location key
design/                 canvas mock-up of the look, used to render the icon and previews,
                        the instrument's browser preview, and the keepsakes' mock-up
                        (keepsakes.html, with the emblems' geometry in emblems.js)
design/art/             the generated pins, insignia bases, seal and paper, with normal maps and the tools that put them in the app
design/art-tests/       the art test rounds; design/art-prompts.md, their prompts
fonts/                  the owner's Suffix Serif, encrypted; CI decrypts it with the BINNACLE_FONTS_KEY secret
docs/plan.md            where things stand, and the plan from first build to TestFlight
docs/log.md             what each CI run built and showed, dated
docs/review.md          what a review looks for before a change goes to CI
docs/instrument.md      how the compass moves and how it's lit
docs/metal-spec.md      the turned brass: model, shaders, checks
docs/engraver-brief.md  what the engraver is asked for: the card, the pins' emblems, the marks
docs/social.md          the harbour: seeing who's heading to a pub or at anchor there (the build spec)
docs/harbour-api.md     the harbour's API between the app and the server
docs/type.md            Suffix Serif: every option in the family, and a suggested role map
docs/cards.md           the share cards: the design as built, the critique it answered, and the open choices
docs/type/              what the foundry publishes (its licences included), the family's inventory, and the specimen sheets and their notes
docs/decisions.md       the owner's own calls, newest first
server/                 the harbour's Cloudflare Worker and its tests (node --test), not deployed
scripts/screenshots.sh  demo-mode screenshots of every screen on one simulator
scripts/check.sh        the Linux checks: core tests, server tests, the app's type-check
tools/typecheck/        the type-check and its stand-ins for Apple's frameworks
.github/workflows/      CI: the macOS build (core tests, app build, demo screenshots and video) and the Linux checks
.claude/                Claude Code's project settings (a deny list) and the ci-run skill
```

Run the core tests on macOS or Linux with `swift test --package-path BinnacleCore`, or every Linux check with `scripts/check.sh`.

`design/mock.html` is a canvas copy of the compass and pins, made to judge the look without a Mac. `node design/render.js` regenerates the app icon and the two preview images. It needs Node and Playwright. `design/instrument.html` is the live instrument in the browser: the app's physics and sky, and the same brass shader as `Binnacle/Design/Brass.metal`. Open it in a browser with WebGL. `design/keepsakes.html` draws the pins, the paper, the cards and the keepsake sheet from the same emblem geometry as the app (`design/emblems.js`); its fonts are stand-ins for Apple's.

## Before the App Store

- **Name.** Check that "Binnacle" is free on the App Store and as a trademark before you commit to it.
- **Age rating.** Answer the alcohol questions in the age rating questionnaire honestly and expect a higher rating. Guideline 1.4.3 rejects apps that encourage excessive drinking. The owner's direction (nothing that encourages day drinking or excessive drinking, no drinking and driving) is the answer, and the defaults that carry it (places counted, never drinks; evenings only; two pubs a night; no streaks) are worth spelling out in the review notes.
- **Guideline 1.4.3 notes on the ship.** Spell out the passenger framing: the one-time passenger order, the standing line under the switches, no directions, no wider search, the nightly reset to on foot, and the terms.
- **Terms and disclaimers.** The app ships a marked draft (`Terms.isDraft`). The final text comes from the owner and a lawyer, and phase 7 adds a release check that fails while the draft stands.
- **Privacy label.** The logbook never leaves the phone. Every search sends your location to Apple, and to Google as well if Google Places is on. For Apple Maps users only, the board's route times send it to Apple as well. Read Apple's current guidance on what counts as collection before filling in the label. I haven't confirmed how Apple treats searches that go through MapKit.
- **Privacy manifest.** `PrivacyInfo.xcprivacy` declares no tracking and gives the UserDefaults reason CA92.1.
- **Photo library.** `NSPhotoLibraryAddUsageDescription` is set, for Save Image.
- **Instagram Stories button.** Not built: it needs a Meta App ID. The share sheet offers Instagram meanwhile.
- **Attribution.** Google asks for its logo, or the text "Google Maps", wherever its data shows, and Apple's Maps terms (DPLA Attachment 6, 2.4) ask that Apple Maps data be shown with the corresponding map. The plate shows neither. Decide before release.
- **Icon.** The icon is CI's `icon-card-square` shot of the app's own compass card, from run 50168846419 (Claude's reading of the owner's 17 December "We can use the compass card", `docs/decisions.md`); a commissioned icon stays his option.
- **Screenshots.** The CI run takes them in demo mode, with the status bar clock matching the demo's light (21:41 at night).

## If the project won't open

1. In Xcode, make a new iOS App project named Binnacle with SwiftUI and Swift.
2. Delete its generated App and ContentView files.
3. Drag the `Binnacle/` folder into the project.
4. Add `BinnacleCore` as a local package (File → Add Package Dependencies → Add Local).
5. Set these build settings:
   - Deployment target iOS 26.0
   - iPhone only, portrait
   - `INFOPLIST_FILE = Support/Info.plist`
   - `INFOPLIST_KEY_UIUserInterfaceStyle = Dark`
   - `INFOPLIST_KEY_NSLocationWhenInUseUsageDescription`, with the text copied from `project.pbxproj`
