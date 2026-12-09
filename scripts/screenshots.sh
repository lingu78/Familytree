#!/usr/bin/env bash
# Takes App Store screenshots in the simulator with a sample family.
# Output: fastlane/screenshots/<locale>/<device>-<nn>-<screen>.png
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=fastlane/screenshots
DERIVED=build/screens
rm -rf "$OUT"
mkdir -p "$OUT"

xcodebuild build \
  -project FamilyTree.xcodeproj \
  -scheme FamilyTree \
  -configuration Debug \
  -destination "generic/platform=iOS Simulator" \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO | tail -5
APP=$(find "$DERIVED/Build/Products/Debug-iphonesimulator" -maxdepth 1 -name "*.app" | head -1)
BUNDLE_ID=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Info.plist")
echo "Built $APP ($BUNDLE_ID)"

# Picks the newest simulator whose name matches a pattern.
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
print(best[2]); print(best[1], file=sys.stderr)' "$1"
}

# 6.9" iPhone (1320x2868) and 13" iPad (2064x2752) are the sizes App Store Connect requires.
IPHONE=$(pick '^iPhone \d+ Pro Max$')
IPAD=$(pick '^iPad Pro 13')

# screen name | launch arguments
SCREENS=(
  "tree|-demoTab tree"
  "person|-demoTab tree -demoPerson grandmother"
  "family|-demoTab family"
  "quests|-demoTab quests"
  "profile|-demoTab me"
)
# App Store locale | language | locale
LANGS=(
  "sv|sv|sv_SE"
  "no|nb|nb_NO"
  "en-US|en|en_US"
)

for entry in "iphone|$IPHONE" "ipad|$IPAD"; do
  kind=${entry%%|*}; udid=${entry#*|}
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b
  xcrun simctl ui "$udid" appearance light || true
  xcrun simctl status_bar "$udid" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100 || true
  xcrun simctl install "$udid" "$APP"
  for lang in "${LANGS[@]}"; do
    IFS='|' read -r store_locale apple_lang apple_locale <<<"$lang"
    mkdir -p "$OUT/$store_locale"
    n=1
    for screen in "${SCREENS[@]}"; do
      name=${screen%%|*}; args=${screen#*|}
      xcrun simctl terminate "$udid" "$BUNDLE_ID" 2>/dev/null || true
      # shellcheck disable=SC2086
      xcrun simctl launch "$udid" "$BUNDLE_ID" -demo YES $args \
        -AppleLanguages "($apple_lang)" -AppleLocale "$apple_locale" >/dev/null
      sleep 7
      file="$OUT/$store_locale/${kind}-0${n}-${name}.png"
      xcrun simctl io "$udid" screenshot --type=png "$file" >/dev/null
      echo "Saved $file"
      n=$((n + 1))
    done
  done
  xcrun simctl shutdown "$udid" || true
done
