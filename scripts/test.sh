#!/usr/bin/env bash
# Builds and runs unit tests on the first available iPhone simulator.
set -euo pipefail
cd "$(dirname "$0")/.."
DEVICE_ID=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
d=json.load(sys.stdin)["devices"]
ios=[(k,v) for k,v in d.items() if "iOS" in k]
ios.sort(key=lambda kv: [int(x) for x in kv[0].rsplit("iOS-",1)[1].split("-")], reverse=True)
for _,devs in ios:
    for dev in devs:
        if dev["name"].startswith("iPhone"):
            print(dev["udid"]); sys.exit()
sys.exit("no iPhone simulator found")')
echo "Using simulator $DEVICE_ID"
xcodebuild test \
  -project FamilyTree.xcodeproj \
  -scheme FamilyTree \
  -destination "id=$DEVICE_ID" \
  CODE_SIGNING_ALLOWED=NO
