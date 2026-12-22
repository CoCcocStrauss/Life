#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mode="${1:-smoke}"
set -- -swift-version 5 -parse-as-library -whole-module-optimization \
  -module-cache-path "${SWIFT_MODULECACHE_PATH:-$tmp/module-cache}" -target "$(uname -m)-apple-macosx15.0"

# Some Command Line Tools upgrades leave two maps defining SwiftBridging.
# Mask only an identical old definition in this compiler invocation.
maps=/Library/Developer/CommandLineTools/usr/include/swift
if [ "$(xcrun --sdk macosx --find swiftc)" = /Library/Developer/CommandLineTools/usr/bin/swiftc ] &&
   [ -f "$maps/module.modulemap" ] && [ -f "$maps/bridging.modulemap" ]; then
  sed '/^[[:space:]]*\/\//d' "$maps/module.modulemap" > "$tmp/old"
  sed '/^[[:space:]]*\/\//d' "$maps/bridging.modulemap" > "$tmp/new"
  if grep -q '^module SwiftBridging ' "$tmp/old" && cmp -s "$tmp/old" "$tmp/new"; then
    : > "$tmp/empty"
    printf '{"version":0,"overlay-relative":true,"roots":[{"type":"file","name":"%s/module.modulemap","external-contents":"empty"}]}\n' "$maps" > "$tmp/overlay.json"
    set -- "$@" -vfsoverlay "$tmp/overlay.json" -Xcc -ivfsoverlay -Xcc "$tmp/overlay.json"
  fi
fi
if [ "$mode" = "--build" ]; then
  bundle="../Life-Lab.app"
  mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
  cp Mac/Info.plist "$bundle/Contents/"
  cp Mac/Resources/Life.icns "$bundle/Contents/Resources/"
  xcrun --sdk macosx swiftc "$@" -D PROTOTYPE -D CAPTURE -D LIFE_LAB Sources/*.swift Tests/MacLab.swift -o "$bundle/Contents/MacOS/Life"
  codesign --force --sign - "$bundle"
  codesign --verify --strict --deep "$bundle"
else
  xcrun --sdk macosx swiftc "$@" -D VERIFY Sources/*.swift Tests/Smoke.swift Tests/CloudChecks.swift Tests/PortalChecks.swift -o "$tmp/LifeSmoke"
  LIFE_TEST_TMP="$tmp" NSUnbufferedIO=YES "$tmp/LifeSmoke"
fi
