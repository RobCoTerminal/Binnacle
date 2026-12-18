# Plan: from first build to TestFlight

The app builds, and the core rules are tested. This plan covers the rest, in order. No local Xcode is used: every app build, test run and simulator screenshot runs in CI on GitHub's macOS runners (see "Building without Xcode" in `CLAUDE.md`). The owner tests on the phone through TestFlight.

## Where things stand

Updated 18 December 2026. Read this first, and update it before ending a session. What was built, reviewed and seen in each CI run is in `docs/log.md`; the code-level detail is in the commit messages.

- **Repo.** https://github.com/RobCoTerminal/Binnacle is public, and stays public by the owner's choice (free CI minutes; `docs/decisions.md`), and `main` is the only branch. More than one Claude session has pushed to it, so always fetch before you push.
- **Last good build.** CI run 50196529024 (commit `85b6bac`: the generated art in the app, stage 1, with the icon and the oblong face's last line) passed on its first attempt in 53 minutes. It settled how the art reaches the shader and showed the three faults stage 2 fixes: the enamel milky under a high light, Increase Contrast's walls too weak to see, and Scapa Flow's code-drawn gilt lighter and yellower than the set (`docs/log.md`, 18 December, "Seen in run 50196529024"). The Linux job's first run, 50196529122, passed in 2 minutes.
- **In CI now.** Nothing. The UI tests (item 4) are committed under `[skip ci]` and go out with art stage 2 and the share cards in one run.
- **Tests.** The core's 392 tests pass on Linux (371 of them have passed in CI; the 21 new ones, the share cards' layout and art stage 2's, go with the next run). The server's 174 pass with `node --test`. The app type-checks on Linux against stand-ins for Apple's frameworks (`scripts/check.sh`); only CI builds it for real.
- **Not yet on a phone.** Nothing has run on a real iPhone. Phase 6 lists what the phone has to check.
- **Next, in order.** Batch the work into as few CI runs as it allows, since each takes about an hour. Nothing is deployed until the owner has the domain and says so.
  1. The generated art in the app (`design/art/`), "perfectly blended with the full system" (the owner's 17 December answers, `docs/decisions.md`). Stage 1 is in the app and was seen in run 50196529024 (`docs/log.md`, 18 December; `design/art/README.md`, "Into the app"): the pins but Scapa Flow, the two insignia bases, the seal and the paper drawn as approved and relit by the room light, exactly as approved on cards, with the code-drawn pieces kept as the fallback. How it goes in is Claude's (its defaults are under "Open to the owner"). Stage 2, for the three faults that run showed, is built and was reviewed twice on 18 December (`docs/log.md`, "the generated art, stage 2"): the enamel's highlight sharpened (exponent 48 to 384) so a high light makes a soft spot, not a veil; Increase Contrast as a dark line where enamel meets metal, read from the enamel's weight; Scapa Flow's code-drawn gilt graded to the set's; and, from the review, Boxing the Compass's mask fixed in `catalog.py` so its gilt highlights no longer pass for enamel. It goes to CI with item 2. Next is what that run shows, against the log's "Expected"; then stage 3, the owner's calls listed under "Open to the owner".
  2. The share cards to the highest standard of graphic design, "so people would be proud and happy to share them". Rebuilt on 18 December from a design study and an independent critique, then reviewed twice (`docs/cards.md` has the design as built, the critique's items and the open choices; `docs/log.md`, "the share cards, rebuilt"). They go to CI with item 1, with a new step that checks every exported card's size and count, the cards also drawn with `-art code`, and a pair of compass cards that shows whether the compass's Metal shaders draw in an exported image. Next is what that run shows, the first time `ImageRenderer` draws the new cards: the blends and grain, Suffix measured through CoreText, Google's logo from its SVG, and the compass probe.
  3. The app's charts client for Google as the main source, once the owner has answered the questions below. The Worker's side is written and tested, not deployed (commit `126d9a9`; `docs/google.md`, `docs/harbour-api.md`, "Charts").
  4. Phase 4's UI tests, ahead of their phase, for Apple's accessibility audit in CI. Text overflowing at the largest sizes came back over five rounds of shots (runs 48955551347 to 49659772876), and the audit makes it pass or fail. Built and reviewed on 18 December, committed under `[skip ci]`, and going to their first CI run with items 1 and 2 (`docs/log.md`, 18 December, "UI tests and the accessibility audit, wired in"); they report without failing the run until they've been green once (Claude's default). Next is what that run shows: whether the test runner needs signing, the audit's real issues against the ones let through, and the minutes the tests add.
  5. The harbour's H5 (`docs/social.md`, "Build order"): App Attest, which needs the Developer Program's team and bundle IDs; Apple's Declared Age Range, left for H5 by Claude's default, which the owner can change; reports, tuning, safety drills on two or three phones, the App Store answers and a friends-only TestFlight.
- **Waiting on the owner.** These block something.
  - a bundle identifier (the App Store name is his: "Binnacle Compass", subtitle "True bearing to the pub", `docs/decisions.md`), once his Developer Program membership is through; check "Binnacle Compass" is free on the App Store and as a trademark;
  - Apple Developer Program membership, needed for TestFlight: "I am sorting it out" (17 December);
  - the domain, which he is buying on Cloudflare (17 December), and his go-ahead to deploy the harbour's server on it;
  - **Google as the main source** (`docs/google.md`): whether its cost is right for him (about $70–280 a month at 100 active users, $1,085–3,365 per 1,000, at list price and six nights a month each, with a hard cap per phone); whether Apple comes off the plate in release builds (Claude's lean; Apple's licence bars its map data without an Apple map, which today's plate already does); a Google Cloud project with billing, two APIs, a restricted key, daily caps and budget alerts, its key pasted into Cloudflare as a secret; and whether the billing address is in the EEA, where stricter terms apply;
  - **Scapa Flow's pin** stays held (its reference import wasn't approved), drawn in code in the app until he says how it's made.
  - **Final terms and disclaimer text.** The app ships a marked draft (`Terms.isDraft`), in Settings → Terms and disclaimers and linked from the passenger order. The final text comes from the owner and a lawyer: "We will refine the final terms and disclaimer before publishing" (17 December). Also decide whether accepting at the first throw of the ship is enough, or the terms are wanted at first launch too. Raising `Terms.version` shows the order again. The phase 7 release check fails while the draft stands.
  - **An Instagram Stories button**: kept open until he brings a Meta App ID ("Keep it open, I will bring it", 17 December); then it's built and tested on the phone. The share sheet offers Instagram meanwhile.
  - **Attribution and Apple's map rule** (see the README's "Before the App Store").
- **Open to the owner, blocking nothing.** Claude's defaults and his smaller calls are under "Open to the owner" below.

## Open to the owner

Claude's defaults, which he can change at any time, and smaller calls that are his. None of them holds up work.

- **Overland counts walks only**: on foot, with the needle on the pub. This build says yes.
- **The ship resets each night at 06:00**: this build says yes.
- **The DRAFT label's colour**: the switchboard spec asks for signal red (`#B23B2E`), which is about 2.9:1 on the navy (`#111C2E`), under the 4.5:1 small text needs. This build sets the word in `Palette.signalText` (`#E06A5B`, about 5.2:1); marks and the card keep signal red.
- **The lip's height**: the spec (section 9) lets it grow to 56 pt at large text sizes. This build keeps it 44 pt at every size: its words are caps labels, which stop growing at AX1 and fit, and any more would come out of the dial, which is limited by height at those sizes.
- **The open board's height**: the spec has it 266 pt at the default size. This build's is 252 pt, so on the SE it stops short of the status line, which stays in sight and readable by VoiceOver while the board is open, where the spec expected the board to cover it.
- **A first bearing taken in north mode**: with the needle on north, the first pub is chosen as soon as the chart stands firm round you (at most 6 s), from the figures to hand (no routes are asked for on north), and when the needle goes back to the pub the routes that come in don't move it: it keeps that pub until a retake, a throw of the passage, or it drops out. This build leaves it so; picking again with routes would move the needle by itself a moment after the throw.
- **Google charts' life in memory**: this build keeps a chart, Google's included, for up to 4 hours (`Survey.maxAge`). The next chart carries the last one's pubs only until it stands firm round you (normally within a minute), then lets them go, all but the needle's own pub, which goes once its ground is charted or the needle leaves it. The exception is a new chart that can't be sounded at all (offline, or Google's allowance spent): then the last survey stays in use, and says so ("Charts out of reach. Using the 21:12 survey."), until a sounding comes back or 06:00. Google's terms forbid caching beyond coordinates (30 days) and place IDs; whether a chart held in memory for an evening is a cache isn't defined. The cautious choice is 30 minutes for Google, about four times the requests in a central evening.
- **Google's budget**: 40 requests a survey, 10 a minute, 120 a night ($4.20 at list price). In a modelled city centre late at night a first bearing takes about 20; with nothing open, a survey spends its 40. The ten a minute means those 20 can't all go before the first bearing's 6 s: it's taken after 10, from a partial chart (in the model, a pub 617 m off where the nearest open one is 459 m), the rest are sounded when the minute comes round, and the needle moves once to the better pub. Raising the minute's limit to 20 would let those 20 go before the first bearing, at no extra cost in requests, though only if they come back within the 6 s, one at a time (how long a request takes is unmeasured). A long walk through a dense centre can spend a chart's 40 before it's surveyed again (a run of the model on an invented city spent them in the first 6.5 km); then, once the last search is back, a new chart, carrying the old pubs, is begun if the ground underfoot still isn't charted, within the minute's 10 and the night's 120. The night's count is kept in memory only, so a relaunch starts it again.
- **The widgets' defaults** (Claude's, his to change): the word "Lamp lit" for civil dusk ("Dusk" is the plain one-word option); flat navy in light and dark appearance (an ivory light page is the option); no Ship's Bell face (the core is written: `ShipsBell.swift`); no Smart Stack relevance; the control's symbol is the system's `location.north.circle` until a custom one is drawn; the type in the widgets is set at fixed sizes, so it doesn't follow the text size setting; making the faces follow it, within the tiles' fixed room, is open. CarPlay shows the small widget on a CarPlay Dashboard; it reads only the sky, but a drinking app on a car's screen is his call.
- **The generated art in the app** (`design/art/README.md`, "Into the app"). Claude's defaults, his to change: every light turned 26° about the pieces' face, so the approved look is kept exactly and each light keeps its height, with the highlights a steady 26° clockwise of the room's light, rather than the masters re-baked to the studio light; a generated piece never lit brighter than approved (the tint held at 1 or below); Increase Contrast as a dark line where a piece's enamel meets its metal, at 0.7 (`KeepsakeArt.contrastWalls`; the alternative: the code-drawn pins under Increase Contrast); the enamel's highlight exponent 384 (stage 1: 48), so a light from high above makes a soft spot of gloss, not an even veil; the code-drawn gilt (Scapa Flow and the fallback pins) graded × (0.774, 0.717, 0.782) in linear light, its dark ends kept, to sit with the set; Boxing the Compass's enamel outside its field's outline classed as gilt (`FIELD_ONLY` in `catalog.py`; Arctic Circle has the same fault, smaller, and is left as it is for now); the studs in the generated gilt, #E0D8B0 to #A08158 to #55442D; the size classes and lossless images; the paper cropped from 3:4 to 330:430, its painted light flattened and its middle band tiled; the rose seal, Claude's lean, which he left as it was on 17 December; the code-drawn fallback seal keeping the binnacle; the ribbons, the pin's back and the empty places code-drawn; the cloison line kept on the code-drawn pins for now; `-art code` and the probe for the demo only. His calls, for after the shots (stage 3): re-baking the masters to the studio light, which takes the 26° away and moves the approved look (ΔE 2.7–3.7 on the gilt pieces, 7.6 on the seal); Scapa Flow, as a generated piece or the hybrid (Overland's generated lozenge graded to saltire blue, with the Old Man of Hoy drawn in code), generated art in a held pin; the code-drawn seal's device (`keepsakes.html`, `emblems.js`, `PinEmblems.swift` and `engraver-brief.md` change with it); dropping the cloison from the code-drawn pins, for cohesion with the set (with `keepsakes.html`, `render-refs.js`, `Relief.Pin.cloison` and `docs/instrument.md`'s Heights table); a woven texture for the ribbons; lossy images for the pieces.
- **The share cards** (`docs/cards.md`, "Open to the owner", has the full list). Claude's defaults, his to change: the refined Admiralty sheet with no frame; the paper at the stock's own colour, #EAE2D0, so the promotion is the brightest card; the pin at most 228 pt on a Story (the art's largest file drawn 1:1); Google's logo directly under the Google lines it credits, which costs the hero 31 pt; under a long Google name the Rendezvous's compass shrinking to 84 pt before its bearing shortens; the Rendezvous with no serial and new brass; one title size, joining lines only for "and" and "&", and 12 pt as the smallest caps but on the post's paper (about 9.5 pt, the paper being drawn as an object); the ribbon, the record's insignia, "Promoted" and the paper's rope off the cards. His call once CI has drawn them: whether the cards' compass uses its Metal shaders (the probe pair shows whether it can), and more room between the pub line and the sign-off.
- **The harbour** (`docs/social.md`, the build spec, and `docs/harbour-api.md`): the owner's decisions are in, and H1 (the core rules), H2 (the server, not deployed) and H3 (the app's screens, commit `405ee86`, built in run 48955551347) are built and tested. Racing and buying rounds are dropped. "Nothing that invites people out" was Claude's, never his, and is withdrawn. His to decide, from the H1/H2 review: the sweep interval (every 10 or 30 minutes), keeping or changing the quiet-crew default (after 3 looks with no crew showing, one look per 10 minutes), the crew time-zone limit (crew in different zones see each other only while both clocks are past noon on the same date) or a pairing option, and a person to read the callsign and three-word lists for slang.
- **Changed by default, reversible**: a by-hand survey can move the needle (it ends in a fresh pick); so can a pick taken before the chart stood, once, when the chart stands and has turned up a better pub; the rank insignia on the paper (in the award sheet, the logbook and shared cards) shows the ranks still to come as small dark recesses, as the design has it, which is the nearest the award sheet comes to a count of pubs still to go (the alternative: only the earned studs on the paper and cards, the full ladder kept in the logbook); the empty line reads the charted radius ("Nothing open within 5.4 sea miles"), not "twelve kilometres"; Scapa Flow's citation no longer says "pint"; All Weathers is storm grey; Name the pub is off each time; no caption travels with a card; pins don't age; the service record shows the year only; Ordinary Seaman's paper follows First Watch on the first log; Settings' last section, "The logbook", reads out these defaults ("There are no streaks or notifications.") rather than calling them house rules.

## Known risks

- GPS inside pubs may be worse than the 65 m accuracy gate for logging.
- Apple Maps' text search for "pub" may find little where the local word differs.
- Apple publishes no result cap, order or rate limit for search. The survey judges a full answer from the longest it has seen and keeps to 24 requests a minute, "bar" included; both need a phone.
- Late at night with Google, few pubs open means more searches: about 20 for a first bearing in a modelled city centre, more than the 10 a minute allows, so the needle may move once about a minute after the first bearing.
- That Core Location's first fix after a start is often a cached one is documented behaviour, not seen here. Until a fresh fix comes, its 4 m filter is lifted, so a phone standing still in a pub should still get one; that needs checking on the phone.
- Approximate location (Precise Location off): any fix is now taken to survey and pick from, however old, since Apple updates an approximate location "at most a few times per hour" and puts it "usually within 1–20 kilometers" of where you are (the `kCLLocationAccuracyReduced` documentation). So with it off the needle points from a position that may be kilometres out, and the distances with it. Logging needs a fresh fix certain to 65 m, which an approximate one shouldn't be able to give, so arrivals can't be logged with it off. Since 17 December the app asks for Precise Location while in use, once a launch, and the status line offers Turn on Precise Location while it's off, its VoiceOver hint saying why (`docs/log.md`, 17 December). Check on the phone: the prompt and its words, what a decline leaves, and that a tap after a decline asks again or opens Settings.
- The rebuilt share cards haven't been drawn by `ImageRenderer` yet. If it doesn't draw the grain's soft-light blend, every card's ground turns grey, which the first shots would show; the fallback is a baked tile drawn normally (`docs/cards.md`). The old cards' serial below the Story's safe line is gone: the sign-off now has a fixed place, 113 pt clear of the foot.
- How long a Google or Apple request takes on a phone is unmeasured, so how often a first bearing's 6 s cuts even a normal city's 7 requests short is unknown. Whether Google bills 4xx and 5xx answers is unverified, so the survey counts them; only requests that never reached Google are given back. Whether `MKLocalSearch` stops when its task is cancelled is unverified.
- MapKit's limits on route requests are unpublished, so the routing budget (a burst of eight requests, then one more every 15 seconds, at most one batch every 30 seconds, backing off when throttled) is a guess.
- By road, the needle and the route can disagree: the needle shows the straight-line bearing, and the pub is chosen by time on the road. That's by design, and the demo shows it.
- A road mode in a pub app is a review and legal risk until the final terms are in.
- Nothing has run on a real iPhone yet. In particular, whether Core Motion's own heading matches the compass heading when the phone is tilted needs checking on a device, and so do the taps, the frame-rate steps and the battery cost of the display link.

## What's needed from the owner

- **Phases 1 to 5:** nothing for the parts that run in CI. Phase 3's Google step waits on his answers on Google ("Waiting on the owner"); its key then goes into Cloudflare as the Worker's secret `GOOGLE_PLACES_KEY`, never into GitHub, the app or a chat (`docs/google.md`). The checks these phases leave for the phone (VoiceOver, route requests, smoothness) wait for phase 6.
- **Phase 6, the phone:**
  - an Apple Developer Program membership;
  - an App Store Connect API key, added by the owner as GitHub Actions secrets in the repo settings. It's never pasted into a chat or committed.
  - With those in place, CI archives, signs and uploads to TestFlight, and the owner installs from the TestFlight app.
- **Phase 7:** the decisions listed under "Waiting on the owner" and "Open to the owner" above.

## Phase 1: first build

Goal: the app builds with zero errors and zero warnings, using the current Xcode.

**Status.** Done.

- Done: the CI build passes in Xcode 26.3 (iOS 26.2 SDK) with zero errors and no compiler warnings. The hand-written project file is accepted, so no rebuild of it was needed.
- Done: the strict-concurrency build (`SWIFT_STRICT_CONCURRENCY=complete`) was clean, with zero Swift warnings.
- Done: the app is in the Swift 6 language mode (`SWIFT_VERSION = 6.0`), so CI no longer runs a separate strict build. CI run 48700865761 built it cleanly, with no compiler warnings.

## Phase 2: look and feel in the Simulator

Goal: every screen matches the mock-up, on every iPhone size, at every text size.

**Status.** Started.

- The first CI screenshots (iPhone 17 Pro, default and accessibility extra-large text) matched the mock-up closely. System buttons took Liquid Glass cleanly.
- Fixed from those screenshots, and confirmed in run 48675098511: the distance unit hyphenating, large-text layouts (plate, logbook stats, pin grid, award screen), and the Settings headers.
- Fixed, and confirmed in run 48700865761: the compass screen's status line truncating at the accessibility extra-large size.
- Added to CI: a few screenshots on an iPhone SE and a Pro Max, and day and dusk light on the iPhone 17 Pro.

Remaining steps:

- **Sizes.** Done in run 48700865761: on the SE the compass fits with the bearing plate, and the Pro Max shots look right. The brass landed after that (commit `3b91c6d`, run 48739960583). Since then the SE's shots have been checked for the plate's sounding line (run 48857584109), the open board (run 48810390525) and the harbour (runs 48962458357 and 48966830391). Run 49521666926's SE and Pro Max shots were checked as a whole, with the brass, against the 17 Pro's, and each finding was checked again by an agent that hadn't made it. The Pro Max is right throughout: the dial is limited by width at 387 pt, and the extra height goes evenly above and below it. On the SE the layout holds (the dial is limited by height at 299 pt, 265 pt with the harbour row), but the bezel's engraving lost strokes: TRUE read TILE, and on the harbour dial the serial 0417 read 6417. The cause: once a device pixel passes 0.0033 R, `Brass.metal` fades the letters' cut walls out, and the wax floor alone drops the 2x mask's thinnest strokes. `docs/metal-spec.md` §8 expects the SE at 0.00334 with its walls nearly whole, but its dial is smaller than the spec assumed: about 0.0039, and 0.0044 on the harbour dial. The fix is in `CompassView.swift`, not the brass. Past that point the bezel takes the solid ink Increase Contrast already lays over the letters. The main compass on the 17 Pro and Pro Max, at 3x, keeps its cut letters at the default text size. Run 49536383643 shows every letter whole on the SE's two dials, and on the onboarding's smaller dial on the 17 Pro, whose BEARING had lost its N before. Also seen, not changed: on the SE the dial sits 7 pt under the header, its minimum spacing, where the 17 Pro has 47. Any more room there comes out of the dial.
- **The mock-up.** Done on 15 December, against run 49557536530's `compass-day` and `compass` shots on the 17 Pro, measured rather than eyeballed, and each finding checked again by an agent that hadn't made it. The card's drawing matches the reference: its three rings within 0.2% of their radii, the ticks' lengths and weights, the rose's arms and colours and the numerals' set and turns. Two faults on the plate were ours and are fixed: the small row's dot and the chevrons' place (`docs/log.md`, 15 December). What differs on purpose: the plate's four rows and the board's lip under it (11 December), the header's Liquid Glass and struck insignia, the lubber lit brass on course, the crystal darkening the card's outer band and laying the sun's or the moon's glint on it, the lamp's warm card at night, and the dial's size and place, which match. The card's lettering is New York, where the reference's browser drew Liberation Serif, so the letters run 7 to 8% taller and a little darker. Its face is the owner's call (`docs/type.md`, the card). New York's caps also sit 1.3 pt nearer the centre than the reference's, nearer the inner circle than the ring. The code places both at 0.775 R, and the browser's baseline set the reference's higher. Not changed: move them to 0.783 R if the owner wants them centred in their band. For the turned brass's own change (`Brass.metal`, `TurnedBrass.swift`): the shader pointer has no dark outline, where the reference's and the painted fallback's are stroked in deep brass, so by day its pale tip fades into the ivory near the 30.
- **Liquid Glass.** Let system chrome take it and keep our own surfaces opaque. Apple has said the opt-out flag is temporary, so don't build around it.
- **Accessibility settings.**
  - Dynamic Type: the screenshot script takes a text size. CI shoots the default and the accessibility extra-large size (AX3), and `harbour-compass` and `harbour-arrival` at AX5 (`screenshots/accessibility-xxxl`, since the 15 December change to the arrival room), not xxLarge or xxxLarge.
  - The app already reads the other four. Reduce Motion calms the instrument (the card critically damped, no rocking or parallax), the board's spring, the switches' throws and the award (the seal fades and the pin fades in without turning). Increase Contrast inks the bezel's letters, outlines the lubber mark, turns off the lens, thins the crystal's veil and strengthens the quiet marks on the switches, pins, insignia, board and harbour sheet. Reduce Transparency turns off the lens, thins the crystal's veil and deepens the shade behind the passenger order and the join card. Bold Text steps the type study's faces and Suffix Serif up a weight. Today's system fonts follow it on their own.
  - CI's "Accessibility settings screenshots" step (commit `25ed643`, fixed in `cb60fca`; first run 49440184602, where the app saw every setting, as it did again in 49521666926) sets each in turn: Increase Contrast through `xcrun simctl ui`, the other three by writing the simulator's accessibility preferences, under key names Apple doesn't document. With `-demo` the app logs which settings it saw, and the step saves that line as `seen.txt`. If a setting isn't taken, add a debug launch argument instead; it must reach the direct `UIAccessibility.isBoldTextEnabled` reads in `Theme.swift` as well as SwiftUI's environment. Reduce Motion's shots are stills, so how the award calms down is watched on the phone.
- **VoiceOver.**
  - Apple's `performAccessibilityAudit()` runs in the UI tests, wired in on 18 December and waiting on their first CI run (phase 4).
  - The compass reads as one element (`CompassDial`): "Pointing to The Ship's Lantern, 1.6 cables away, 4 minutes on foot. Straight ahead.", or with the needle on north, "Compass. Heading 23 degrees true, north-north-east. The Ship's Lantern bears 30 degrees." Double-tap retakes the bearing. Built; it still needs checking with VoiceOver on the phone.
  - Walking the screens with VoiceOver itself has to wait for the TestFlight build on the owner's phone.

## Phase 3: real places in the Simulator

Goal: the search finds sensible pubs in real cities, and arrival logging works on a simulated walk.

Add a CI step that launches the app without `-demo`, with location permission granted and a simulated position:

```sh
xcrun simctl privacy <udid> grant location com.example.binnacle
xcrun simctl location <udid> set 55.9533,-3.1883      # a city centre
xcrun simctl location <udid> start --speed=1.4 <lat,lon> <lat,lon> ...
```

- **Search quality.**
  - Screenshot the compass in several cities, including ones where the local word for pub isn't "pub", such as Dutch and Turkish cities.
  - Compare the text search ("pub", then "bar") with MapKit's category search (nightlife and brewery), which doesn't depend on language, and keep whichever finds better places.
  - Whether MapKit search answers from a CI runner hasn't been verified.
  - Read Apple's real result cap, and how often "bar" is asked, from the survey's debug log (`category: survey`). Compare the text search with the category search on the same squares before switching. Measure the time to a first bearing.
- **Simulated walks.** Walk toward a pub and check that:
  - the needle follows the GPS course (the Simulator has no compass);
  - the distance counts down;
  - Log arrival appears within 60 m, and not before a fresh fix when the app comes back from the background;
  - a second log at the same pub that night is refused;
  - a walk past the chart's edge surveys again and the plate never goes blank.
  - A UI test fits this better than screenshots.
- **Routes.** On the phone, check how many route requests a real walk makes, whether MapKit throttles them, and how the 2.5 s pick feels when the passage is thrown.
- **Google Places.** Google becomes the main source through the harbour's Worker, which holds the key as its secret `GOOGLE_PLACES_KEY` (`docs/google.md`). The Worker's routes are written and tested; the app's client waits on the owner's answers on Google. Today's build can still take a key pasted in Settings → Charts, kept in the Keychain, for development only (the README's "Where the pubs come from").

## Phase 4: tests

- **UI tests.** Built on 18 December, waiting on their first CI run (`docs/log.md`, 18 December).
  - `BinnacleUITests/` is a UI Testing Bundle target in `project.pbxproj`, a synchronized folder like the app's, and the scheme's test action runs it.
  - The tests open 22 screens in demo mode, every one but CI's probes, the cards and the widget gallery. On each, something VoiceOver reads proves it opened, a screenshot is kept, and Apple's audit runs: every audit iOS has at the default size, and the clipped-text audit at AX3 and AX5 on the six screens where overflow came back (`LargeTextTests`). The launch is timed. The issues let through are in `KnownIssues.swift`, each with its reason. The screens, sizes, waits and those issues are Claude's defaults.
  - CI runs them last, after the uploads (`scripts/ui-tests.sh`): `build-for-testing` into `build-tests/`, then `test-without-building` once per text size, and exports the screenshots, the audits' inventories and the launch time from the `.xcresult` bundles into the `ui-tests` artifact. Report-only until green once (Claude's default): dropping `continue-on-error` makes a failure fail the run.
  - After the first run: settle the signing (the step tries Xcode's own, then unsigned), check the per-screen times against the 240 s allowance and the demo's constant motion, and sort each failed audit issue into a fix or an entry in `KnownIssues.swift`.
- **Testable logic.** Move the logic in `AppModel` that can be tested into `BinnacleCore`, with tests:
  - the on-course hysteresis (on at 7°, off at 11°);
  - the cardinal detent (4° hysteresis);
  - the rule that keeps the target fixed until it drops out;
  - the survey's pick-waiting (first bearing, retake, by hand) and the second look once the chart stands after a pick cut short. The chart's own policy, letting go of carried pubs, and the budget's refunds and retry waits are already in the core.

## Phase 5: performance and battery

Goal: the needle stays smooth at 120 Hz on ProMotion phones, and the app costs nothing when it isn't on screen.

- **Smoothness.**
  - The card is drawn once, then turns and rocks. The bezel's engraving is drawn once, as the mask its shader reads. The brass (bezel, crown, pointer and lubber mark, `Brass.metal`) and the crystal and lens (`Materials.metal`) are shaded per pixel, and SwiftUI runs them again whenever the pose changes. The shadows and the floor's parallax follow the pose. At rest the pose is still, so nothing should redraw (`docs/metal-spec.md`, section 10). The brass's GPU time per frame (D3) needs a phone.
  - Profiling with Instruments needs Xcode, so it's off the table unless the owner changes that. Judge smoothness by feel on the TestFlight build. The UI tests' launch metric gives a launch-time number in CI.
- **Battery.** Location runs at best accuracy and heading only while the compass is on screen, and both stop in the background. Check that this still holds after every change to `LocationService` or `AppModel.start/stop`.
- **Network.** Standing still must not search. The survey sounds only what the needle needs: underfoot, the firm disc while a pick waits (and after one taken before the chart stood), and Apple's 500 m ring, within its budgets and never with a survey's last 10 requests. A failed search is tried again 30 s later, doubling to 5 minutes, and a throttle after 60 s, doubling to 10 minutes: one wait each time, never a timer, and searches that fail or are throttled together are one try. The minute's limit leaves room for the "bar" each Apple search out may still ask. A request that cost nothing (Apple's, or one that never reached Google) is given back to the allowance. `ChartTests` hold the rules; check the counts on the phone.

## Phase 6: on the owner's iPhone, through TestFlight

Goal: it feels right in the street at night.

- **The phone.** It needs iOS 26 or later, the app's minimum (an iPhone 11 or later, or an SE from its 2nd generation).
- **Release job in CI.**
  - Archive with automatic signing using the App Store Connect API key from GitHub secrets (`xcodebuild archive -allowProvisioningUpdates` with the `-authenticationKey…` options).
  - Then export and upload to TestFlight.
  - Run it only on demand (`workflow_dispatch`), never on every push.
  - Verify the exact flags against Apple's current documentation when you write it.
- **Checks on the phone (the owner does these):**
  - **Heading.** Outdoors, compare the needle with Apple's Compass app, using true north. The "Swing the compass" hint should appear when heading accuracy is poor.
  - **Haptics.** There's a detent tick at each cardinal point, a soft knock when you come on course, and a heavier one when a seal breaks or a paper's seal is pressed. Tune by feel.
  - **Keepsakes.** Share a Story card to Instagram (its share extension) and to WhatsApp, and Save Image to Photos: whether Instagram's Story option takes a file, and whether WhatsApp offers My Status, are unchecked. Check the logbook's lit pin grid scrolls smoothly, and the paper's 62 % floor reads at night. The generated pieces (`design/art/README.md`, "Into the app"): their highlights as the phone tilts, the reveal's turn and its first frame, the header's insignia under its Liquid Glass, the P3 screen, and whether the normal maps and `color` reach the shader as the simulator's probe showed.
  - **Logging indoors.** Logging is refused above 65 m accuracy. If that bites, accept the best fix from the two minutes before walking in.
  - **Night rules.** Walk to a real pub in the evening and log it.
  - **VoiceOver.** Walk every screen with VoiceOver on.
  - **Precise Location.** The prompt and its words, what a decline leaves, and that a tap on Turn on Precise Location after a decline asks again or opens Settings.
  - **Widgets.** The widgets in the gallery and placed, Clear and Tinted Home Screens, StandBy, Always On, the location permission reaching the widgets, the control in Control Center and on the Action button, and whether the fonts reach the extension from the app's bundle.
  - **Rendezvous.** Send one to WhatsApp and Messages, and open its map link on a phone without Binnacle: it should land on the right pub.
  - **The board and arrival.** Drags on both switches at the default size, where they sit in a scroll view that doesn't scroll; the pointer's swing to N, which the CI video can't show; the arrival spring's frame time while the Metal dial resizes (if it stutters, snap the size instead); letting the board down after arriving with it open; that the Large Content Viewer's long press doesn't steal taps.

## Phase 7: release

- **Identity.**
  - Name, bundle identifier and Team.
  - The App Store Connect record.
  - The age rating answers. Expect the higher band for alcohol references.
- **Privacy label.** The logbook never leaves the phone. Location goes to Apple as the centre of each search and the start of each route time (Apple Maps users only), and to Google as the centre of each search if Google Places is on. A chart's first search is centred exactly where you are. Once the harbour's server is deployed, a phone that has joined sends it the map squares of the pubs it's looking at (for their counts), its state and its sealed crew notes. The pub it's under way to or anchored at goes, as an Apple Place ID and its map square, only when Seen by includes the harbour (`docs/harbour-api.md`; `docs/social.md`, "Apple and the law").
- **Artwork.** The generated pins, insignia bases, seal and paper (`design/art/`), which the owner asked for on 17 December, are wired in: stage 1, seen in CI, then stage 2 for what its shots showed, then what the phone shows ("Next, in order", item 1). Scapa Flow's pin stays code-drawn until he says how it's made. Still to come: the compass card itself, generated or from a human engraver, as he decides (`docs/decisions.md`, "Art to the compass's standard"). The icon is done: the app's own compass card, in `AppIcon.png` since 17 December, Claude's reading of his "We can use the compass card" (`docs/decisions.md`, 17 December, "The icon").
- **Screenshots.** Take store screenshots in CI from demo mode, at the sizes App Store Connect asks for.
- **Review notes.** Explain the owner's direction (nothing that encourages day drinking or excessive drinking, no drinking and driving) and the defaults that carry it: only places are counted, only two pubs a night, evenings only, no streaks or notifications. That's the answer to guideline 1.4.3. Explain the ship's passenger framing as well: the one-time passenger order, the standing line, no directions, no wider search, the nightly reset and the terms. The survey never runs in the background or notifies, and the keepsakes are shared only on the user's tap. The harbour is opt-in, with its own consent that can be withdrawn and deletion in the app (Leave the harbour). Its answers for 5.1.1 and the age rating (user-generated content and shared location) are in `docs/social.md`, "Apple and the law".
- **The terms.** Swap in the final Terms and disclaimers and set `Terms.isDraft` to false. The release job fails while the draft stands:

  ```sh
  grep -q 'isDraft = true' BinnacleCore/Sources/BinnacleCore/Terms.swift && exit 1
  ```
- **Submit.** Submit the TestFlight build from phase 6 for review in App Store Connect.

## After version 1, in this order

1. **Apple Watch app.** The needle on your wrist while you walk is the strongest fit for the whole idea, and watchOS reports compass heading on watches that have one. It reuses `BinnacleCore` unchanged.
2. **Walking directions in Maps.** A long-press on the bearing plate hands the pub to Apple Maps. This is for when a river or a railway is between you and the pint. On foot only. The ship never hands off to directions. Built in part on 17 December: the plate's long press offers Open in Maps beside Send a Rendezvous.
3. **Action button and Siri.** An App Intent called "Take a bearing" opens the compass. On phones with an Action button, that makes the phone behave like a physical instrument. Built on 17 December as the Take a Bearing control (Control Center, the Lock Screen and the Action button).
4. **Live Activity while under way.** It would show the pub name and the distance on the Lock Screen and in the Dynamic Island. Live Activities can't update fast enough to show the needle there.
5. **Logbook backup.** The logbook is already included in iCloud device backups. Syncing it across devices can wait until someone asks.

Left out by default: notifications and streaks. These are Claude's choices, and the owner can change them. Widgets were left out the same way until the owner asked for the compass as a Lock Screen or home-screen piece (11 December); his 17 December answer set their look, and the Almanac widget and the Take a Bearing control are built.
