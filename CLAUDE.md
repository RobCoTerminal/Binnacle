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

Launch arguments: `-demo` (five invented pubs around Leith, a 15-entry logbook, real logbook untouched) and `-screen logbook|settings|award|arrival|onboarding`.

## Building without Xcode

No Mac with Xcode is in use, by the owner's choice: the owner's MacBook has only the Command Line Tools and nothing more will be installed on it. App builds, the strict-concurrency report and simulator screenshots all run in CI on GitHub's macOS runners. To check an app change:

1. Push to `main`, then follow the run with `gh run watch <id>`.
2. Download the results with `gh run download <id> -n screenshots` and `-n build-log` (`build.log` and `strict.log`). Put them outside the repo and look at the images.

A run takes 10–15 minutes plus the wait for a free runner, so batch related changes into one push. Doc-only commits can carry `[skip ci]`. Without it, a new push cancels the run in progress.

## Layout rules

- `BinnacleCore/` is platform-free: no UIKit, SwiftUI, MapKit or CoreLocation. Anything that can be tested without a device goes here with tests. It must keep building on Linux.
- `Binnacle/` is the app. The project uses Xcode 16 synchronized folders (`objectVersion = 77`), so new files under `Binnacle/` join the target without editing `project.pbxproj`.
- `BinnacleUITests/` isn't in the project yet. Plan phase 4 wires it in.
- `design/mock.html` is a browser mock-up of the look. `design/preview-compass.png` is the reference the compass screen is judged against.

## House rules are requirements

These are product decisions, enforced by core tests, and the answer to App Store guideline 1.4.3. Don't weaken them, and don't add features that work against them.

- Count places, never drinks. Nothing asks what you drank.
- Only visits from 17:00 to 05:59 local time count, and only the first two pubs of a night.
- Logging needs a GPS fix within 60 m; one log per pub per night.
- No streaks, daily goals, notifications or home-screen widgets: nothing that invites people out.
- Age confirmation on first launch.

Thresholds live in `ServiceRules` in `BinnacleCore/Sources/BinnacleCore/Logbook.swift`.

## Design

One rich object in a quiet room. Only the compass looks physical (brass, glass, wear). Everything around it stays flat: navy wool, North Sea grey and one restrained accent. The feel is Northern Scottish and naval (Scapa Flow), never pirate dress-up. Don't copy real Royal Navy crests or insignia. The compass card, pins and insignia are code-drawn stand-ins until a human engraver or illustrator's artwork replaces them. Liquid Glass: let system chrome take it, keep our own surfaces opaque.

## Repo

- `main` is the only branch, and every push runs `.github/workflows/build.yml` (core tests, app build, demo screenshots at two text sizes).
- The repo is public. Commit as `Claude <noreply@anthropic.com>` (set in the local git config), never under the owner's personal name or email, and never commit API keys. The Google Places key lives only in the Keychain.
- Bundle id `com.example.binnacle` is a placeholder until the owner picks one.
