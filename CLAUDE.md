# Binnacle

A brass ship's compass for iPhone whose needle points to the nearest well-regarded pub. Native SwiftUI, iOS 17+, iPhone only, portrait, dark. No third-party dependencies.

Read `README.md` for how the app works and `docs/plan.md` for the roadmap. Work through the plan's phases in order, and update the plan and the README's Status section when a phase moves.

## Commands

```sh
swift test --package-path BinnacleCore          # core rules; needs Xcode's XCTest on macOS
xcodebuild -project Binnacle.xcodeproj -scheme Binnacle \
  -destination 'platform=iOS Simulator,name=<iPhone>' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
scripts/screenshots.sh <udid> build/Build/Products/Debug-iphonesimulator/Binnacle.app shots/default
```

Launch arguments: `-demo` (five invented pubs around Leith, a 15-entry logbook, real logbook untouched), `-screen logbook|settings|award|promotion|keepsake|specimens|arrival|onboarding|switches|passenger|terms`, `-sky day|dusk` (the demo's light; night by default), `-needle pub|north` and `-passage foot|road` (the board's switches; demo only, never saved, and `road` counts as accepted), `-routes off` (straight-line estimates instead of the demo's stand-in routes), `-survey sounding|again` (the demo's survey held at 3 of 7, before the first bearing or with a pub on the plate), `-format story|post` (the keepsake sheet's format, with `-screen keepsake`), `-export-cards` (writes the demo's share cards as PNGs to `Library/Caches/Cards/`) and `-tour` (knocks, target changes, the board and the needle on a timer, for the CI video).

## Building without Xcode

No Mac with Xcode is in use, by the owner's choice: the owner's MacBook has only the Command Line Tools and nothing more will be installed on it. App builds (in the Swift 6 language mode), simulator screenshots and a short demo video all run in CI on GitHub's macOS runners. To check an app change:

1. Push to `main`, then follow the run with `gh run watch <id>`.
2. Download the results with `gh run download <id> -n screenshots`, `-n video` and `-n build-log` (`build.log`). Put them outside the repo and look at the images and the video.

A run takes 20–30 minutes plus the wait for a free runner, so batch related changes into one push. Doc-only commits can carry `[skip ci]`. Without it, a new push cancels the run in progress.

## Layout rules

- `BinnacleCore/` is platform-free: no UIKit, SwiftUI, MapKit or CoreLocation. Anything that can be tested without a device goes here with tests, including the compass's physics and the sky. It must keep building on Linux, where Swift 6.2 lives at `/opt/swift/swift-6.2-RELEASE-ubuntu24.04/usr/bin` in cloud sessions.
- The app builds in the Swift 6 language mode. Code that touches UI, sensors or the display link is `@MainActor`; sensors are polled from the display link, not read through completion handlers.
- `Binnacle/` is the app. The project uses Xcode 16 synchronized folders (`objectVersion = 77`), so new files under `Binnacle/` join the target without editing `project.pbxproj`.
- `BinnacleUITests/` isn't in the project yet. Plan phase 4 wires it in.
- `design/mock.html` is a browser mock-up of the look. `design/preview-compass.png` is the reference the compass screen is judged against.
- `design/instrument.html` is the browser preview of the instrument: the app's physics, sky and turned brass in WebGL. Its brass shader and `Binnacle/Design/Brass.metal` change together (`docs/metal-spec.md`).
- `design/keepsakes.html` is the browser mock-up of the pins, papers and share cards. Its emblem geometry, `design/emblems.js`, `Binnacle/Design/PinEmblems.swift` and `docs/engraver-brief.md` change together.

## House rules are requirements

These are product decisions, enforced by core tests where they can be, and the answer to App Store guideline 1.4.3. The owner's own words are: tasteful; never encourage day drinking or excessive drinking; never condone drinking and driving; social features are fine if they're tasteful, opt-in and within the App Store's rules, but no racing and no buying rounds. The thresholds below are Claude's reading of that brief, and only the owner changes them. Don't weaken them, don't add features that work against them, and never present a rule as the owner's unless he said it.

- Count places, never drinks. Nothing asks what you drank.
- Only visits from 17:00 to 05:59 local time count, and only the first two pubs of a night.
- Logging needs a GPS fix within 60 m; one log per pub per night.
- Nothing pushes anyone to drink more or go out more: no streaks, no daily goals, no reminders to go out.
- Social features are opt-in, tasteful and within the App Store's rules: no racing, no buying drinks for others, and never anyone's precise or live position.
- Age confirmation on first launch.
- The ship is for passengers: nothing says to drive, nothing gives driving directions, and the ship never widens the search.

Thresholds live in `ServiceRules` in `BinnacleCore/Sources/BinnacleCore/Logbook.swift`.

## Design

One rich object in a quiet room. Only the compass is built as an object (brass, glass, wear). Everything around it stays flat in form: navy wool, North Sea grey and one restrained accent. The feel is Northern Scottish and naval (Scapa Flow), never pirate dress-up. Don't copy real Royal Navy crests or insignia. The compass card, pins and insignia are code-drawn stand-ins until a human engraver or illustrator's artwork replaces them.

Every visual change is a readout of a physical value: heading, tilt, the real sun or moon, the binnacle lamp, wear. Nothing animates on a loop and no light is painted on. One light lights everything, so the nameplate's sheen and the wool's shading follow the same sky as the compass. `docs/instrument.md` has the model and the rules.

Liquid Glass: system chrome and the two floating header buttons take it on iOS 26 and later. The compass crystal is content, so it's our own Metal glass (`Binnacle/Design/Materials.metal`), not system glass. Keep our other surfaces opaque.

## Repo

- `main` is the only branch, and every push runs `.github/workflows/build.yml` (core tests, app build, demo screenshots at two text sizes plus day and dusk light on an iPhone 17 Pro, a few on an iPhone SE and a Pro Max, and a 15-second demo video).
- The repo is public. Commit as `Claude <noreply@anthropic.com>` (set in the local git config), never under the owner's personal name or email, and never commit API keys. The Google Places key lives only in the Keychain.
- Bundle id `com.example.binnacle` is a placeholder until the owner picks one.
