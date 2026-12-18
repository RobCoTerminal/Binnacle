---
name: ci-run
description: Start, follow and read a Binnacle CI run (the hour-long macOS build, screenshots and video). Use when a change to the app is ready to be built for real, when a run is in progress or has finished, or when a run was cancelled or failed for want of a runner.
---

# A CI run

No Mac with Xcode is in use, so every app build and screenshot happens in CI (`CLAUDE.md`, "Building without Xcode"). A run takes about an hour, so make each one count.

## Before the push that starts a run

1. Fetch, and compare `FETCH_HEAD` with `HEAD`: another session may have pushed.
2. Run `scripts/check.sh`. It must pass, and the type-check's errors must be fixed, or shown to be a gap in a stand-in (`tools/typecheck/check.sh`, header).
3. Have the change reviewed (`docs/review.md`) and fix what survives.
4. Write "Expected in the next run" in `docs/log.md`: the shots and log lines that would show the change works.
5. Commit the change and its "Expected" entry together, without `[skip ci]`, and push. Work in progress pushed earlier carries `[skip ci]`; any push without it that touches the app cancels the run in progress. A push whose files all match build.yml's `paths-ignore` (docs, `.md`, design mock-ups, the server, the Linux checks, `.claude/`) starts no macOS run, so if the app's code went out earlier under `[skip ci]` and this push is only docs, start the run by hand: `gh workflow run build.yml --repo RobCoTerminal/Binnacle --ref main`.
6. Check that the run started: `gh run list --repo RobCoTerminal/Binnacle --workflow build.yml --commit "$(git rev-parse HEAD)"` should list one (it needs the full SHA).

## While it runs

- `gh run list --repo RobCoTerminal/Binnacle --workflow build.yml --limit 3` finds it (each push that touches code also starts "Linux checks", which has no screenshots); follow it with `gh run watch <id> --repo RobCoTerminal/Binnacle`, in the background.
- A job ended after about 15 minutes with "The job was not acquired by Runner of type hosted even after multiple attempts" is GitHub's macOS capacity, not the build: `gh run rerun <id> --repo RobCoTerminal/Binnacle`.

## When it's done

1. Download outside the repo: `gh run download <id> --repo RobCoTerminal/Binnacle -n screenshots -D <dir>`, and `-n build-log`, `-n video`, `-n ui-tests` (the UI tests' logs, summaries, screenshots and audit inventories, when the app built).
2. Look at every shot the "Expected" list names, and measure rather than eyeball where a size or position matters. Read the build log's Swift warnings.
3. Write "Seen in run N" under the entry in `docs/log.md`, and move "Last good build" and "In CI now" in `docs/plan.md`'s "Where things stand".
4. A fault seen goes into the next change, with its own "Expected".
