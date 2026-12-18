#!/usr/bin/env bash
# Plan phase 4's UI tests (BinnacleUITests/) in CI: build them, run them at a text size, and
# read their results. .github/workflows/build.yml calls it after the screenshots, the video
# and the build log are uploaded, so nothing here can touch them.
#
#   scripts/ui-tests.sh build <udid>
#       Boots the simulator and builds the app and the tests for testing (build-for-testing)
#       into build-tests/, apart from build/, whose app the screenshots use. Xcode's own
#       signing for a simulator first, as Xcode does with no team; if that build fails,
#       unsigned (CODE_SIGNING_ALLOWED=NO), as the app's build is. Which of the two the UI
#       test runner needs on CI's Xcode is unverified: there is no Mac to try it on.
#   scripts/ui-tests.sh run <udid> <pass> <content-size> [xcodebuild options...]
#       Sets the whole simulator's text size (simctl's names: large,
#       accessibility-extra-large, accessibility-extra-extra-extra-large), as the screenshots
#       do, and runs the built tests (test-without-building) into ui-tests/<pass>.xcresult.
#       TEST_RUNNER_BINNACLE_TEXT_SIZE=<pass> reaches the tests as BINNACLE_TEXT_SIZE
#       (xcodebuild hands a TEST_RUNNER_ variable to the test runner without its prefix), and
#       they name their attachments <screen>.<pass>. Options after the size go to xcodebuild,
#       such as -only-testing BinnacleUITests/LargeTextTests.
#   scripts/ui-tests.sh results
#       Reads every ui-tests/*.xcresult with xcresulttool's commands from Xcode 16 on: the
#       summary and the test list as JSON, every attachment (the screenshots and the audits'
#       inventories), copied again under their own names into <pass>-attachments/named/, and
#       the measurements (the launch time) as CSV. A summary goes to the log and, in CI, to
#       the run's page.
#
# Everything goes to ui-tests/. The per-test time allowance (120 s, with timeouts on; Apple rounds
# it up to whole minutes), each pass's watchdog (UI_TESTS_DEADLINE, 1500 s by default), one
# test at a time, no diagnostics collected, and the status bar's 21:41 are Claude's
# defaults, which the owner can change.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

BUNDLE_ID=${BUNDLE_ID:-com.example.binnacle}
OUT=ui-tests
mkdir -p "$OUT"

boot () { # <udid>
  xcrun simctl boot "$1" 2>/dev/null || true
  xcrun simctl bootstatus "$1" -b >/dev/null
}

build () { # <udid>
  local udid=$1
  # One simulator at a time: the runner is short of memory.
  xcrun simctl shutdown all || true
  boot "$udid"
  # The screenshots' status bar: the demo's night clock, full battery and signal. Cosmetic,
  # so a failure is a warning.
  xcrun simctl status_bar "$udid" override --time 21:41 \
    --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 \
    || echo "::warning title=UI tests::status bar override failed"
  # Demo mode never starts location, so no alert is expected; granted anyway, as the
  # screenshots do, so none can cover a screen.
  xcrun simctl privacy "$udid" grant location "$BUNDLE_ID" 2>/dev/null || true
  build_for_testing "$udid" && return 0
  grep -E "error:" "$OUT/build.log" | sort -u | head -50
  echo "::warning title=UI tests::build-for-testing failed with Xcode's signing, so it is tried again unsigned (CODE_SIGNING_ALLOWED=NO); that log is ui-tests/build-signed.log"
  mv "$OUT/build.log" "$OUT/build-signed.log"
  build_for_testing "$udid" CODE_SIGNING_ALLOWED=NO && return 0
  grep -E "error:" "$OUT/build.log" | sort -u | head -100
  echo "::error title=UI tests::build-for-testing failed (ui-tests/build.log)"
  return 1
}

build_for_testing () { # <udid> [build settings...]
  local udid=$1 status
  shift
  xcodebuild build-for-testing \
    -project Binnacle.xcodeproj \
    -scheme Binnacle \
    -configuration Debug \
    -destination "id=$udid" \
    -derivedDataPath build-tests \
    "$@" > "$OUT/build.log" 2>&1
  status=$?
  grep -E "warning:" "$OUT/build.log" | grep BinnacleUITests | sort -u | head -50
  tail -3 "$OUT/build.log"
  return $status
}

run () { # <udid> <pass> <content-size> [xcodebuild options...]
  local udid=$1 pass=$2 size=$3 status sized=0 now watchdog deadline=${UI_TESTS_DEADLINE:-1500}
  shift 3
  boot "$udid"
  xcrun simctl ui "$udid" content_size "$size" \
    || echo "::warning title=UI tests::couldn't set the text size to $size, so the $pass pass ran at the simulator's size"
  # Read the size back, so a pass that ran at the wrong size can't read as clean. With no
  # value, simctl prints the current size; that form is unverified here, so an empty answer
  # is only a warning.
  now=$(xcrun simctl ui "$udid" content_size 2>/dev/null | tr -d '[:space:]')
  if [ -z "$now" ]; then
    echo "::warning title=UI tests::couldn't read the text size back before the $pass pass"
  elif [ "$now" != "$size" ]; then
    echo "::error title=UI tests::the $pass pass should run at $size, but the simulator reads $now"
    sized=1
  fi
  # xcodebuild stops if the result bundle is already there.
  rm -rf "$OUT/$pass.xcresult"
  # A watchdog stops xcodebuild with SIGINT ($UI_TESTS_DEADLINE seconds, 25 minutes unless the
  # step says otherwise) before the step's own timeout would kill it outright: interrupted,
  # xcodebuild cancels the run and should still write the result bundle with the screens done
  # so far, where a killed one leaves none. That it writes it is unverified without a Mac.
  ( sleep "$deadline"
    echo "::error title=UI tests::the $pass pass ran past ${deadline}s and was interrupted"
    pkill -INT -f "xcodebuild test-without-building" ) &
  watchdog=$!
  TEST_RUNNER_BINNACLE_TEXT_SIZE=$pass xcodebuild test-without-building \
    -project Binnacle.xcodeproj \
    -scheme Binnacle \
    -configuration Debug \
    -destination "id=$udid" \
    -derivedDataPath build-tests \
    -resultBundlePath "$OUT/$pass.xcresult" \
    -parallel-testing-enabled NO \
    -test-timeouts-enabled YES \
    -default-test-execution-time-allowance 120 \
    -collect-test-diagnostics never \
    "$@" > "$OUT/$pass.log" 2>&1
  status=$?
  kill "$watchdog" 2>/dev/null
  wait "$watchdog" 2>/dev/null
  [ $sized = 0 ] || status=1
  grep -iE "^Test case .* (passed|failed|skipped)|error:|\*\* TEST" "$OUT/$pass.log" | tail -100
  return $status
}

results () {
  local result pass
  shopt -s nullglob
  for result in "$OUT"/*.xcresult; do
    pass=$(basename "$result" .xcresult)
    xcrun xcresulttool get test-results summary --path "$result" > "$OUT/$pass-summary.json" \
      || echo "::warning title=UI tests::no summary from $result"
    xcrun xcresulttool get test-results tests --path "$result" > "$OUT/$pass-tests.json" || true
    mkdir -p "$OUT/$pass-attachments" "$OUT/$pass-metrics"
    xcrun xcresulttool export attachments --path "$result" --output-path "$OUT/$pass-attachments" \
      || echo "::warning title=UI tests::couldn't export the attachments from $result"
    xcrun xcresulttool export metrics --path "$result" --output-path "$OUT/$pass-metrics" || true
  done
  python3 -I - "$OUT" <<'PY'
import glob, json, os, re, shutil, sys

out = sys.argv[1]
# xcresulttool suggests "<attachment name>_<index>_<UUID>.<ext>" (what fastlane's snapshot reads
# from the same manifest.json); the attachment's own name is put back where it matches.
SUGGESTED = re.compile(r"^(?P<name>.+)_\d+_[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}(?P<ext>\.[A-Za-z0-9]+)?$")

def esc(text):
    return str(text).replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")

def load(path):
    try:
        with open(path) as f:
            return json.load(f)
    except (OSError, ValueError):
        return None

lines = ["## UI tests", ""]
# The summary's field names are read defensively: they aren't checked against a real run here.
for path in sorted(glob.glob(os.path.join(out, "*-summary.json"))):
    pass_ = os.path.basename(path)[: -len("-summary.json")]
    s = load(path)
    if not isinstance(s, dict):
        lines.append(f"- **{pass_}**: no summary")
        continue
    lines.append(f"- **{pass_}**: {s.get('result', '?')}: {s.get('passedTests', '?')} passed, "
                 f"{s.get('failedTests', '?')} failed, {s.get('skippedTests', '?')} skipped")
    failures = s.get("testFailures") or []
    for f in failures[:200]:
        name = f.get("testIdentifierString") or f.get("testName") or "?"
        text = " ".join(str(f.get("failureText", "")).split())
        lines.append(f"  - {name}: {text[:400]}")
    # At the accessibility sizes a failure is clipped or overflowing text, the thing these
    # passes are for, so it shows as an error on the run's page (errors have their own
    # ten slots); the default pass's failures as warnings.
    level = "error" if pass_.startswith("ax") else "warning"
    for f in failures[:10]:
        name = f.get("testIdentifierString") or f.get("testName") or "?"
        print(f"::{level} title=UI tests ({pass_})::{esc(name)}: {esc(f.get('failureText', ''))[:500]}")

for folder in sorted(glob.glob(os.path.join(out, "*-attachments"))):
    entries = load(os.path.join(folder, "manifest.json"))
    if not isinstance(entries, list):
        lines.append(f"- {folder}: no manifest.json; the files are as exported")
        continue
    named = os.path.join(folder, "named")
    os.makedirs(named, exist_ok=True)
    copied = 0
    for test in entries:
        for a in (test.get("attachments") or []) if isinstance(test, dict) else []:
            exported = a.get("exportedFileName")
            src = os.path.join(folder, str(exported))
            if not exported or not os.path.isfile(src):
                continue
            suggested = str(a.get("suggestedHumanReadableName") or exported)
            m = SUGGESTED.match(suggested)
            name = (m.group("name") + (m.group("ext") or "")) if m else suggested
            name = name.replace("/", "_")
            dst, n = os.path.join(named, name), 1
            while os.path.exists(dst):
                n += 1
                stem, ext = os.path.splitext(name)
                dst = os.path.join(named, f"{stem}-{n}{ext}")
            shutil.copy(src, dst)
            copied += 1
    lines.append(f"- {folder}: {copied} attachments, under their own names in {named}")
    # The audits' inventories (<screen>.<size>.audit): issues failed and let through.
    clipped = 0
    for audit in sorted(glob.glob(os.path.join(named, "*.audit*"))):
        with open(audit, errors="replace") as f:
            rows = f.read().splitlines()[1:]
        failed = sum(r.startswith("FAILED") for r in rows)
        through = sum(r.startswith("let through") for r in rows)
        clipped += sum(r.startswith("FAILED") and "| textClipped" in r for r in rows)
        lines.append(f"  - {os.path.basename(audit)}: {failed} failed, {through} let through")
    # Clipped text fails loudly whatever the pass, as one line, so it can't be missed even
    # while the steps are report-only.
    if clipped:
        print(f"::error title=UI tests::{clipped} textClipped issues failed ({esc(os.path.basename(folder))})")
        lines.append(f"  - **{clipped} textClipped issues failed**")

for csv in sorted(glob.glob(os.path.join(out, "*-metrics", "**", "*.csv"), recursive=True)):
    lines.append(f"- metrics: {csv}")

text = "\n".join(lines) + "\n"
print(text)
summary = os.environ.get("GITHUB_STEP_SUMMARY")
if summary:
    with open(summary, "a") as f:
        f.write(text)
PY
  # The launch time's numbers, in the log too.
  for csv in "$OUT"/*-metrics/*.csv "$OUT"/*-metrics/*/*.csv; do
    echo "== $csv"
    head -20 "$csv"
  done
}

case ${1:-} in
  build) [ $# = 2 ] || { echo "usage: $0 build <udid>" >&2; exit 64; }; build "$2" ;;
  run) [ $# -ge 4 ] || { echo "usage: $0 run <udid> <pass> <content-size> [xcodebuild options...]" >&2; exit 64; }
    shift; run "$@" ;;
  results) results ;;
  *) echo "usage: $0 build <udid> | run <udid> <pass> <content-size> [options...] | results" >&2; exit 64 ;;
esac
