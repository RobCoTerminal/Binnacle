#!/usr/bin/env bash
# Take demo-mode screenshots of every screen on one simulator.
#
#   scripts/screenshots.sh <simulator-udid> <path/to/Binnacle.app> <out-dir> [content-size]
#
# content-size is optional and takes simctl's Dynamic Type names, for example
# "large" (the default size) or "accessibility-extra-large".
# SETTLE sets the seconds to wait before each shot (default 8), and FIRST_WAIT
# the seconds more before the first shot where this script boots the
# simulator itself (default 6).
#
# SHOTS chooses the shots, separated by spaces, in order. Each is saved as
# <name>.png. "compass" is the compass screen under the demo's night sky,
# "compass-<sky>" is the compass screen with -sky <sky> (day or dusk), and
# any other name opens that screen with -screen <name>. The default is
#   compass arrival logbook award settings onboarding
# "compass-north", "compass-road" and "compass-estimates" are the compass with
# -needle north, -passage road and -routes off; "switches-north" opens the
# board with -needle north -passage road. "switches", "passenger" and "terms"
# open those screens with -screen.
# "compass-sounding" and "compass-again" hold the demo's survey at 3 of 7
# (-survey sounding|again): before the first bearing, and with a pub on the plate.
# "compass-approximate" is the compass as with Precise Location off
# (-accuracy reduced): the status line offers to turn it on.
# "icon-whole", "icon-card" and "icon-close" are the app icon's sources: the
# compass alone under the day sky (-screen icon -icon <name> -sky day), each
# also cropped to the screen's middle square at 1024 x 1024 px as
# <name>-square.png, with sips.
# "widgets" is the Almanac widget's faces on the Home Screen (-screen widgets),
# "widgets-lock" and "widgets-tinted" its Lock Screen faces and its tinted,
# no-position and iPhone SE faces (-widgets lock|tinted): a simulator can't
# place a real widget from the command line.
# "award-day" is the award sheet by daylight, "keepsake-post" the keepsake
# sheet in the 4:5 format, "rendezvous" the Rendezvous sheet for the demo's
# nearest pub, and "cards" launches with -export-cards and copies the
# exported PNGs into <out-dir>/cards/ (cards.png itself is only the compass
# behind them): every share card in both formats, the fit cards and the
# compass probe pair, named {story|post}-{name}.png (ShareCards.exportForCI
# lists them). "cards-code" does the same with -art code, into
# <out-dir>/cards-code/: the cards with every keepsake code-drawn, the
# fallback. "promotion", "keepsake" and "specimens" open those
# screens with -screen.
# "art-probe" opens the generated keepsakes' probe (-screen art-probe): how the shader
# gets its colour and its normal map, its identity under the studio light, and four
# fixed lights (KeepsakeProbe.swift says how to read it).
# "<screen>-code" (specimens-code, logbook-code...) opens that screen with -art code:
# every keepsake code-drawn, as before the generated set, beside the plain shot. For
# runs by hand: CI's lists don't use it.
# "<screen>-type-<pairing>" (settings-type-now, switches-type-b, logbook-type-now...)
# opens that screen with -screen <screen> -type <pairing>: now, the system's
# type the app had before Suffix Serif, or the type study's pairings a, b and
# c, for comparing with the plain shot of the same screen in Suffix.
# "compass-type-<pairing>" is the compass itself (the app opens nothing for
# -screen compass).
# The harbour's shots (docs/social.md), on its demo data (-harbour demo, or
# riding: at anchor with the riding light up; demo only, never saved):
# "harbour-compass" is the compass with the lantern and the plate's harbour
# row, "harbour-arrival" the arrival screen with Drop anchor, "harbour-sheet"
# the harbour sheet, "harbour-you" the sheet at its You section (riding),
# "harbour-join" the join card (no -harbour: as before joining),
# "harbour-aboard" bring aboard at the compared words, "harbour-settings"
# Settings with the joined Harbour section, and "harbour-stand" the riding
# light's stand view (riding, the demo phone lying face up; it shows after
# 3 s still). They start "harbour-" because "compass-harbour" would be read
# as a sky.
#
# LAUNCH_ARGS adds launch arguments to every shot, after -demo and the shot's
# own (so the shot's own win), split on spaces. For example, the compass and
# the arrival screen by daylight:
#   SHOTS="compass arrival" LAUNCH_ARGS="-sky day" scripts/screenshots.sh ...
set -eo pipefail

UDID=$1
APP=$2
OUT=$3
SIZE=$4
BUNDLE_ID=${BUNDLE_ID:-com.example.binnacle}
SETTLE=${SETTLE:-8}
# The first launch on a simulator just booted comes up slowest: on the Pro
# Max in run 50366107284 the plate's first cross-fade had only begun at 8 s.
# Claude's default.
FIRST_WAIT=${FIRST_WAIT:-6}
SHOTS=${SHOTS:-compass arrival logbook award settings onboarding}

if [ -z "$UDID" ] || [ -z "$APP" ] || [ -z "$OUT" ]; then
  echo "usage: $0 <simulator-udid> <path/to/Binnacle.app> <out-dir> [content-size]" >&2
  exit 64
fi

read -r -a SHOT_NAMES <<< "$SHOTS" || true
read -r -a EXTRA_ARGS <<< "${LAUNCH_ARGS:-}" || true

mkdir -p "$OUT"
# simctl boot fails where the simulator is already booted.
if xcrun simctl boot "$UDID" 2>/dev/null; then first_launch=1; else first_launch=0; fi
xcrun simctl bootstatus "$UDID" -b >/dev/null
# The clock matches the demo's sky: 21:41 for its night, 12:50 for -sky day
# and 16:01 for -sky dusk (simctl has refused every form of 16:00 it was
# given, and only those times end in :00). Every flag goes in each call, so nothing depends on
# whether simctl's overrides add up. The status bar is only cosmetic, so a
# failed override is a warning, not a failed run.
status_bar () {
  local t h12
  # simctl has refused "16:00", and "2026-12-11T16:00:00Z", as a "non-ISO
  # date/time string" while taking "12:50" and "21:41". So try the time as
  # given, then as an ISO string with an offset, then in the 12-hour form the
  # simulator's clock shows anyway.
  # The carrier's name is left empty, as the 17 Pro shows none and the SE's
  # classic bar showed "Carrier" (run 50274972688); if simctl won't take that,
  # the rest goes on without it.
  h12=$(( (10#${1%%:*} + 11) % 12 + 1 )):${1##*:}
  for t in "$1" "2026-12-11T$1:00+00:00" "$h12"; do
    xcrun simctl status_bar "$UDID" override --time "$t" --operatorName '' \
      --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 && return
    xcrun simctl status_bar "$UDID" override --time "$t" \
      --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 && return
  done
  return 1
}
status_bar 21:41 || echo "::warning::status bar override failed"
if [ -n "$SIZE" ]; then
  xcrun simctl ui "$UDID" content_size "$SIZE"
fi
xcrun simctl install "$UDID" "$APP"
xcrun simctl privacy "$UDID" grant location "$BUNDLE_ID" 2>/dev/null || true

# Whether a pid from simctl launch is a running process; false for no pid.
running () {
  case $1 in
    ''|*[!0-9]*) return 1 ;;
  esac
  kill -0 "$1" 2>/dev/null
}

shoot () {
  local name=$1 sky='' prev='' arg pid
  shift
  # The sky the app will use: the first -sky, as the app reads it.
  for arg in "$@" ${EXTRA_ARGS[@]+"${EXTRA_ARGS[@]}"}; do
    if [ "$prev" = -sky ] && [ -z "$sky" ]; then sky=$arg; fi
    prev=$arg
  done
  case $sky in
    day) status_bar 12:50 || echo "::warning::status bar clock 12:50 failed for $name" ;;
    dusk) status_bar 16:01 || echo "::warning::status bar clock 16:01 failed for $name" ;;
    *) status_bar 21:41 || echo "::warning::status bar clock 21:41 failed for $name" ;;
  esac
  # Now and then the shot comes back blank: black (twice in the first 700
  # or so shots, by 11 December, a 55 KB file each time), or the launch
  # screen's dark field under the status bar (run 49659772876's first shot,
  # 74 KB, still so about 16 s after the first launch since the install).
  # The smallest real shot is over 700 KB.
  # Take it again, twice at most; if it's still blank and the app is still
  # running, launch it again once and do the same, before calling it. A
  # crashed app isn't launched again: the check below reports it.
  local launches=0 tries
  while :; do
    xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
    # The app reads the first of a repeated flag, so the shot's own come first.
    # simctl prints "<bundle-id>: <pid>"; the pid is a process on this Mac.
    pid=$(xcrun simctl launch "$UDID" "$BUNDLE_ID" -demo "$@" ${EXTRA_ARGS[@]+"${EXTRA_ARGS[@]}"} | awk '{print $NF}')
    launches=$((launches + 1))
    sleep "$SETTLE"
    if [ "$first_launch" = 1 ]; then
      first_launch=0
      sleep "$FIRST_WAIT"
    fi
    xcrun simctl io "$UDID" screenshot "$OUT/$name.png" >/dev/null
    tries=0
    while [ "$(wc -c < "$OUT/$name.png")" -lt 200000 ] && [ "$tries" -lt 2 ]; do
      tries=$((tries + 1))
      sleep 3
      xcrun simctl io "$UDID" screenshot "$OUT/$name.png" >/dev/null
    done
    if [ "$(wc -c < "$OUT/$name.png")" -ge 200000 ] || [ "$launches" -ge 2 ] || ! running "$pid"; then
      break
    fi
    echo "::notice title=Blank screenshot::$OUT/$name.png looked blank with the app running, so it was launched again"
  done
  if [ "$(wc -c < "$OUT/$name.png")" -lt 200000 ]; then
    if [ "$launches" -ge 2 ]; then
      echo "::warning title=Blank screenshot::$OUT/$name.png still looks blank after a second launch, with two retakes after each"
    else
      echo "::warning title=Blank screenshot::$OUT/$name.png still looks blank after two retakes"
    fi
  fi
  # A screenshot succeeds whatever is on screen, so check the app is still
  # running: a crash would otherwise leave a home-screen picture and a green run.
  case $pid in
    ''|*[!0-9]*) echo "::warning::simctl launch gave no pid for $name, so it wasn't checked for a crash" ;;
    *)
      if ! kill -0 "$pid" 2>/dev/null; then
        echo "::error title=App not running::Binnacle quit or crashed before $OUT/$name.png (-demo${*:+ $*})"
        cp ~/Library/Logs/DiagnosticReports/Binnacle*.ips "$OUT"/ 2>/dev/null || true
        exit 1
      fi
      ;;
  esac
  echo "$OUT/$name.png"
}

# The screen's middle square of a shot, at 1024 x 1024 px, beside it as
# <name>-square.png: an icon's source. A failed crop is a warning.
square_icon () {
  local file=$1 square=${1%.png}-square.png width
  width=$(sips -g pixelWidth "$file" | awk '/pixelWidth/ {print $2}')
  if [ -n "$width" ] \
    && sips --cropToHeightWidth "$width" "$width" "$file" --out "$square" >/dev/null \
    && sips -z 1024 1024 "$square" >/dev/null; then
    echo "$square"
  else
    echo "::warning::couldn't crop $file to a square"
  fi
}

# Empties the app's exported cards before a launch that writes them, so
# nothing from an earlier launch (cards before cards-code) is copied and
# copy_cards waits for this launch's own export. The app empties the folder
# too (ShareCards.exportForCI), for runs by hand.
clear_cards () {
  local data
  if data=$(xcrun simctl get_app_container "$UDID" "$BUNDLE_ID" data); then
    rm -rf "$data/Library/Caches/Cards"
  fi
}

# The cards -export-cards wrote, as files, into <dest>: the real 1080 x 1920
# and 1080 x 1350 PNGs, not screenshots of them. The app draws one card a
# turn after launch and writes export-done after the last
# (ShareCards.exportDone), so this waits for that, 120 s at most (Claude's
# default). A failed copy, or an export that didn't finish, is a warning;
# CI's "Check the share cards" step counts them.
copy_cards () {
  local dest=$1 data waited=0
  if ! data=$(xcrun simctl get_app_container "$UDID" "$BUNDLE_ID" data); then
    echo "::warning::no app container to copy cards from ($BUNDLE_ID)"
    return 0
  fi
  local cards="$data/Library/Caches/Cards"
  while [ ! -f "$cards/export-done" ] && [ "$waited" -lt 120 ]; do
    sleep 1
    waited=$((waited + 1))
  done
  if [ -f "$cards/export-done" ]; then
    echo "card export finished ${waited}s after the shot"
  else
    echo "::warning::the card export hadn't finished 120 s after the shot; copying what there is"
  fi
  if mkdir -p "$dest" && cp "$cards/"*.png "$dest/"; then
    ls "$dest"
  else
    echo "::warning::no exported cards to copy from $BUNDLE_ID"
  fi
}

for shot in ${SHOT_NAMES[@]+"${SHOT_NAMES[@]}"}; do
  case $shot in
    compass) shoot "$shot" ;;
    # Before compass-*, which would read compass-type-a's suffix as a sky.
    *-type-*) shoot "$shot" -screen "${shot%-type-*}" -type "${shot##*-type-}" ;;
    # Before *-code, which would open -screen cards.
    cards-code) clear_cards; shoot "$shot" -export-cards -art code; copy_cards "$OUT/cards-code" ;;
    # Before compass-*, as above.
    *-code) shoot "$shot" -screen "${shot%-code}" -art code ;;
    compass-north) shoot "$shot" -needle north ;;
    compass-road) shoot "$shot" -passage road ;;
    compass-estimates) shoot "$shot" -routes off ;;
    # Before compass-*, which would read the suffix as a sky.
    compass-sounding) shoot "$shot" -survey sounding ;;
    compass-again) shoot "$shot" -survey again ;;
    compass-approximate) shoot "$shot" -accuracy reduced ;;
    icon-*) shoot "$shot" -screen icon -icon "${shot#icon-}" -sky day && square_icon "$OUT/$shot.png" ;;
    # In British English, so the faces' times are on the 24-hour clock, as
    # on the owner's phone (the simulator's own clock is 12-hour).
    widgets) shoot "$shot" -screen widgets -AppleLocale en_GB ;;
    widgets-*) shoot "$shot" -screen widgets -widgets "${shot#widgets-}" -AppleLocale en_GB ;;
    compass-*) shoot "$shot" -sky "${shot#compass-}" ;;
    switches-north) shoot "$shot" -screen switches -needle north -passage road ;;
    award-day) shoot "$shot" -screen award -sky day ;;
    keepsake-post) shoot "$shot" -screen keepsake -format post ;;
    cards) clear_cards; shoot "$shot" -export-cards; copy_cards "$OUT/cards" ;;
    harbour-compass) shoot "$shot" -harbour demo ;;
    harbour-arrival) shoot "$shot" -screen arrival -harbour demo ;;
    harbour-sheet) shoot "$shot" -screen harbour -harbour demo ;;
    harbour-you) shoot "$shot" -screen harbour-you -harbour riding ;;
    harbour-join) shoot "$shot" -screen harbour-join ;;
    harbour-aboard) shoot "$shot" -screen bring-aboard -harbour demo ;;
    harbour-settings) shoot "$shot" -screen settings -harbour demo ;;
    harbour-stand) shoot "$shot" -screen riding-light -harbour riding ;;
    *) shoot "$shot" -screen "$shot" ;;
  esac
done

xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
