# Binnacle

A brass ship's compass for iPhone that points to the nearest well-regarded pub. You walk where the needle points and log the pub when you arrive. Rank and enamel pins come from the places you've been. Drinks are never counted.

Binnacle is a working name. The app is native SwiftUI for iOS 17 and later, iPhone only, with no third-party dependencies.

## Status

Read this first.

- `BinnacleCore` passes all 118 of its tests on Linux. It holds the geometry, pub ranking, logbook rules, rank, pins, Google Places decoding, the compass's physics, sky and the light its brass shaders read (`docs/instrument.md`), and the switchboard's rules: passages, route figures, the switches' detent and every line of its copy.
- The app builds in Xcode 26.3 against the iOS 26.2 SDK, in the Swift 6 language mode. That's checked on every push to `main` by `.github/workflows/build.yml`, which also takes demo-mode screenshots of every screen on an iPhone 17 Pro simulator (at the default and the accessibility extra-large text size, and in day and dusk light), a few on an iPhone SE and a Pro Max, and a 15-second demo video. They're in each run's `screenshots` and `video` artifacts.
- The last good CI run is 48816110929, on commit `370489d`, with no compiler warnings; run 48810390525 built the switchboard's review fixes (`b9379e5`). Run 48700865761 confirmed the SE and Pro Max layouts and the status line wrapping at the largest text size.
- The turned brass (bezel, crown, pointer and lubber mark, in `Binnacle/Design/Brass.metal`; see `docs/metal-spec.md`) builds and renders in CI: run 48739960583 compiled it with Apple's Metal compiler and no warnings. Of the spec's device checks, D2 and D4 are settled, D1 looks right but hasn't been measured, and D3 (GPU cost) needs a phone.
- The switchboard ([The board](#the-board)) built cleanly in Xcode 26.3 in run 48791325324, with its new shots: `switches`, `switches-north`, `passenger`, `terms`, `compass-north`, `compass-road` and `compass-estimates`. The fixes from reviewing those shots and the code (`docs/plan.md` lists them) built cleanly in run 48810390525; at the accessibility extra-large size the dial measures 243 pt in all three of `compass`, `switches` and `switches-north`, up from 188, and no longer resizes when a switch is thrown.
- It hasn't run on a real iPhone yet, so the compass heading, the motion physics, haptics and real-world logging are untested.
- `Binnacle.xcodeproj` was written by hand in the Xcode 16 format, and `xcodebuild` accepts it. If the Xcode app itself won't open it, see [If the project won't open](#if-the-project-wont-open).
- No local Xcode is used. App builds, tests and screenshots all run in CI, and the owner tests on the phone through TestFlight. `CLAUDE.md` has the working rules.
- `docs/plan.md` starts with where things stand, then sets out the remaining work, in order, up to TestFlight.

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

## Where the pubs come from

Apple Maps is the default. It searches for "pub", then "bar", costs nothing and needs no key. It returns no ratings or opening hours, so the compass simply points to the nearest one.

Google Places is optional and adds ratings, review counts and opening hours. With it, the compass skips pubs that are closed or will shut before you get there. It also prefers a well-regarded pub (4.2 or better from at least 40 reviews) over the nearest one when the walk is only a little longer.

To use Google Places:

1. In Google Cloud, enable Places API (New) and create an API key.
2. Restrict the key. Under application restrictions choose iOS apps and add your bundle identifier. Under API restrictions choose Places API (New). The app sends the `X-Ios-Bundle-Identifier` header, so the restriction holds.
3. In the app, go to Settings → Charts, choose Google Places and paste the key. It's stored in the Keychain.

Google bills per request, so check their current pricing. Pasting a key into Settings suits development only. Before release, decide whether to ship your own restricted key in the app or route searches through a small server of your own.

## The board

Pull up the lip under the compass, or tap it, for two switches. **Needle**: the pint points at the chosen pub; N turns Binnacle into a plain compass, its pointer on true north and the plate reading the heading. Arrivals still log exactly as before. **Passage**: the boots rank pubs by walking time; the ship, for passengers only, ranks them by time on the road, after a one-time confirmation: "You're the passenger. Whoever drives doesn't drink." The needle always shows the straight-line bearing. Times come from Apple Maps for the four nearest pubs, cached and rate-limited, and from straight-line estimates (×1.25 at 80 m a minute on foot, ×1.4 at 300 m a minute by road) when offline, throttled, or once the search goes to Google Places (chosen in Settings with a key; chosen without one, the search and its routes stay with Apple Maps). The ship goes back to on foot at 06:00. Settings → Terms and disclaimers holds the draft terms.

## House rules

These rules are part of the logic, and the core tests check them:

- It counts places, never drinks.
- Only evening visits count toward rank and pins, from 17:00 to 05:59 local time. Daytime visits go in the log but don't count.
- Only the first two pubs of a night count.
- Logging needs a GPS fix within 60 m of the pub, and each pub can be logged once a night.
- There are no streaks, no daily goals and no notifications.
- The first launch asks you to confirm you're of legal drinking age.
- The ship is for passengers. Nothing in Binnacle gives driving directions or says to drive, and the ship never widens the search.

The thresholds live in `ServiceRules` in `BinnacleCore/Sources/BinnacleCore/Logbook.swift`.

## Ranks and pins

Rank follows the number of different pubs you've logged, from Landsman at none to Admiral at 200. There are 12 pins. Four are visible from the start, and the other eight stay sealed under wax until earned. Home port is the first pub that counted.

| Pin | Earned by |
|---|---|
| First Watch | A first pub in the log |
| Charted Waters | 10 different pubs |
| Admiralty Chart | 50 different pubs |
| Shore Leave | A pub 50 km or more from home port |
| Long Haul (sealed) | Setting off on foot, with the needle on the pub, for a pub 3 km or more away, and logging it |
| Boxing the Compass (sealed) | Pubs to the north, east, south and west of home port, each at least 1 km out |
| All Weathers (sealed) | A pub in each season (flipped for the southern hemisphere) |
| Crossing the Line (sealed) | Pubs in two countries |
| Northern Waters (sealed) | A pub in Scotland |
| Scapa Flow (sealed) | A pub in Orkney |
| Sixty North (sealed) | A pub at 60° N or beyond |
| Blue Nose (sealed) | A pub inside the Arctic Circle |

The compass card, pins and rank insignia are drawn in code as stand-ins. The plan is to commission a human engraver or illustrator for the compass card and pins, then swap their artwork in.

## Project layout

```
Binnacle/               the app
  BinnacleApp.swift
  Design/               theme, compass, pins and insignia, all drawn in code; Metal glass and brass
  Model/                app state, location and heading, pub sources, route times, demo data
  Screens/              compass, switchboard, logbook, award, settings, terms, onboarding, share cards
  Assets.xcassets       app icon, accent and launch colours
  PrivacyInfo.xcprivacy
BinnacleCore/           platform-free Swift package: the rules, with tests
BinnacleUITests/        UI smoke tests and accessibility audit (wired in on first open)
Support/Info.plist      launch screen; the rest of Info.plist comes from build settings
design/                 canvas mock-up of the look, used to render the icon and previews,
                        and the instrument's browser preview
docs/plan.md            the plan from first build to TestFlight
docs/instrument.md      how the compass moves and how it's lit
docs/metal-spec.md      the turned brass: model, shaders, checks
scripts/screenshots.sh  demo-mode screenshots of every screen on one simulator
.github/workflows/      CI: core tests, app build, demo screenshots
```

Run the core tests on macOS or Linux with `swift test --package-path BinnacleCore`.

`design/mock.html` is a canvas copy of the compass and pins, made to judge the look without a Mac. `node design/render.js` regenerates the app icon and the two preview images. It needs Node and Playwright. `design/instrument.html` is the live instrument in the browser: the app's physics and sky, and the same brass shader as `Binnacle/Design/Brass.metal`. Open it in a browser with WebGL.

## Before the App Store

- **Name.** Check that "Binnacle" is free on the App Store and as a trademark before you commit to it.
- **Age rating.** Answer the alcohol questions in the age rating questionnaire honestly and expect a higher rating. Guideline 1.4.3 rejects apps that encourage excessive drinking. The house rules are the answer to that, and they're worth spelling out in the review notes.
- **Guideline 1.4.3 notes on the ship.** Spell out the passenger framing: the one-time passenger order, the standing line under the switches, no directions, no wider search, the nightly reset to on foot, and the terms.
- **Terms and disclaimers.** The app ships a marked draft (`Terms.isDraft`). The final text comes from the owner and a lawyer, and phase 7 adds a release check that fails while the draft stands.
- **Privacy label.** The logbook never leaves the phone. Every search sends your location to Apple, and to Google as well if Google Places is on. For Apple Maps users only, the board's route times send it to Apple as well. Read Apple's current guidance on what counts as collection before filling in the label. I haven't confirmed how Apple treats searches that go through MapKit.
- **Privacy manifest.** `PrivacyInfo.xcprivacy` declares no tracking and gives the UserDefaults reason CA92.1.
- **Icon.** The current icon is rendered from the mock-up. It's a placeholder until the commissioned artwork arrives.
- **Screenshots.** The CI run takes them in demo mode, with the status bar clock matching the demo's light (21:41 at night).

## If the project won't open

1. In Xcode, make a new iOS App project named Binnacle with SwiftUI and Swift.
2. Delete its generated App and ContentView files.
3. Drag the `Binnacle/` folder into the project.
4. Add `BinnacleCore` as a local package (File → Add Package Dependencies → Add Local).
5. Set these build settings:
   - Deployment target iOS 17.0
   - iPhone only, portrait
   - `INFOPLIST_FILE = Support/Info.plist`
   - `INFOPLIST_KEY_UIUserInterfaceStyle = Dark`
   - `INFOPLIST_KEY_NSLocationWhenInUseUsageDescription`, with the text copied from `project.pbxproj`
