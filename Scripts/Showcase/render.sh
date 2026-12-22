#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
work="$(mktemp -d)"
mkdir -p "$work/shots" "$work/boards" "$work/output"
cp Scripts/Showcase/story.json "$work/story.json"
set -- -swift-version 5 -parse-as-library -module-cache-path "$work/modules" -target "$(uname -m)-apple-macosx15.0"
xcrun --sdk macosx swiftc "$@" -whole-module-optimization -D PROTOTYPE -D CAPTURE Sources/*.swift Scripts/Showcase/Capture.swift -o "$work/capture"
xcrun --sdk macosx swiftc "$@" Scripts/Showcase/Boards.swift -o "$work/compose"
"$work/capture" "$work/shots" -AppleLanguages '(en)' -AppleLocale en_US
"$work/compose" "$work/shots" "$work/boards"
python3 Scripts/Showcase/Publish.py "$work/shots" "$work/boards" "$work/output"
printf 'Gallery saved to %s\n' "$work/output/Showcase/index.html"
