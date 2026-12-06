#!/bin/sh
# Builds the Debug app and screenshots each fixed screen (see BookWorm/UICapture.swift).
# Usage: scripts/capture-ui.sh <output-dir> [simulator-udid]
set -eu
OUT=${1:?output dir}
UDID=${2:-EDD9B083-63F1-44E6-9A7B-0A6964CC2561}
SCREENS="${SCREENS:-discover discover-bottom genre saved saved-empty search search-results detail detail-classic reader contents signin signin-error sell sell-empty picker composer buy buy-empty buy-error listing cart cart-empty}"
cd "$(dirname "$0")/.."
mkdir -p DerivedData
xcodebuild -project BookWorm.xcodeproj -scheme BookWorm -configuration Debug \
  -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath DerivedData build \
  >DerivedData/capture-build.log 2>&1 || { grep -E "error:" DerivedData/capture-build.log >&2; exit 1; }
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl install "$UDID" DerivedData/Build/Products/Debug-iphonesimulator/BookWorm.app
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
mkdir -p "$OUT"; rm -f "$OUT"/[0-9][0-9]-*.jpg
n=1
for screen in $SCREENS; do
  xcrun simctl launch --terminate-running-process "$UDID" bookworm.BookWorm -UICapture "$screen" -reader.serif YES -reader.fontSize 19 >/dev/null
  sleep "${CAPTURE_WAIT:-6}"
  xcrun simctl io "$UDID" screenshot --type=jpeg "$OUT/$(printf %02d $n)-$screen.jpg" >/dev/null 2>&1
  sips -Z 1400 "$OUT/$(printf %02d $n)-$screen.jpg" >/dev/null
  n=$((n + 1))
done
xcrun simctl terminate "$UDID" bookworm.BookWorm >/dev/null 2>&1 || true
ls "$OUT" | wc -l | tr -d ' '
