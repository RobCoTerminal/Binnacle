# Binnacle

A brass ship's compass for iPhone whose needle points to the nearest well-regarded pub. Native SwiftUI, iOS 26+ (the owner's floor is the iPhone 11), iPhone only, portrait, dark. No third-party dependencies.

Read `README.md` for how the app works, `docs/plan.md` for the roadmap and the handoff, and `docs/decisions.md` for the owner's own calls. Work through the plan's phases in order, and update the plan and the README's Status section when a phase moves.

## Commands

```sh
swift test --package-path BinnacleCore          # core rules; needs Xcode's XCTest on macOS
xcodebuild -project Binnacle.xcodeproj -scheme Binnacle \
  -destination 'platform=iOS Simulator,name=<iPhone>' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
scripts/screenshots.sh <udid> build/Build/Products/Debug-iphonesimulator/Binnacle.app shots/default
(cd server && node --test)                       # the harbour's server; Node 22.13 or later, nothing to install
```

Launch arguments: `-demo` (five invented pubs around Leith, a 15-entry logbook, real logbook untouched), `-screen logbook|settings|award|promotion|keepsake|rendezvous|specimens|arrival|onboarding|switches|passenger|terms|harbour|harbour-you|harbour-join|bring-aboard|riding-light` (the harbour's: its sheet, the sheet at You, the join card, bring aboard over the sheet, and the phone laid face up for the riding light's stand view; the sheet, bring aboard and the stand view need `-harbour`), `-sky day|dusk` (a fixed sky for the compass's light, with or without `-demo`; the demo's own is night), `-needle pub|north` and `-passage foot|road` (the board's switches; demo only, never saved, and `road` counts as accepted), `-routes off` (straight-line estimates instead of the demo's stand-in routes), `-survey sounding|again` (the demo's survey held at 3 of 7, before the first bearing or with a pub on the plate), `-format story|post` (the keepsake sheet's format, with `-screen keepsake`; demo only), `-type now|a|b|c|suffix` (the app's type: `suffix`, the owner's Suffix Serif, is the default and needs a build with the licensed fonts, `fonts/README.md`; `now` is the system's type the app had before, and what a build without the fonts shows; `a`, `b` and `c` are the type study's pairings; demo only, never saved; `TypePairing` in `Binnacle/Design/Theme.swift`), `-harbour demo|riding` (the harbour's demo data, as Settings' Demo harbour switch gives it: invented crew and counts, sending nothing; `riding` is at anchor with the riding light up; demo only, never saved; `HarbourDemo` in `Binnacle/Harbour/`), `-accuracy reduced` (the compass as with Precise Location off; demo only), `-screen icon` with `-icon whole|card|close` (the compass alone on the wool, for CI to shoot the app icon from; demo only), `-screen widgets` with `-widgets home|lock|tinted` (the Almanac widget's faces at fixed moments in Leith, for CI to shoot, since a simulator can't place a widget; demo only), `-export-cards` (writes the demo's share cards and a Rendezvous card as PNGs to `Library/Caches/Cards/`) and `-tour` (knocks, target changes, the board and the needle on a timer, for the CI video).

## Building without Xcode

No Mac with Xcode is in use, by the owner's choice: the owner's MacBook has only the Command Line Tools and nothing more will be installed on it. App builds (in the Swift 6 language mode), simulator screenshots and a short demo video all run in CI on GitHub's macOS runners. To check an app change:

1. Push to `main`, then follow the run with `gh run watch <id>`.
2. Download the results with `gh run download <id> -n screenshots`, `-n video` and `-n build-log` (`build.log`). Put them outside the repo and look at the images and the video.

When GitHub has no macOS runner free, it ends a queued job after about 15 minutes, as cancelled or as failed. The job's annotation reads "The job was not acquired by Runner of type hosted even after multiple attempts", with a notice about macOS capacity. Nothing in the build failed: re-run it with `gh run rerun <id>`. Runs 49533710387 and 49557536530 were cancelled this way on 15 December, and run 49587765102 was marked failed.

A run takes about an hour (run 49521666926 took 54 minutes, 8 of them the accessibility settings step; on a slow runner it can take 66), plus the wait for a free runner, so batch related changes into one push. Doc-only commits can carry `[skip ci]`. Without it, a new push cancels the run in progress.

## Layout rules

- `BinnacleCore/` is platform-free: no UIKit, SwiftUI, MapKit or CoreLocation. Anything that can be tested without a device goes here with tests, including the compass's physics and the sky. It must keep building on Linux, where Swift 6.2 lives at `/opt/swift/swift-6.2-RELEASE-ubuntu24.04/usr/bin` in cloud sessions.
- The app builds in the Swift 6 language mode. Code that touches UI, sensors or the display link is `@MainActor`; sensors are polled from the display link, not read through completion handlers.
- `Binnacle/` is the app. The project uses Xcode 16 synchronized folders (`objectVersion = 77`), so new files under `Binnacle/` join the target without editing `project.pbxproj`.
- `BinnacleWidgets/` is the widget extension (its own target, embedded in the app): the Almanac widget and the Take a Bearing control. `Shared/` is compiled into both the app and the extension: the palette, the fonts' registration, the Almanac's faces and the control's intent. Both are synchronized folders too. The extension has no App Group yet (it needs the owner's Team ID), so it shares nothing with the app at run time but the app's bundle, where it finds the fonts.
- `BinnacleUITests/` isn't in the project yet. Plan phase 4 wires it in.
- `design/mock.html` is a browser mock-up of the look. `design/preview-compass.png` is the reference the compass screen is judged against.
- `design/instrument.html` is the browser preview of the instrument: the app's physics, sky and turned brass in WebGL. Its brass shader and `Binnacle/Design/Brass.metal` change together (`docs/metal-spec.md`).
- `design/keepsakes.html` is the browser mock-up of the pins, papers and share cards. Its emblem geometry, `design/emblems.js`, `Binnacle/Design/PinEmblems.swift` and `docs/engraver-brief.md` change together.
- `design/art/` is the generated art set: the pins, the two insignia bases, the seal and the paper as finished masters, a normal map for each but the paper, and the tools that finished them. The app doesn't use it yet. Its README has the method, the rebuild commands and the open questions. Its working drawings (`design/art-tests/refs/`) and form masks are rendered from `keepsakes.html`, so a change to an emblem or form there leaves the generated piece behind it out of step.
- `design/art-tests/` is the art test round that led to it (round 2: the sheets, the blind test at 132 px and the relighting test). `design/art-prompts.md` holds the sample prompts for the owner's first round.
- `server/` is the harbour's Cloudflare Worker and its `node --test` tests, written and not deployed (`server/README.md`).

## Direction comes from the owner

Build toward what the owner asks for. Don't invent restrictions, don't treat a choice of Claude's as a rule, and never use one to argue against his ideas. Where Apple's App Review Guidelines or the law really constrain something, say so once, with the source, then build what he decides.

What he has said, in his words or close to them:

- It's a fun, quirky, tasteful app: a beautiful complement to going out and to the social side, with a cohesive, tactile, high-quality look. It shouldn't encourage day drinking or excessive drinking, and doesn't need to push people toward drinking or toward pubs.
- "We don't allow or condone drinking and driving." The by-road option is for friend groups, for passengers, with terms and disclaimers.
- Social features are wanted: tasteful, opt-in, within the App Store's rules. Seeing who else is heading to a pub or already anchored there, dropping an anchor, being findable if you choose. Racing and buying rounds are dropped.
- Badges, achievements and sharing to WhatsApp, Instagram stories and the photo library are wanted, grounded and tasteful in words and art.
- The compass could also work as a lock-screen or home-screen piece.
- 17 December: the app's typeface is Suffix Serif; Google Places becomes the main pub source ("more popular, it has more pubs and more information"); ask for precise location, briefly, saying it makes the app work best; share cards of the highest graphic-design quality, "so people would be proud and happy to share them"; Lock Screen and home screen widgets, "minimal aesthetic beauty"; the generated art goes in, "perfectly blended with the full system"; the Rendezvous card is wanted. The fonts' licence is settled: "a closed argument".

Choices Claude made along the way, which he hasn't asked for and can change or drop at any time. They're defaults, not rules:

- The logbook counts places, not drinks.
- Visits count toward rank and pins from 17:00 to 05:59 local time, and the first two pubs of a night count. Thresholds live in `ServiceRules` in `BinnacleCore/Sources/BinnacleCore/Logbook.swift`.
- Logging needs a GPS fix within 60 m and one log per pub per night, which keeps the logbook honest.
- No streaks or daily goals.
- An age confirmation on first launch. Apple rates apps with alcohol references for adults either way.
- By road: a one-time passenger order, a standing line, route times only and never directions, and the search no wider than on foot.

Some core tests check these defaults. When the owner changes one, change its test with it.

## Design

One rich object in a quiet room. Only the compass is built as an object (brass, glass, wear). Everything around it stays flat in form: navy wool, North Sea grey and one restrained accent. The feel is Northern Scottish and naval (Scapa Flow), never pirate dress-up. Real Royal Navy crests and insignia aren't ours to use, so pins and insignia are original designs. The compass card, pins and insignia in the app are code-drawn stand-ins. Since 12 December 2026 generated art can replace them as well as a human engraver or illustrator's (the owner's call, `docs/decisions.md`). A generated set of the pins (all but Scapa Flow), the two insignia bases, the seal and the paper is finished in `design/art/` but isn't in the app yet. Wiring it in, with the code-drawn pins kept as the fallback, is a proposal in its README.

Every visual change is a readout of a physical value: heading, tilt, the real sun or moon, the binnacle lamp, wear. Nothing animates on a loop and no light is painted on. One light lights everything, so the nameplate's sheen and the wool's shading follow the same sky as the compass. `docs/instrument.md` has the model and the rules.

Liquid Glass: system chrome and the floating header buttons (the logbook, Settings and, once you've joined the harbour or its demo is on, the lantern) take it. The compass crystal is content, so it's our own Metal glass (`Binnacle/Design/Materials.metal`), not system glass. Keep our other surfaces opaque.

## Repo

- `main` is the only branch, and every push runs `.github/workflows/build.yml` (core tests, app build with the widget extension, demo screenshots at two text sizes plus day and dusk light on an iPhone 17 Pro, the type specimen and the harbour, a 15-second demo video, a few screens under Bold Text, Increase Contrast, Reduce Motion and Reduce Transparency, and a few on an iPhone SE and a Pro Max).
- The repo is public. Commit as `Claude <noreply@anthropic.com>` (set in the local git config), never under the owner's personal name or email, and never commit API keys. The Google Places key lives only in the Keychain.
- Bundle id `com.example.binnacle` is a placeholder until the owner picks one.
