#!/bin/bash
# Run against an installed Debug build on an idle iPhone simulator.
set -euo pipefail
cd "$(dirname "$0")/.."
id="${1:?Pass the simulator UDID}"
lang="${2:-en}"
bundle="$(xcodebuild -project PingMo.xcodeproj -target PingMo -configuration Debug -sdk iphonesimulator -showBuildSettings | awk '$1 == "PRODUCT_BUNDLE_IDENTIFIER" {print $3}')"
test -n "$bundle"
out="Preview/0.5/$lang"
mkdir -p "$out"
capture() {
    local name="$1"
    shift
    xcrun simctl launch --terminate-running-process "$id" "$bundle" "-lang=$lang" "$@"
    sleep 3.3
    xcrun simctl io "$id" screenshot "$out/$name.png"
}
capture 01-Titan -chapter=8
capture 02-Dig -play -dig
capture 03-Atelier -gear
capture 04-Habitat -habitat
capture 05-Tour -journey
capture 06-Training -training
capture 07-Camp
capture 08-Buddies -crew
capture 09-Rush -rush
capture 10-Settings -option
