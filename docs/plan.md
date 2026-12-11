# Plan: from first build to TestFlight

The app builds, and the core rules are tested. This plan covers the rest, in order. No local Xcode is used: every app build, test run and simulator screenshot runs in CI on GitHub's macOS runners (see "Building without Xcode" in `CLAUDE.md`). The owner tests on the phone through TestFlight.

## Where things stand

Updated 11 December 2026. Read this first, and update it before ending a session.

- **Repo.** https://github.com/RobCoTerminal/Binnacle is public, and `main` is the only branch. More than one Claude session has pushed to it, so always fetch before you push.
- **Last good build.** CI run 48791325324 (commit `2d41de0`, the switchboard) passed in Xcode 26.3 with the iOS 26.2 SDK, with no compiler warnings; the build log's one warning line is the usual note from `appintentsmetadataprocessor` that it skipped metadata extraction. Before it, run 48739960583 (commit `3b91c6d`, the turned brass) was the first time Apple's Metal compiler saw `Binnacle/Design/Brass.metal`, and it compiled cleanly. The run before that, 48700865761 (commit `4f73ed6`, the live instrument), was the first clean build in the Swift 6 language mode, so phase 1 is done; its screenshots confirmed the SE and Pro Max layouts and the status line wrapping at the largest text size.
- **Since then.**
  - The turned brass is in the app. The bezel is lathe-turned brass, the centre cap is a turned crown, and the pointer and the lubber mark on the bezel are brass facets, all lit per pixel by `Brass.metal` from one environment built from the pose. `docs/metal-spec.md` is the model, with its acceptance criteria (C1–C11) and device checks. Run 48739960583 settled D2 (the pointer's facets are lit by the light, not the shape) and D4 (the compiler); D1 (colour space) looks right but wasn't measured at a matched pose; D3 (GPU cost) needs a phone. `BinnacleCore` gained `BrassLight.swift`, which packs the pose for the shaders; the core has 88 tests, all passing on Linux. The browser prototype is in the repo as `design/instrument.html`.
  - Its screenshots showed New York's thin hairlines breaking letters on the bezel (TRUE read as TKUE), because the shader lights strokes thinner than its cut walls as walls. Commit `5d45928` sets the engraving in Charter, as the prototype does, and run 48767768761 shows every letter whole in night, dusk and day. simctl refused the dusk clock both as "16:00" and as an ISO time with a Z, so the script now also tries an offset and the 12-hour form.
  - The demo video of run 48739960583 came out unplayable: the recorder was still encoding 30 seconds after it was told to stop, and was killed. The frames were recovered by hand. The video step now waits 120 seconds.
  - Two simplifications in the brass are on record: the brass is exposed brighter than the card away from cardLight 1 (spec section 13, waiting on a decision about the look), and the pointer's facets don't rock with the card (spec section 5).
  - 11 December 2026: the switchboard went in as commit `2d41de0`, and CI run 48791325324 built it cleanly and took its new shots and video. A board pulls up from under the compass with two switches. The needle switch points to the pub or, as a plain compass, to true north. The passage switch ranks pubs by time on foot or, for passengers only, by road, from Apple Maps route times for the four nearest pubs, with straight-line estimates when no route is to hand. The ship needs a one-time passenger order, carries a standing line ("You're the passenger. Whoever drives doesn't drink.") and goes back to on foot at 06:00. Settings has a draft of the Terms and disclaimers. `BinnacleCore` gained `Passage.swift`, `Terms.swift`, `CompassPoint.swift` and `Switchgear.swift`; the core has 118 tests, all passing on Linux. Its new shots are `switches`, `switches-north`, `passenger`, `terms`, `compass-north`, `compass-road` and `compass-estimates`; `README.md` and `docs/instrument.md` describe the board.
  - The review of run 48791325324's shots and code is fixed in the working tree, not yet through CI; it type-checks in the Swift 6 language mode against stand-ins for Apple's frameworks on Linux, and the core's 118 tests pass. At the accessibility extra-large size the dial had shrunk from 239 to 191 pt and resized by 36 pt when the needle was thrown. The lip now stays 44 pt, and every plate row keeps a fixed number of lines for the text size, laid out unseen under its words: the caps row and the title two at accessibility sizes, the small row (minutes and opening time, or where the pub bears) two from xxLarge up, wrapping within them. So the plate is the same height in both needle modes, in every state and for any pub's name, and the dial should be about 246 pt at that size whatever the switches say. The order card's consent note is pinned above its buttons, with its type stopping at AX2; if that would leave less than 120 pt of the card's words in sight (the largest sizes on the smallest phones), the note goes to the end of the words instead. The board's standing line is pinned under its switches, and anything that scrolls flashes its scroll bar and shows a hairline at the cut. Also fixed: terms headings that wrapped too soon, the DRAFT label's contrast, the lip and the answer line printing over each other mid-fade, "5 / min" breaks, point names in sentence case ("North-east by north"), the 2.5 s pick ignoring routes that came back during the wait, Apple routes still being asked for once the search goes to Google Places (Google Places chosen with no key still searches, and routes, with Apple Maps), VoiceOver after the order card (focus returns to the passage switch, and what the ship picked is said after it, queued), a board caught mid-spring jumping, the nightly reset's haptic with the board shut, and the plate's searching and location-off lines sitting at the top of their room rather than in the middle.
- **Next, in order:**
  1. Push the review fixes and check their run: the build, the new shots against the switchboard spec's checklist (the SE's open board under the dial's foot, the plate the same height in both needle modes, the passenger order fitting or scrolling, the DRAFT line on the terms), and the video's board opening. The recording can't show the pointer's swing to N (finding F7 of the review): in run 48791325324's video the needle is thrown at about 18 s (the tour's 12.4 s), and one frame has the pointer on the pub's bearing while the next already has it on N. Judge the swing from simctl screenshots taken a few tenths of a second apart during the tour, or on a phone. At the accessibility extra-large size, check the dial is about 246 pt in `compass.png`, `switches.png` and `switches-north.png` alike, the order card's terms row sits above its buttons in `passenger.png`, and the standing line is whole in `switches-north.png`. Expect the open board's switches to scroll at that size in every state, with about 60 pt hidden: in `switches.png` the Passage slot is under the hairline. That's allowed by the spec, not a bug. At the default size the switches sit in a scroll view that doesn't scroll; check on the phone that drags on both switches still work and the Passage slot's bottom edge isn't clipped. CI doesn't shoot xxLarge, xxxLarge or AX5, or the SE at accessibility sizes, so the plate's two-line small row there and the order card on the SE at AX5 are worked out from measured text widths, not seen. On the same push, check that the dusk clock reads 4:01: simctl refused every form of 16:00 tried. The video has played since run 48772237049, when the recorder got 120 seconds.
  2. Phase 2: the other accessibility settings (Bold Text, Increase Contrast, Reduce Motion, Reduce Transparency).
  3. Phase 4's UI-test wiring can move earlier if it helps phase 2, since it adds Apple's accessibility audit to CI.
  - Batch these into as few pushes as possible, because each CI run takes 20–30 minutes.
- **Waiting on the owner:**
  - the app name ("Binnacle" is a working name) and a bundle identifier;
  - Apple Developer Program membership, needed for TestFlight;
  - commissioning a human engraver or illustrator for the compass card, pins and icon;
  - whether Google Places ships with a restricted key in the app, through a small server, or not at all;
  - whether the repo stays public. CI on macOS is free for public repos, but private repos spend paid minutes.
  - **Final terms and disclaimer text.** The app ships a marked draft (`Terms.isDraft`), in Settings → Terms and disclaimers and linked from the passenger order. The final text comes from the owner and a lawyer. Also decide whether accepting at the first throw of the ship is enough, or the terms are wanted at first launch too. Raising `Terms.version` shows the order again. The phase 7 release check fails while the draft stands.
  - **Long Haul counts walks only**: on foot, with the needle on the pub. This build says yes.
  - **The ship resets each night at 06:00**: this build says yes.
  - **The engraver's brief** gains four marks: the pint, the north mark, the boots and the ship.
  - **The DRAFT label's colour**: the switchboard spec asks for signal red (`#B23B2E`), which is about 2.9:1 on the navy (`#111C2E`), under the 4.5:1 small text needs. This build sets the word in `Palette.signalText` (`#E06A5B`, about 5.2:1); marks and the card keep signal red.
  - **The lip's height**: the spec (section 9) lets it grow to 56 pt at large text sizes. This build keeps it 44 pt at every size: its words are caps labels, which stop growing at AX1 and fit, and any more would come out of the dial, which is limited by height at those sizes.
  - **The open board's height**: the spec has it 266 pt at the default size. This build's is 252 pt, so on the SE it stops short of the status line, which stays in sight and readable by VoiceOver while the board is open, where the spec expected the board to cover it.
  - **A first bearing taken in north mode**: with the needle on north, the first pub is chosen at once from the figures to hand (no routes are asked for on north), and when the needle goes back to the pub the routes that come in don't move it: it keeps that pub until a retake, a throw of the passage, or it drops out. This build leaves it so; picking again with routes would move the needle by itself a moment after the throw.
  - whether to keep the house rule against home-screen widgets. The owner has asked for the compass as a Lock Screen or home-screen piece. A widget can't be live: it's a snapshot refreshed a few dozen times a day, without the sensors, and monochrome on the Lock Screen (see "What this can't do" in `docs/instrument.md`). The options that fit the rules are a "Take a bearing" Lock Screen control or Action-button intent that opens the compass, a "stand" mode in the app for a phone propped on a table, or a still image saved as wallpaper.
- **Known risks.**
  - GPS inside pubs may be worse than the 65 m accuracy gate for logging.
  - Apple Maps' text search for "pub" may find little where the local word differs.
  - MapKit's limits on route requests are unpublished, so the routing budget (a burst of eight requests, then one more every 15 seconds, at most one batch every 30 seconds, backing off when throttled) is a guess.
  - By road, the needle and the route can disagree: the needle shows the straight-line bearing, and the pub is chosen by time on the road. That's by design, and the demo shows it.
  - A road mode in a pub app is a review and legal risk until the final terms are in.
  - Nothing has run on a real iPhone yet. In particular, whether Core Motion's own heading matches the compass heading when the phone is tilted needs checking on a device, and so do the taps, the frame-rate steps and the battery cost of the display link.

## What's needed from the owner

- **Phases 1 to 5:** nothing. They run in CI.
- **Phase 6, the phone:**
  - an Apple Developer Program membership;
  - an App Store Connect API key, added by the owner as GitHub Actions secrets in the repo settings. It's never pasted into a chat or committed.
  - With those in place, CI archives, signs and uploads to TestFlight, and the owner installs from the TestFlight app.
- **Phase 7:** the decisions listed under "Waiting on the owner" above.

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

- **Sizes.** Done in run 48700865761: on the SE the compass fits with the bearing plate, and the Pro Max shots look right. Check them again after the brass lands.
- **The mock-up.** Compare the compass screen against `design/preview-compass.png`. Lettering, ring weights and shadows are where Canvas on iOS differs from the browser mock-up.
- **Liquid Glass.** Let system chrome take it and keep our own surfaces opaque. Apple has said the opt-out flag is temporary, so don't build around it.
- **Accessibility settings.**
  - Dynamic Type is covered by the screenshot step's text-size argument.
  - For Bold Text, Increase Contrast, Reduce Motion (the award animation must calm down) and Reduce Transparency, use `xcrun simctl ui` where it can switch the setting. Where it can't, add a debug launch argument that overrides the SwiftUI environment.
- **VoiceOver.**
  - Apple's `performAccessibilityAudit()` runs in the UI tests once phase 4 wires them in.
  - The compass should read as one element, along the lines of "Bearing to The Ship's Lantern, 028 degrees, 300 metres, on course".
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
- **Simulated walks.** Walk toward a pub and check that:
  - the needle follows the GPS course (the Simulator has no compass);
  - the distance counts down;
  - Log arrival appears within 60 m;
  - a second log at the same pub that night is refused.
  - A UI test fits this better than screenshots.
- **Routes.** On the phone, check how many route requests a real walk makes, whether MapKit throttles them, and how the 2.5 s pick feels when the passage is thrown.
- **Google Places.** This needs a restricted key stored as a GitHub secret, so leave it until the owner decides on Google.

## Phase 4: tests

- **UI tests.**
  - Wire `BinnacleUITests/` into `project.pbxproj` as a UI Testing Bundle. That means a target, a synchronized folder and an entry in the scheme's test action.
  - Add `xcodebuild test` to CI, and export the screenshots it attaches from the `.xcresult` bundle.
  - The tests launch every screen in demo mode, run the accessibility audit and time the launch.
- **Testable logic.** Move the logic in `AppModel` that can be tested into `BinnacleCore`, with tests:
  - the on-course hysteresis (on at 7°, off at 11°);
  - the cardinal detent (4° hysteresis);
  - the rule that keeps the target fixed until it drops out;
  - the refetch policy.

## Phase 5: performance and battery

Goal: the needle stays smooth at 120 Hz on ProMotion phones, and the app costs nothing when it isn't on screen.

- **Smoothness.**
  - The structure is already right: the bezel and the card are static views that draw once and only rotate, and the card's shadow is a separate static layer.
  - Profiling with Instruments needs Xcode, so it's off the table unless the owner changes that. Judge smoothness by feel on the TestFlight build. The UI tests' launch metric gives a launch-time number in CI.
- **Battery.** Location runs at best accuracy and heading only while the compass is on screen, and both stop in the background. Check that this still holds after every change to `LocationService` or `AppModel.start/stop`.
- **Network.** Standing still must not trigger searches. Searches happen only after moving 250 m, after 4 minutes, or after a failure. Phase 4 puts this policy under test.

## Phase 6: on the owner's iPhone, through TestFlight

Goal: it feels right in the street at night.

- **Release job in CI.**
  - Archive with automatic signing using the App Store Connect API key from GitHub secrets (`xcodebuild archive -allowProvisioningUpdates` with the `-authenticationKey…` options).
  - Then export and upload to TestFlight.
  - Run it only on demand (`workflow_dispatch`), never on every push.
  - Verify the exact flags against Apple's current documentation when you write it.
- **Checks on the phone (the owner does these):**
  - **Heading.** Outdoors, compare the needle with Apple's Compass app, using true north. The "Swing the compass" hint should appear when heading accuracy is poor.
  - **Haptics.** There's a detent tick at each cardinal point, a soft knock when you come on course, and a heavier one when a seal breaks. Tune by feel.
  - **Logging indoors.** Logging is refused above 65 m accuracy. If that bites, accept the best fix from the two minutes before walking in.
  - **Night rules.** Walk to a real pub in the evening and log it.
  - **VoiceOver.** Walk every screen with VoiceOver on.

## Phase 7: release

- **Identity.**
  - Name, bundle identifier and Team.
  - The App Store Connect record.
  - The age rating answers. Expect the higher band for alcohol references.
- **Privacy label.** The logbook never leaves the phone. Location goes to Apple, and to Google if Google Places is on.
- **Artwork.** Swap in the human-made icon, compass card and pin artwork.
- **Screenshots.** Take store screenshots in CI from demo mode, at the sizes App Store Connect asks for.
- **Review notes.** Explain the house rules: only places are counted, only two pubs a night, evenings only, no streaks or notifications. That's the answer to guideline 1.4.3. Explain the ship's passenger framing as well: the one-time passenger order, the standing line, no directions, no wider search, the nightly reset and the terms.
- **The terms.** Swap in the final Terms and disclaimers and set `Terms.isDraft` to false. The release job fails while the draft stands:

  ```sh
  grep -q 'isDraft = true' BinnacleCore/Sources/BinnacleCore/Terms.swift && exit 1
  ```
- **Submit.** Submit the TestFlight build from phase 6 for review in App Store Connect.

## After version 1, in this order

1. **Apple Watch app.** The needle on your wrist while you walk is the strongest fit for the whole idea, and watchOS reports compass heading on watches that have one. It reuses `BinnacleCore` unchanged.
2. **Walking directions in Maps.** A long-press on the bearing plate hands the pub to Apple Maps. This is for when a river or a railway is between you and the pint. On foot only. The ship never hands off to directions.
3. **Action button and Siri.** An App Intent called "Take a bearing" opens the compass. On phones with an Action button, that makes the phone behave like a physical instrument.
4. **Live Activity while under way.** It would show the pub name and the distance on the Lock Screen and in the Dynamic Island. Live Activities can't update fast enough to show the needle there.
5. **Logbook backup.** The logbook is already included in iCloud device backups. Syncing it across devices can wait until someone asks.

Left out on purpose: notifications, streaks and home-screen widgets. A widget on the home screen is a standing invitation to go out, which breaks the house rules.
