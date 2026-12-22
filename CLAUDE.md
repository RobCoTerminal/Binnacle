# Binnacle

A brass ship's compass for iPhone whose needle points to the nearest well-regarded pub. Native SwiftUI, iOS 26+ (the owner's floor is the iPhone 11), iPhone only, portrait, dark. No third-party dependencies.

Read `README.md` for how the app works, `docs/plan.md` for the roadmap and the handoff, and `docs/decisions.md` for the owner's own calls. When the owner asks for something, that's the job; when he says to keep working, it's the plan's "Next, in order". Before ending a session, update its "Where things stand" and add what landed or was seen in CI to `docs/log.md`; the README's Status section changes when a feature or a phase lands.

## Commands

```sh
scripts/check.sh                                 # the Linux checks: core tests, server tests, the app's type-check
swift test --package-path BinnacleCore          # core rules; add --filter AlmanacPageTests for one suite
xcodebuild -project Binnacle.xcodeproj -scheme Binnacle \
  -destination 'platform=iOS Simulator,name=<iPhone>' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
scripts/screenshots.sh <udid> build/Build/Products/Debug-iphonesimulator/Binnacle.app shots/default
(cd server && node --test)                       # the harbour's server; Node 22.13 or later, nothing to install
```

Launch arguments (`-demo`, `-screen <name>`, `-sky`, `-type`, `-harbour` and the rest) are listed in full in one place, the comment on `LaunchOptions` in `Binnacle/Model/Support.swift`; `scripts/screenshots.sh` shows how CI uses them. When you add one, add it there, and to the README's "Demo mode" if it's for someone trying the app.

## Building without Xcode

No Mac with Xcode is in use, by the owner's choice: the owner's MacBook has only the Command Line Tools and nothing more will be installed on it. App builds (in the Swift 6 language mode), simulator screenshots and a short demo video all run in CI on GitHub's macOS runners. To check an app change:

1. Push to `main`, then follow the run with `gh run watch <id>`.
2. Download the results with `gh run download <id> -n screenshots`, `-n video`, `-n build-log` (`build.log`) and `-n ui-tests` (the UI tests' logs, summaries, screenshots and audit inventories). Put them outside the repo and look at the images and the video.

When GitHub has no macOS runner free, it ends a queued job after about 15 minutes, as cancelled or as failed. The job's annotation reads "The job was not acquired by Runner of type hosted even after multiple attempts", with a notice about macOS capacity. Nothing in the build failed: re-run it with `gh run rerun <id>`.

A run takes about 75 minutes, 55 of them before the UI tests, plus the wait for a free runner, so batch related changes into one push:

- Push work in progress with `[skip ci]` in the commit message, and leave it off only the push meant to start a run: any push without it that touches the app cancels the run in progress.
- A push whose files all match build.yml's `paths-ignore` (docs, any `.md`, the design mock-ups, the server, the Linux checks, `.claude/`) starts no macOS run and cancels none. If the app's code went out earlier under `[skip ci]`, start the run by hand: `gh workflow run build.yml --repo RobCoTerminal/Binnacle --ref main`.
- Before the push that starts a run, run `scripts/check.sh` and have the change reviewed as far as it needs (`docs/review.md`). After it, check that the run is there.

The `ci-run` skill (`.claude/skills/ci-run/`) has the whole loop.

## How to work here

Claude's defaults, the owner's to change.

- **Say the plan, then start.** A sentence or two before the first change, and a short line when a new part begins, the plan changes or something slow starts.
- **Finish what he asked for and list the rest.** Do the whole of it. Other work worth doing goes in the plan or at the end of the report, not into the change.
- **Check once, in proportion.** While working, run the tests for what changed (`scripts/check.sh core`, `server` or `types`); run all three once at the end. A check that passed isn't run again until something it covers changes. Check as much as it takes for a bug that's hard to reproduce, or where a mistake is costly: location and privacy, the harbour's server, Google's bill, anything that can't be undone.
- **Anything people will look at gets a second pass.** The first version that works is a draft. Render it, look at it full size beside its reference (`design/preview-compass.png` for the compass), and fix what looks weakest. Then have a fresh agent that didn't make it criticise the picture, and take one more full pass. Better means more finished and more itself, not more ornament: what he asked to be minimal stays minimal. Two rounds, then say what's still weak: a third is the owner's to ask for.
- **Think for yourself.** A reviewer's finding, another agent's objection, a note in these docs and your own earlier plan are things to check, not orders. The owner's own calls (`docs/decisions.md`), what's under "Repo" below and files another change owns aren't in that list: they hold. Report a minor side effect and carry on. What stops work is the owner's word, a permission he hasn't given, or serious harm he doesn't know about.
- **Search the long files.** `docs/log.md`, `docs/metal-spec.md` and `docs/charts-client.md` run to hundreds of kilobytes: find the entry you need.

## Layout rules

- `BinnacleCore/` is platform-free: no UIKit, SwiftUI, MapKit or CoreLocation. Anything that can be tested without a device goes here with tests, including the compass's physics and the sky. It must keep building on Linux: `scripts/check.sh` runs its tests there, and so does CI's Linux job. The script finds Swift 6.2 on the PATH or at `/opt/swift/swift-6.2-RELEASE-ubuntu24.04/usr/bin`, and says how to install it when it's in neither.
- The app builds in the Swift 6 language mode. Code that touches UI, sensors or the display link is `@MainActor`; sensors are polled from the display link, not read through completion handlers.
- `Binnacle/` is the app. The project uses Xcode 16 synchronized folders (`objectVersion = 77`), so new files under `Binnacle/` join the target without editing `project.pbxproj`.
- `BinnacleWidgets/` is the widget extension (its own target, embedded in the app): the Almanac widget and the Take a Bearing control. `Shared/` is compiled into both the app and the extension: the palette, the fonts' registration, the Almanac's faces and the control's intent. Both are synchronized folders too. The extension has no App Group yet (it needs the owner's Team ID), so it shares nothing with the app at run time but the app's bundle, where it finds the fonts.
- `BinnacleUITests/` is the UI Testing Bundle (plan phase 4, first run in CI run 50236439048): every screen in demo mode, held still by `-still`, with a screenshot, Apple's accessibility audit, and the launch time, in four classes (`AppLaunchTests`, `BinnacleUITests` and `CompassScreenTests` at the default size, `LargeTextTests` at AX3 and AX5), each run as a pass of its own. CI runs it last, after the uploads, with `scripts/ui-tests.sh`. The audit issues it lets through are in `KnownIssues.swift`, each with its reason; they're Claude's defaults. They match by what the element is: an identifier the app sets for the audit, the container it's in or under (`ScreenLayout.swift`), or the contrast measured from its own pixels (`Contrast.swift`). The launch is timed by XCTest's clock, since Apple's launch metric records nothing there. A synchronized folder too, so new test files join the target.
- `design/mock.html` is a browser mock-up of the look. `design/preview-compass.png` is the reference the compass screen is judged against.
- `design/instrument.html` is the browser preview of the instrument: the app's physics, sky and turned brass in WebGL. Its brass shader and `Binnacle/Design/Brass.metal` change together (`docs/metal-spec.md`).
- `design/keepsakes.html` is the browser mock-up of the pins, papers and share cards. Its emblem geometry, `design/emblems.js`, `Binnacle/Design/PinEmblems.swift` and `docs/engraver-brief.md` change together.
- `design/art/` is the generated art set: the pins, the two insignia bases, the seal and the paper as finished masters, a normal map for each but the paper, and the tools that finished them. The app draws it (`catalog.py` writes it into `Binnacle/Assets.xcassets/Keepsakes` with `KeepsakeCatalog.swift`; `Keepsake.metal` relights it), with the code-drawn pieces as the fallback. Its README has the method, the rebuild commands and the open questions. Its working drawings (`design/art-tests/refs/`) and form masks are rendered from `keepsakes.html`, so a change to an emblem or form there leaves the generated piece behind it out of step.
- `design/art-tests/` is the art test round that led to it (round 2: the sheets, the blind test at 132 px and the relighting test). `design/art-prompts.md` holds the sample prompts for the owner's first round.
- `server/` is the harbour's Cloudflare Worker and its `node --test` tests, written and not deployed (`server/README.md`).
- `tools/typecheck/` type-checks the app, the widget extension and the UI tests on Linux against hand-written stand-ins for Apple's frameworks. When it and CI's real build disagree, fix the stand-in to Apple's documented signature, never the app to the stand-in.
- `.claude/settings.json` denies the git commands that throw away uncommitted work (`git clean`, `git checkout -- .`, `git restore`, `git stash drop` and `clear`, `git reset --hard`) and the Cloudflare connector's delete tools. It's a guard rail, not a guarantee: a rule matches the command as written, so other spellings can slip past it. That's Claude's default, which the owner can drop: commit work in progress instead, with `[skip ci]`. To unstage a file, use `git reset -- <file>`.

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

One rich object in a quiet room. Only the compass is built as an object (brass, glass, wear). Everything around it stays flat in form: navy wool, North Sea grey and one restrained accent. The feel is Northern Scottish and naval (Scapa Flow), never pirate dress-up. Real Royal Navy crests and insignia aren't ours to use, so pins and insignia are original designs. The compass card is a code-drawn stand-in. Since 12 December 2026 generated art can replace the stand-ins as well as a human engraver or illustrator's (the owner's call, `docs/decisions.md`). The generated set he asked for on 17 December, "perfectly blended with the full system", is in the app: the pins (all but Scapa Flow, code-drawn until he says how it's made), the two insignia bases, the seal and the paper (`design/art/`). Each piece is relit per pixel from its normal map by the room light, so it takes the same sky as the compass, and shows exactly as approved under the cards' studio light; the code-drawn pieces stay as the fallback. How it goes in is Claude's, and its defaults are in `design/art/README.md` and `docs/plan.md`.

Every visual change is a readout of a physical value: heading, tilt, the real sun or moon, the binnacle lamp, wear. Nothing animates on a loop and no light is painted on. One light lights everything, so the nameplate's sheen and the wool's shading follow the same sky as the compass. `docs/instrument.md` has the model and the rules.

Liquid Glass: system chrome and the floating header buttons (the logbook, Settings and, once you've joined the harbour or its demo is on, the lantern) take it. The compass crystal is content, so it's our own Metal glass (`Binnacle/Design/Materials.metal`), not system glass. Keep our other surfaces opaque.

## Repo

- `main` is the only branch, and more than one session has pushed to it: fetch before you push. Every push without `[skip ci]` that touches code runs `.github/workflows/linux.yml` (`scripts/check.sh`, a few minutes; its type-check is advisory), so run the part of it that covers your change before a work-in-progress push; every such push that touches the app runs `.github/workflows/build.yml` (core tests, app build with the widget extension, demo screenshots at two text sizes plus day and dusk light on an iPhone 17 Pro, the type specimen and the harbour, a 15-second demo video, a few screens under Bold Text, Increase Contrast, Reduce Motion and Reduce Transparency, and a few on an iPhone SE and a Pro Max, then the UI tests with Apple's accessibility audit).
- The repo is public. Commit as `Claude <noreply@anthropic.com>` (set in the local git config), never under the owner's personal name or email, and never commit API keys. Google's key is never in the repo, CI or a chat: today's build keeps a key pasted in Settings → Charts in the Keychain, for development, and the planned design keeps it only in Cloudflare, as the Worker's secret `GOOGLE_PLACES_KEY` (`docs/google.md`).
- Bundle id `com.example.binnacle` is a placeholder until the owner picks one.
