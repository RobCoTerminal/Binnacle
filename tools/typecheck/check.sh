#!/bin/bash
# Type-checks the app (every .swift file under Binnacle/ and Shared/), the widget extension
# (BinnacleWidgets/ and Shared/) and the UI tests (BinnacleUITests/) on Linux, in the Swift 6
# language mode, against:
#   - the real BinnacleCore sources, built here as a module in Swift 5 mode, as its
#     Package.swift asks;
#   - the toolchain's real Observation module and @Observable macro;
#   - stand-ins for SwiftUI, UIKit, WidgetKit, AppIntents, CoreText, CoreLocation, CoreMotion,
#     QuartzCore, MapKit, OSLog, Security, LocalAuthentication, CryptoKit, AVFoundation,
#     CoreImage, XCTest with XCUIAutomation (for the UI tests only) and the Darwin-only parts
#     of Foundation (stubs/). They are hand-written declarations that follow the signatures in
#     Apple's iOS 26 SDK documentation, with only the members the app and the tests use.
#
# What it catches: type errors, Swift 6 concurrency errors, including the region-based
# isolation checks that run on SIL, and definite initialisation. What it can't: anything the
# stand-ins get wrong or leave out. A stand-in that is looser than the real SDK lets an error
# through, and one that is stricter, or missing a member, reports an error the real build
# wouldn't. So a pass here is good evidence and CI's build on macOS is still the judge; when
# the two disagree, fix the stand-in to match Apple's documented signature, never the app to
# match the stand-in.
#
# The repo is not modified: sources are copied to the build folder with five rewrites that
# keep every line number: `@objc ` before `func` is dropped, `#selector(` becomes
# `_harnessSelector(`, `NSPredicate(format:` becomes `_harnessPredicate(format:` (Linux
# Foundation has no predicate strings), `#Preview(` becomes `@MainActor private let
# _harnessPreviewN = _harnessPreview(`, and `import CoreImage.CIFilterBuiltins` (a Clang
# submodule) becomes `import CoreImage`.
#
# Usage: tools/typecheck/check.sh [extra swiftc flags]. Exit status is non-zero if any
# module fails. It uses Swift 6.2 from /opt/swift/swift-6.2-RELEASE-ubuntu24.04 when that is
# there, ahead of any other Swift on the PATH (GitHub's Ubuntu image carries a newer one), and
# otherwise whatever Swift the PATH has, saying which.
# Output goes to .build/typecheck (gitignored), or to $TYPECHECK_BUILD.
set -u
H=$(cd "$(dirname "$0")" && pwd)
REPO=${REPO:-$(cd "$H/../.." && pwd)}
APP=$REPO/Binnacle
CORE=$REPO/BinnacleCore/Sources/BinnacleCore
B=${TYPECHECK_BUILD:-$REPO/.build/typecheck}

PINNED=/opt/swift/swift-6.2-RELEASE-ubuntu24.04/usr/bin
[ -x "$PINNED/swiftc" ] && export PATH=$PINNED:$PATH
if ! command -v swiftc >/dev/null 2>&1; then
    echo "No Swift toolchain found. Install Swift 6.2 for Linux from https://www.swift.org/install/linux/" >&2
    echo "(or see the setup in scripts/check.sh's header), then run this again." >&2
    exit 3
fi
command -v python3 >/dev/null 2>&1 || { echo "python3 is needed to copy the sources" >&2; exit 3; }
echo "Swift: $(swiftc --version 2>&1 | head -n 1)"

mkdir -p "$B/modules"
M=$B/modules

module() { # name, swift version, source files...
    local name=$1 ver=$2; shift 2
    swiftc -emit-module -parse-as-library -swift-version "$ver" -module-name "$name" \
        -I "$M" -emit-module-path "$M/$name.swiftmodule" "$@" 2>&1 \
        | grep -v '^$' | sed "s|^|[$name] |"
    test "${PIPESTATUS[0]}" = 0 || { echo "module $name failed to build"; exit 2; }
}

# BinnacleCore: the real thing.
module BinnacleCore 5 "$CORE"/*.swift
# Stand-ins, dependencies first. Built in Swift 5 mode, as Apple's SDK interfaces are: in
# Swift 6 mode SE-0434 would make every @MainActor closure parameter implicitly @Sendable,
# which the real SDK does not.
module FoundationGaps 5 "$H/stubs/FoundationGaps.swift"
# QuartzCore before UIKit, which re-exports it.
for m in CoreText QuartzCore UIKit CoreImage AVFoundation CoreMotion CoreLocation OSLog Security LocalAuthentication CryptoKit MapKit AppIntents SwiftUI WidgetKit; do
    module "$m" 5 "$H/stubs/$m.swift"
done
# XCTest with XCUIAutomation, for the UI tests. Named XCTest so the tests' `import XCTest`
# finds it: a module on -I "$M" is found before the toolchain's swift-corelibs-xctest, which
# has no UI testing (seen with -Rmodule-loading). Only the UI tests import it.
module XCTest 5 "$H/stubs/XCTest.swift"

copy_sources() { # out dir, source dirs...
    rm -rf "$1"; mkdir -p "$1"
    python3 -I - "$@" <<'PY'
import os, re, sys
out, dirs = sys.argv[1], sys.argv[2:]
n = 0
for app, root, files in ((d, r, f) for d in dirs for r, _, f in os.walk(d)):
    for f in sorted(files):
        if not f.endswith(".swift"):
            continue
        path = os.path.join(root, f)
        rel = os.path.join(os.path.basename(app), os.path.relpath(path, app))
        text = open(path, encoding="utf-8").read()
        text = re.sub(r"@objc\s+(?=func\b)", "", text)
        text = text.replace("#selector(", "_harnessSelector(")
        text = text.replace("NSPredicate(format:", "_harnessPredicate(format:")
        text = re.sub(r"^import CoreImage\.CIFilterBuiltins$", "import CoreImage", text, flags=re.M)
        def preview(m):
            global n
            n += 1
            return "@MainActor private let _harnessPreview%d = _harnessPreview(" % n
        text = re.sub(r"^#Preview\(", preview, text, flags=re.M)
        # Keep the directory in the name so diagnostics say where a file lives.
        open(os.path.join(out, rel.replace(os.sep, "__")), "w", encoding="utf-8").write(text)
PY
}

# -emit-sil, not -typecheck: the region-based isolation checker (sending, "risks causing data
# races") and definite initialisation run on SIL, after type-checking, and Xcode reports them
# as errors too. One whole-module job, so every file's errors are reported.
check() { # module name, source folder, label
    local name=$1 src=$2
    echo "Type-checking $(ls "$src"/*.swift | wc -l) $3 files (Swift 6 language mode)"
    swiftc -emit-sil -wmo -o /dev/null -parse-as-library -swift-version 6 -module-name "$name" \
        -I "$M" -Xfrontend -import-module -Xfrontend FoundationGaps "$src"/*.swift "${EXTRA[@]}"
}
EXTRA=("$@")

copy_sources "$B/app" "$APP" "$REPO/Shared"
check Binnacle "$B/app" app
STATUS=$?
echo "app: swiftc exit $STATUS"

copy_sources "$B/widgets" "$REPO/BinnacleWidgets" "$REPO/Shared"
check BinnacleWidgets "$B/widgets" widget
W=$?
echo "widgets: swiftc exit $W"
[ $STATUS = 0 ] && STATUS=$W

copy_sources "$B/uitests" "$REPO/BinnacleUITests"
check BinnacleUITests "$B/uitests" "UI test"
U=$?
echo "UI tests: swiftc exit $U"
[ $STATUS = 0 ] && STATUS=$U
exit $STATUS
