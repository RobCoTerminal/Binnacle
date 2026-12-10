# Plan: from written code to TestFlight

The code is written. The core rules are tested. The app has never been compiled. This plan covers everything from the first Xcode build to a TestFlight build, in order, with the commands to run.

## What's needed from you

- **The Mac, reachable from this session.** In the Claude desktop app on the Mac, open Settings → Claude Code → Remote Control and add a folder for the project, such as `~/Developer`. Don't add your home folder itself or anything hidden.
- **Xcode, opened once.** Opening it accepts the licence and installs the iOS simulator runtime. Without that, builds fail before they start.
- **A way to move the code.**
  - Preferred: create an empty private GitHub repository. I push to it, the Mac clones it, and CI starts running on every push.
  - Fallback: download the zip from this chat on the Mac and unzip it into the folder you shared.
- **For phone tests, later.**
  - Plug in your iPhone and sign in to Xcode with your Apple ID.
  - Turn on Developer Mode on the phone (Settings → Privacy & Security, shown once the phone has met Xcode).

## Phase 1: first build

Goal: the app builds with zero errors and zero warnings, using the current Xcode.

**Status, 10 December 2026.**

- The first CI build passed in Xcode 26.3 (iOS 26.2 SDK) with zero errors and no compiler warnings. Step 4 wasn't needed.
- CI now also runs a strict-concurrency build and reports its warnings in the `build-log` artifact. Fixing those warnings, and then moving to Swift 6 mode, is what's left of this phase.

```sh
xcodebuild -version
xcrun simctl list runtimes
swift test --package-path BinnacleCore
xcodebuild -project Binnacle.xcodeproj -scheme Binnacle \
  -destination 'platform=iOS Simulator,name=<an installed iPhone>' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
```

1. Fix compile errors in a loop until it builds.
2. Build again with `SWIFT_STRICT_CONCURRENCY=complete` and fix the concurrency warnings that point at real problems.
3. Once that build is clean, move the app to the Swift 6 language mode.
4. If Xcode refuses the hand-written project file, rebuild the project as the README describes. That takes about ten minutes.

## Phase 2: look and feel in the Simulator

Goal: every screen matches the mock-up, on every iPhone size, at every text size.

**Status, 10 December 2026.** Started.

- The first CI screenshots (iPhone 17 Pro, default and accessibility extra-large text) matched the mock-up closely. System buttons took Liquid Glass cleanly.
- Fixed from those screenshots:
  - the distance unit hyphenating on the bearing plate;
  - large-text layouts for the plate, the logbook stats, the pin grid and the award screen;
  - the Settings section headers, now in the app's brass caps style.
- Still to do: the SE and Pro Max sizes, the other accessibility settings, and VoiceOver.

```sh
scripts/screenshots.sh <udid> build/Build/Products/Debug-iphonesimulator/Binnacle.app shots/pro
scripts/screenshots.sh <udid> ... shots/pro-axl accessibility-extra-large
```

- **Sizes.** Run on the smallest, middle and largest phones: iPhone SE (4.7"), a 6.3" Pro and a 6.9" Pro Max. The compass must fit with the bearing plate and button below it on the SE.
- **The mock-up.** Compare the compass screen against `design/preview-compass.png`. Lettering, ring weights and shadows are where Canvas on iOS will differ from the browser mock-up.
- **Liquid Glass.** iOS 26 gives system chrome the Liquid Glass look automatically: sheets, navigation bars, toolbars, the Settings list. The brass and navy surfaces are drawn by us and won't change. Look at each sheet and decide surface by surface. My default is to let system chrome take glass and keep our own surfaces opaque. Apple has said the opt-out flag is temporary, so building around it would be a dead end.
- **Accessibility settings.** Check each of these:
  - Dynamic Type up to the accessibility sizes
  - Bold Text
  - Increase Contrast
  - Reduce Motion (the award animation must calm down)
  - Reduce Transparency
- **VoiceOver.** Run the UI tests' accessibility audit (Apple's `performAccessibilityAudit()`), then walk every screen with VoiceOver. The compass should read as one element, along the lines of "Bearing to The Ship's Lantern, 028 degrees, 300 metres, on course".

## Phase 3: real places in the Simulator

Goal: the search finds sensible pubs in real cities, and arrival logging works on a simulated walk.

```sh
xcrun simctl location <udid> set 55.9533,-3.1883      # a city centre
xcrun simctl location <udid> start --speed=1.4 <lat,lon> <lat,lon> ...
```

- **Search quality.** Try several cities, including ones where the local word for pub isn't "pub", such as Dutch and Turkish cities. The text search for "pub" then "bar" may miss places there. I'll compare it with MapKit's category search (nightlife and brewery), which doesn't depend on language, and keep whichever finds better places.
- **Simulated walks.** Walk toward a pub. Check that:
  - the needle follows GPS course (the Simulator has no compass);
  - the distance counts down;
  - Log arrival appears within 60 m;
  - a second log at the same pub that night is refused.
- **Google Places.** Test with a restricted key. Check that pubs which are closed, or will shut before you arrive, drop out, and that the well-regarded preference behaves.

## Phase 4: tests

- **UI tests.** Wire `BinnacleUITests/` in as a UI Testing Bundle and run `xcodebuild test`. They launch every screen in demo mode, keep screenshots and time the launch.
- **Testable logic.** Move the logic in `AppModel` that can be tested into `BinnacleCore` with tests:
  - the on-course hysteresis (on at 7°, off at 11°);
  - the cardinal detent (4° hysteresis);
  - the rule that keeps the target fixed until it drops out;
  - the refetch policy.
- **CI.** Confirm CI passes on GitHub: core tests, build, and screenshots at both text sizes.

## Phase 5: performance and battery

Goal: the needle stays smooth at 120 Hz on ProMotion phones, and the app costs nothing when it isn't on screen.

- **Smoothness.** Profile with the SwiftUI and Time Profiler instruments while the needle swings. The bezel and the card are static drawings and should render once, then only rotate. If either redraws every frame, cache it with `drawingGroup()` or render it to an image.
- **Battery.** Check the Energy report on the phone. Location runs at best accuracy and heading runs only while the compass is on screen, and both stop in the background. Confirm that holds.
- **Network.** Confirm that standing still doesn't trigger searches. Searches should only happen after moving 250 m, after 4 minutes, or after a failure.

## Phase 6: on your iPhone

Goal: it feels right in the street at night.

- **Heading.** Outdoors, compare the needle with Apple's Compass app, using true north. Check the "Swing the compass" hint appears when the heading accuracy is poor.
- **Haptics.** There's a detent tick at each cardinal point, a soft knock when you come on course, and a heavier one when a seal breaks. Tune by feel.
- **Logging indoors.** GPS often gets worse inside a pub, and logging is refused above 65 m accuracy. If that bites, accept the best fix from the last two minutes before you walked in.
- **Night rules.** Walk to a real pub in the evening and log it. Check the night rules with real clocks and time zones.

## Phase 7: release

- **Identity.**
  - Name, bundle identifier and Team.
  - The App Store Connect record.
  - The age rating answers. Expect the higher band for alcohol references.
- **Privacy label.** The logbook never leaves the phone. Location goes to Apple, and to Google if Google Places is on.
- **Artwork.** Commission the icon, compass card and pin artwork from a human engraver or illustrator, then swap it in.
- **Screenshots.** Take store screenshots from demo mode at the sizes App Store Connect asks for.
- **Review notes.** Explain the house rules: only places are counted, only two pubs a night, evenings only, no streaks or notifications. That's the answer to guideline 1.4.3.
- **Build.** Archive in Xcode and upload with Organizer → Distribute App, then send it to TestFlight. This needs your developer account signed in on the Mac.

## After version 1, in the order I'd do them

1. **Apple Watch app.** The needle on your wrist while you walk is the strongest fit for the whole idea, and watchOS reports compass heading on watches that have one. It reuses `BinnacleCore` unchanged.
2. **Walking directions in Maps.** A long-press on the bearing plate hands the pub to Apple Maps. This is for when a river or a railway is between you and the pint.
3. **Action button and Siri.** An App Intent called "Take a bearing" opens the compass. On phones with an Action button, that makes the phone behave like a physical instrument.
4. **Live Activity while under way.** It would show the pub name and the distance on the Lock Screen and in the Dynamic Island. Live Activities can't update fast enough to show the needle there.
5. **Logbook backup.** The logbook is already included in iCloud device backups. Syncing it across devices can wait until someone asks.

Left out on purpose: notifications, streaks, and home-screen widgets. A widget on the home screen is a standing invitation to go out, which breaks the house rules.
