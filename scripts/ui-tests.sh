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
#       TEST_RUNNER_BINNACLE_TEXT_SIZE reaches the tests as BINNACLE_TEXT_SIZE (xcodebuild
#       hands a TEST_RUNNER_ variable to the test runner without its prefix), and they name
#       their attachments <screen>.<size>. The size is the pass's name unless UI_TESTS_SIZE
#       gives it, so two passes at one size (the screens and the compass screens) name their
#       shots alike. Options after the size go to xcodebuild, such as
#       -only-testing BinnacleUITests/LargeTextTests.
#   scripts/ui-tests.sh results
#       Reads every ui-tests/*.xcresult with xcresulttool's commands from Xcode 16 on: the
#       summary and the test list as JSON, every attachment (the screenshots and the audits'
#       inventories), moved under their own names into <pass>-attachments/named/, and the
#       measurements (the launch time) as CSV. XCTest's own attachments for each failed issue
#       are thinned: its whole-screen App Screenshots are dropped where the test kept its own
#       shot (one is kept where it didn't), its issue descriptions (the inventory has their
#       words) are dropped, and its Element Screenshots are named <test>.issue-<n>.png, n
#       counting the test's failed issues in the inventory's order. A summary goes to the log
#       and, in CI, to the run's page: per pass, what passed and failed, which tests ran out of
#       time and which never ran, and per audit the failures by type.
#
# Everything goes to ui-tests/. The per-test time allowance (120 s, with timeouts on; Apple rounds
# it up to whole minutes; a test class can give its tests more), each pass's watchdog
# (UI_TESTS_DEADLINE, 1500 s by default), one test at a time, -collect-test-diagnostics never
# (XCTest still takes a spindump of a test that runs out of time), and the status bar's 21:41
# are Claude's defaults, which the owner can change.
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
  local label=${UI_TESTS_SIZE:-$2}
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
  # The classes this pass runs, so the results can list every test that never ran, even
  # when none of the pass's tests reached the bundle.
  local arg prev=
  : > "$OUT/$pass.only"
  for arg in "$@"; do
    case $prev in -only-testing) echo "$arg" >> "$OUT/$pass.only" ;; esac
    case $arg in -only-testing:*) echo "${arg#-only-testing:}" >> "$OUT/$pass.only" ;; esac
    prev=$arg
  done
  # A watchdog stops xcodebuild with SIGINT ($UI_TESTS_DEADLINE seconds, 25 minutes unless the
  # step says otherwise) before the step's own timeout would kill it outright: interrupted,
  # xcodebuild cancels the run and still writes the result bundle with the screens done so
  # far (run 50236439048), where a killed one leaves none.
  # A sleep that doesn't run its course was ended below, after the pass: then nothing more.
  ( sleep "$deadline" || exit 0
    echo "::error title=UI tests::the $pass pass ran past ${deadline}s and was interrupted"
    pkill -INT -f "xcodebuild test-without-building" ) &
  watchdog=$!
  TEST_RUNNER_BINNACLE_TEXT_SIZE=$label xcodebuild test-without-building \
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
  # The watchdog's sleep first, or it outlives the job (run 50236439048's log ends with two).
  pkill -P "$watchdog" 2>/dev/null
  kill "$watchdog" 2>/dev/null
  wait "$watchdog" 2>/dev/null
  [ $sized = 0 ] || status=1
  # Each test's outcome, not each audit issue's line, so a pass with a hundred issues still
  # lists every test here (run 50274972688's compass step lost its first three to a tail);
  # the issues are in the audits' inventories.
  grep -iE "^Test case .* (passed|failed|skipped)|\*\* TEST|^xcodebuild: error|^Testing failed" "$OUT/$pass.log" | tail -100
  echo "$(grep -cE ": error: -\[" "$OUT/$pass.log") failure line(s) in $OUT/$pass.log"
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
  python3 -I - "$OUT" BinnacleUITests <<'PY'
import glob, json, os, re, shutil, sys

out, sources = sys.argv[1], sys.argv[2]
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

# Every test the sources declare, by class, to tell which never ran.
declared = {}
for path in sorted(glob.glob(os.path.join(sources, "*.swift"))):
    current = None
    with open(path, errors="replace") as f:
        for line in f:
            m = re.search(r"\bclass (\w+): XCTestCase", line)
            if m:
                current = declared.setdefault(m.group(1), [])
            m = re.search(r"\bfunc (test\w*)\(\)", line)
            if m and current is not None:
                current.append(m.group(1))

def cases(node):
    if not isinstance(node, dict):
        return
    if node.get("nodeType") == "Test Case":
        yield node
    for child in node.get("children") or []:
        yield from cases(child)

lines = ["## UI tests", ""]
# GitHub shows ten errors and ten warnings a step. What a pass couldn't do (tests out of time
# or never run, text clipped) goes first, then each pass's failing tests from what's left.
first = {"error": [], "warning": []}
failing = {"error": [], "warning": []}
# The summary's field names are read defensively; the test list's as run 50236439048 had them.
for path in sorted(glob.glob(os.path.join(out, "*-summary.json"))):
    pass_ = os.path.basename(path)[: -len("-summary.json")]
    s = load(path)
    if not isinstance(s, dict):
        lines.append(f"- **{pass_}**: no summary")
        continue
    lines.append(f"- **{pass_}**: {s.get('result', '?')}: {s.get('passedTests', '?')} passed, "
                 f"{s.get('failedTests', '?')} failed, {s.get('skippedTests', '?')} skipped")
    # At the accessibility sizes a failure is clipped or overflowing text, the thing these
    # passes are for, so it shows as an error on the run's page; the default passes' failures
    # as warnings.
    level = "error" if pass_.startswith("ax") else "warning"
    tests = load(os.path.join(out, f"{pass_}-tests.json"))
    ran, late = {}, []
    for node in (c for n in ((tests or {}).get("testNodes") or []) for c in cases(n)):
        ident = str(node.get("nodeIdentifier") or "")
        klass, _, name = ident.partition("/")
        name = name.rstrip("()")
        ran.setdefault(klass, set()).add(name)
        messages = [str(c.get("name", "")) for c in node.get("children") or [] if c.get("nodeType") == "Failure Message"]
        if any("execution time allowance" in m for m in messages):
            late.append(name)
        if node.get("result") == "Failed":
            first_message = next((m for m in messages if "execution time allowance" not in m), messages[0] if messages else "")
            lines.append(f"  - {klass}/{name}: {len(messages)} failure(s); {' '.join(first_message.split())[:300]}")
    if not isinstance(tests, dict):
        # No test list: the summary's failures, as far as it has them.
        for f in (s.get("testFailures") or [])[:200]:
            name = f.get("testIdentifierString") or f.get("testName") or "?"
            lines.append(f"  - {name}: {' '.join(str(f.get('failureText', '')).split())[:300]}")
    # What the pass was to run, from run()'s record ("<target>/<class>" or
    # "<target>/<class>/<test>"), and every class that ran.
    expected = {k: set(declared.get(k, [])) for k in ran}
    try:
        with open(os.path.join(out, f"{pass_}.only")) as f:
            for parts in (l.strip().split("/") for l in f):
                if len(parts) == 2:
                    expected.setdefault(parts[1], set()).update(declared.get(parts[1], []))
                elif len(parts) >= 3:
                    expected.setdefault(parts[1], set()).add(parts[2].rstrip("()"))
    except OSError:
        pass
    never = [f"{k}/{t}" for k in sorted(expected) for t in sorted(expected[k]) if t not in ran.get(k, set())]
    if late:
        lines.append(f"  - **ran out of time**: {', '.join(late)}")
        first[level].append(f"::{level} title=UI tests ({pass_})::{len(late)} test(s) ran out of time: {esc(', '.join(late))}")
    if never:
        lines.append(f"  - **never ran**: {', '.join(never)}")
        first[level].append(f"::{level} title=UI tests ({pass_})::{len(never)} test(s) never ran: {esc(', '.join(never))[:900]}")
    failing[level].append([f"::{level} title=UI tests ({pass_})::{esc(f.get('testIdentifierString') or f.get('testName') or '?')}: "
                           f"{esc(f.get('failureText', ''))[:500]}" for f in (s.get("testFailures") or [])])

for folder in sorted(glob.glob(os.path.join(out, "*-attachments"))):
    entries = load(os.path.join(folder, "manifest.json"))
    if not isinstance(entries, list):
        lines.append(f"- {folder}: no manifest.json; the files are as exported")
        continue
    named = os.path.join(folder, "named")
    os.makedirs(named, exist_ok=True)
    moved = dropped = 0
    XCTEST_OWN = ("App Screenshot", "Element Screenshot", "Complete Issue Description")
    for test in entries:
        if not isinstance(test, dict):
            continue
        test_name = str(test.get("testIdentifier") or "").rpartition("/")[2].rstrip("()") or "test"
        files = []
        for a in test.get("attachments") or []:
            exported = a.get("exportedFileName")
            src = os.path.join(folder, str(exported))
            if not exported or not os.path.isfile(src):
                continue
            suggested = str(a.get("suggestedHumanReadableName") or exported)
            m = SUGGESTED.match(suggested)
            name = (m.group("name") + (m.group("ext") or "")) if m else suggested
            # The attachments' own names have dots in them ("arrival.default"), so the
            # exported file's extension is added where the name doesn't already end with it.
            ext = os.path.splitext(str(exported))[1]
            if ext and not name.endswith(ext):
                name += ext
            files.append((src, name.replace("/", "_"), ext))
        # The test's own shot (<screen>.<pass>.png) is the one to look at: XCTest's App
        # Screenshot of each failed issue is the same screen moments later (run 50274972688:
        # 17 of 25 kept matched to a level, the rest only by the card's last creep), 81 MB of
        # the artifact's 207.
        own_shot = any(e == ".png" and not n.startswith(XCTEST_OWN) for _, n, e in files)
        shot_kept = False
        issue = 0
        for src, name, ext in files:
            if name.startswith("Complete Issue Description"):
                # One a failed issue, before its Element Screenshot (as run 50274972688's
                # manifests have them), its words those of the issue's line in the inventory.
                issue += 1
                os.remove(src)
                dropped += 1
                continue
            if name.startswith("Element Screenshot"):
                name = f"{test_name}.issue-{issue}{ext}"
            elif name.startswith("App Screenshot"):
                if own_shot or shot_kept:
                    os.remove(src)
                    dropped += 1
                    continue
                shot_kept = True
                name = f"{test_name}.{name}"
            dst, n = os.path.join(named, name), 1
            while os.path.exists(dst):
                n += 1
                stem, e = os.path.splitext(name)
                dst = os.path.join(named, f"{stem}-{n}{e}")
            shutil.move(src, dst)
            moved += 1
    lines.append(f"- {folder}: {moved} attachments, under their own names in {named}; {dropped} of XCTest's per-issue App Screenshots and descriptions dropped")
    # The audits' inventories (<screen>.<size>.audit.txt): issues failed, by type, and let
    # through.
    clipped = 0
    for audit in sorted(glob.glob(os.path.join(named, "*.audit*"))):
        with open(audit, errors="replace") as f:
            rows = f.read().splitlines()[1:]
        failed_rows = [r for r in rows if r.startswith("FAILED")]
        through = sum(r.startswith("let through") for r in rows)
        clipped += sum("| textClipped" in r for r in failed_rows)
        kinds = {}
        for r in failed_rows:
            parts = r.split(" | ")
            kind = parts[1] if len(parts) > 1 else "?"
            kinds[kind] = kinds.get(kind, 0) + 1
        bare = sum("| no element |" in r for r in failed_rows)
        detail = f" ({', '.join(f'{k} {v}' for k, v in sorted(kinds.items()))}" + (f"; {bare} with no element" if bare else "") + ")" if failed_rows else ""
        lines.append(f"  - {os.path.basename(audit)}: {len(failed_rows)} failed{detail}, {through} let through")
    # Clipped text fails loudly whatever the pass, as one line, so it can't be missed even
    # while the steps are report-only.
    if clipped:
        first["error"].append(f"::error title=UI tests::{clipped} textClipped issues failed ({esc(os.path.basename(folder))})")
        lines.append(f"  - **{clipped} textClipped issues failed**")

for csv in sorted(glob.glob(os.path.join(out, "*-metrics", "**", "*.csv"), recursive=True)):
    lines.append(f"- metrics: {csv}")

# The annotations: first the lines above, then the failing tests, a pass at a time in turn,
# up to ten of each level in all.
for level in ("error", "warning"):
    shown = first[level][:10]
    queues = [list(q) for q in failing[level]]
    while len(shown) < 10 and any(queues):
        for q in queues:
            if q and len(shown) < 10:
                shown.append(q.pop(0))
    for line in shown:
        print(line)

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
