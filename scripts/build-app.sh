#!/bin/bash
# Builds dist/HourlyChime.app and the release zip. Usage: scripts/build-app.sh [version]
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:-1.0.4}"
APP="dist/HourlyChime.app"

rm -rf dist
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# One build per chip, then join them so the app runs on Apple silicon and Intel.
# Each build is copied out right away: newer SwiftPM writes both to the same path.
SLICES=()
for arch in arm64 x86_64; do
  swift build -c release --product HourlyChime --triple "$arch-apple-macosx13.0"
  cp "$(swift build -c release --triple "$arch-apple-macosx13.0" --show-bin-path)/HourlyChime" "dist/HourlyChime-$arch"
  SLICES+=("dist/HourlyChime-$arch")
done
lipo -create "${SLICES[@]}" -output "$APP/Contents/MacOS/HourlyChime"
rm "${SLICES[@]}"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>HourlyChime</string>
  <key>CFBundleIdentifier</key><string>com.abhishek.hourlychime</string>
  <key>CFBundleName</key><string>Hourly Chime</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP"
ditto -c -k --keepParent "$APP" "dist/HourlyChime-v$VERSION-macOS.zip"
echo "Built $APP and dist/HourlyChime-v$VERSION-macOS.zip"
