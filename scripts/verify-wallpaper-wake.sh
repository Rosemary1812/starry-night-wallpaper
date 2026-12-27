#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# Use the test entry point and keep the extension log out of the user's Documents.
cp WallpaperExtension/*.swift "$tmp/"
sed -i '' '/^@main$/d' "$tmp/PhospheneExtension.swift"
sed -i '' 's|FileManager.default.homeDirectoryForCurrentUser|URL(fileURLWithPath: #filePath).deletingLastPathComponent()|g' "$tmp/Logging.swift"
xcrun swiftc -j 3 -swift-version 6 -parse-as-library -module-name StarryWallpaper \
  -module-cache-path "$PWD/.module-cache" -target arm64-apple-macos26.0 \
  -import-objc-header WallpaperExtension/WallpaperExtension-Bridging-Header.h \
  "$tmp"/*.swift Tests/WallpaperWakeTests.swift -o "$tmp/test"
"$tmp/test"
