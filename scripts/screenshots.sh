#!/usr/bin/env bash
# Take demo-mode screenshots of every screen on one simulator.
#
#   scripts/screenshots.sh <simulator-udid> <path/to/Binnacle.app> <out-dir> [content-size]
#
# content-size is optional and takes simctl's Dynamic Type names, for example
# "large" (the default size) or "accessibility-extra-large".
# SETTLE sets the seconds to wait before each shot (default 8).
set -eo pipefail

UDID=$1
APP=$2
OUT=$3
SIZE=$4
BUNDLE_ID=${BUNDLE_ID:-com.example.binnacle}
SETTLE=${SETTLE:-8}

if [ -z "$UDID" ] || [ -z "$APP" ] || [ -z "$OUT" ]; then
  echo "usage: $0 <simulator-udid> <path/to/Binnacle.app> <out-dir> [content-size]" >&2
  exit 64
fi

mkdir -p "$OUT"
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl status_bar "$UDID" override --time 21:41 \
  --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
if [ -n "$SIZE" ]; then
  xcrun simctl ui "$UDID" content_size "$SIZE"
fi
xcrun simctl install "$UDID" "$APP"
xcrun simctl privacy "$UDID" grant location "$BUNDLE_ID" 2>/dev/null || true

shoot () {
  local name=$1
  shift
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$BUNDLE_ID" -demo "$@" >/dev/null
  sleep "$SETTLE"
  xcrun simctl io "$UDID" screenshot "$OUT/$name.png" >/dev/null
  echo "$OUT/$name.png"
}

shoot compass
for screen in arrival logbook award settings onboarding; do
  shoot "$screen" -screen "$screen"
done

xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
