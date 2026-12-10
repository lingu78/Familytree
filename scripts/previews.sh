#!/usr/bin/env bash
# Records App Store preview videos of the automatic demo tour in the simulator.
# Output: fastlane/previews/<locale>/<iphone|ipad>.mp4 (886x1920 and 1200x1600, 30 fps, silent stereo audio)
# Run after scripts/screenshots.sh, which builds the app.
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=fastlane/previews
RAW=build/previews
rm -rf "$OUT" "$RAW"
mkdir -p "$OUT" "$RAW"

command -v ffmpeg >/dev/null || brew install ffmpeg >/dev/null

APP=$(find build/screens/Build/Products/Debug-iphonesimulator -maxdepth 1 -name "*.app" | head -1)
[ -n "$APP" ] || { echo "::error::Run scripts/screenshots.sh first"; exit 1; }
BUNDLE_ID=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Info.plist")

limit() { local secs=$1; shift; perl -e 'alarm shift; exec @ARGV' "$secs" "$@"; }
log() { echo "[$(date +%H:%M:%S)] $*"; }

pick() {
  xcrun simctl list devices available -j | python3 -c '
import json,re,sys
pattern=re.compile(sys.argv[1])
d=json.load(sys.stdin)["devices"]
def version(key):
    m = re.search(r"iOS-(\d+)(?:-(\d+))?", key)
    return (int(m.group(1)), int(m.group(2) or 0)) if m else (0, 0)
best=None
for key,devs in d.items():
    if "iOS" not in key: continue
    for dev in devs:
        if pattern.search(dev["name"]):
            cand=(version(key), dev["name"], dev["udid"])
            if best is None or cand > best: best=cand
if not best: sys.exit("no simulator matches " + sys.argv[1])
print(best[2])' "$1"
}

LANGS=("sv|sv|sv_SE" "no|nb|nb_NO" "en-US|en|en_US")
DEVICES=("iphone|$(pick '^iPhone \d+ Pro Max$')|886|1920" "ipad|$(pick '^iPad Pro 13')|1200|1600")

for entry in "${DEVICES[@]}"; do
  IFS='|' read -r kind udid width height <<<"$entry"
  log "Booting $kind"
  limit 600 xcrun simctl bootstatus "$udid" -b
  limit 120 xcrun simctl ui "$udid" appearance light || true
  limit 120 xcrun simctl status_bar "$udid" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100 || true
  limit 900 xcrun simctl install "$udid" "$APP"
  for lang in "${LANGS[@]}"; do
    IFS='|' read -r store_locale apple_lang apple_locale <<<"$lang"
    mkdir -p "$OUT/$store_locale"
    raw="$RAW/$kind-$store_locale.mov"
    limit 120 xcrun simctl terminate "$udid" "$BUNDLE_ID" 2>/dev/null || true
    # Warm launch so the recording starts on a seeded screen, not the launch screen.
    limit 300 xcrun simctl launch "$udid" "$BUNDLE_ID" -demo YES -AppleLanguages "($apple_lang)" -AppleLocale "$apple_locale" >/dev/null
    sleep 5
    limit 120 xcrun simctl terminate "$udid" "$BUNDLE_ID" 2>/dev/null || true
    xcrun simctl io "$udid" recordVideo --codec=h264 --force "$raw" &
    rec=$!
    sleep 2
    limit 300 xcrun simctl launch "$udid" "$BUNDLE_ID" -demo YES -demoTour YES \
      -AppleLanguages "($apple_lang)" -AppleLocale "$apple_locale" >/dev/null
    sleep 25
    kill -INT "$rec"; wait "$rec" || true
    file="$OUT/$store_locale/$kind.mp4"
    # Skip the launch, keep about 22 seconds (App Store allows 15-30).
    ffmpeg -loglevel error -y -ss 2.5 -t 22 -i "$raw" \
      -f lavfi -i anullsrc=channel_layout=stereo:sample_rate=44100 \
      -vf "scale=${width}:${height}:force_original_aspect_ratio=increase,crop=${width}:${height},fps=30,format=yuv420p" \
      -c:v libx264 -profile:v high -level 4.0 -b:v 10M -maxrate 12M -bufsize 20M \
      -c:a aac -b:a 256k -ar 44100 -ac 2 -shortest -movflags +faststart "$file"
    dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$file")
    log "Saved $file (${dur}s, ${width}x${height})"
    awk -v d="$dur" 'BEGIN { exit !(d >= 15 && d <= 30) }' || { echo "::error::$file is ${dur}s, must be 15-30"; exit 1; }
  done
  limit 60 xcrun simctl shutdown "$udid" || true
done
