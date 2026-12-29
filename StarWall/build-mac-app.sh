#!/bin/sh
set -eu
cd "$(dirname "$0")"
swift build -c release
APP="dist/Star Wall.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/StarWall "$APP/Contents/MacOS/StarWall"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Star Wall</string>
<key>CFBundleDisplayName</key><string>Star Wall</string>
<key>CFBundleIdentifier</key><string>org.example.starwall</string>
<key>CFBundleExecutable</key><string>StarWall</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>10.15</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
printf 'Created %s\n' "$APP"