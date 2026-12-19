#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
xcrun --sdk macosx swiftc -swift-version 5 -parse-as-library -D VERIFY Sources/*.swift Tests/Smoke.swift -o "$tmp/LifeSmoke"
"$tmp/LifeSmoke"
