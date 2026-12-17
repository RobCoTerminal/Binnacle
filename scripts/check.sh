#!/bin/bash
# The checks that run on Linux in minutes, before a push that starts an hour of CI:
#   core     the core's tests (swift test --package-path BinnacleCore)
#   server   the harbour's server tests (node --test in server/; Node 22.13 or later)
#   types    the app and the widget extension type-checked against stand-ins for Apple's
#            frameworks (tools/typecheck/check.sh, which says what that can and can't catch)
# Usage: scripts/check.sh [core] [server] [types]   With none named, it runs all three.
# Exit status is non-zero if any check fails or can't run.
#
# Swift 6.2 is found on the PATH or at /opt/swift/swift-6.2-RELEASE-ubuntu24.04/usr/bin.
# To install it there on Ubuntu 24.04 (about 1 GB to download):
#   curl -fsSL https://download.swift.org/swift-6.2-release/ubuntu2404/swift-6.2-RELEASE/swift-6.2-RELEASE-ubuntu24.04.tar.gz \
#     | tar -xz -C /opt/swift
# (after mkdir -p /opt/swift). The toolchain also needs the packages swift.org lists for
# Ubuntu 24.04, which CI's ubuntu-24.04 runner and most cloud images already have.
set -u
cd "$(dirname "$0")/.."
if ! command -v swift >/dev/null 2>&1; then
    export PATH=/opt/swift/swift-6.2-RELEASE-ubuntu24.04/usr/bin:$PATH
fi

want=("$@")
[ ${#want[@]} = 0 ] && want=(core server types)
failed=()

for c in "${want[@]}"; do
    echo "== $c"
    case $c in
        core)
            if command -v swift >/dev/null 2>&1; then
                out=$(swift test --package-path BinnacleCore 2>&1); st=$?
                echo "$out" | grep -E 'error:|: failed \(' | head -n 40
                echo "$out" | grep -E 'Executed [0-9]+ tests' | tail -n 1
                [ $st = 0 ] || failed+=(core)
            else
                echo "No Swift toolchain: see this script's header."; failed+=(core)
            fi ;;
        server)
            if command -v node >/dev/null 2>&1; then
                out=$(cd server && node --test 2>&1); st=$?
                echo "$out" | grep -E '^not ok|^# (tests|pass|fail) '
                [ $st = 0 ] || failed+=(server)
            else
                echo "No Node: the server's tests need Node 22.13 or later."; failed+=(server)
            fi ;;
        types)
            tools/typecheck/check.sh 2>&1 | grep -E 'error:|warning: .*(Sendable|isolat|data race)|exit|failed|Type-checking'
            [ "${PIPESTATUS[0]}" = 0 ] || failed+=(types) ;;
        *)
            echo "Unknown check: $c (core, server or types)"; failed+=("$c") ;;
    esac
done

if [ ${#failed[@]} = 0 ]; then
    echo "== all passed: ${want[*]}"
else
    echo "== failed: ${failed[*]}"
    exit 1
fi
