#!/usr/bin/env bash
# Takes App Store screenshots in the simulator with a sample family.
# Output: fastlane/screenshots/<locale>/<device>-<nn>-<screen>.png
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=fastlane/screenshots
# iPhone Duo is not known to fastlane deliver yet; fastlane/asc_setup.rb uploads these.
DUO_OUT=fastlane/screenshots_duo
DERIVED=build/screens
rm -rf "$OUT" "$DUO_OUT"
mkdir -p "$OUT" "$DUO_OUT"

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

# Runs a command with a time limit in seconds (macOS has no `timeout`).
limit() { local secs=$1; shift; perl -e 'alarm shift; exec @ARGV' "$secs" "$@"; }
log() { echo "[$(date +%H:%M:%S)] $*"; }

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
# iPhone Duo, outer display (1398x2034). Optional: skipped if the runtime has no Duo.
DUO=$(pick '^iPhone Duo' || true)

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

# Prints the id of the simulator display that is the given number of pixels wide.
display_with_width() {
  limit 120 xcrun simctl io "$1" enumerate 2>/dev/null | python3 -c '
import re,sys
width=sys.argv[1]
text=sys.stdin.read()
print(text, file=sys.stderr)
blocks=re.split(r"\n(?=\S)", text)
for block in blocks:
    if re.search(r"\b" + width + r"\b", block):
        m=re.search(r"[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}", block)
        if m: print(m.group(0)); break
' "$2"
}

DEVICES=("iphone|$IPHONE" "ipad|$IPAD")
if [ -n "$DUO" ]; then DEVICES+=("duo|$DUO"); else echo "::warning::No iPhone Duo simulator, skipping Duo screenshots"; fi

shoot_device() {
  local kind=$1 udid=$2
  log "Booting $kind ($udid)"
  limit 600 xcrun simctl bootstatus "$udid" -b || return 1
  limit 120 xcrun simctl ui "$udid" appearance light || true
  limit 120 xcrun simctl status_bar "$udid" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100 || true
  limit 900 xcrun simctl install "$udid" "$APP" || return 1
  base=$OUT
  display_args=()
  if [ "$kind" = duo ]; then
    base=$DUO_OUT
    outer=$(display_with_width "$udid" 1398 || true)
    [ -n "$outer" ] && display_args=(--display="$outer")
  fi
  for lang in "${LANGS[@]}"; do
    IFS='|' read -r store_locale apple_lang apple_locale <<<"$lang"
    mkdir -p "$base/$store_locale"
    n=1
    for screen in "${SCREENS[@]}"; do
      name=${screen%%|*}; args=${screen#*|}
      limit 120 xcrun simctl terminate "$udid" "$BUNDLE_ID" 2>/dev/null || true
      # shellcheck disable=SC2086
      limit 300 xcrun simctl launch "$udid" "$BUNDLE_ID" -demo YES $args \
        -AppleLanguages "($apple_lang)" -AppleLocale "$apple_locale" >/dev/null || return 1
      sleep 7
      file="$base/$store_locale/${kind}-0${n}-${name}.png"
      limit 180 xcrun simctl io "$udid" screenshot --type=png ${display_args[@]+"${display_args[@]}"} "$file" >/dev/null || return 1
      log "Saved $file"
      n=$((n + 1))
    done
  done
  limit 60 xcrun simctl shutdown "$udid" || true
}

for entry in "${DEVICES[@]}"; do
  kind=${entry%%|*}; udid=${entry#*|}
  if ! shoot_device "$kind" "$udid"; then
    if [ "$kind" = duo ]; then
      echo "::warning::iPhone Duo screenshots failed, skipping them"; rm -rf "$DUO_OUT"; mkdir -p "$DUO_OUT"
      limit 60 xcrun simctl shutdown "$udid" || true
    else
      echo "::error::Screenshots failed on $kind"; exit 1
    fi
  fi
done

# Check sizes so a wrong capture fails here and not in App Store Connect.
for f in "$OUT"/*/*.png "$DUO_OUT"/*/*.png; do
  [ -e "$f" ] || continue
  w=$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')
  h=$(sips -g pixelHeight "$f" | awk '/pixelHeight/ {print $2}')
  echo "$f ${w}x${h}"
  case "${w}x${h}" in
    1320x2868|1290x2796|2064x2752|2048x2732|1398x2034|2007x2853) ;;
    *)
      if [[ "$f" == "$DUO_OUT"/* ]]; then
        echo "::warning::Unexpected iPhone Duo size ${w}x${h}, dropping Duo screenshots"; rm -rf "$DUO_OUT"; mkdir -p "$DUO_OUT"
      else
        echo "::error::Unexpected screenshot size ${w}x${h} for $f"; exit 1
      fi ;;
  esac
done
