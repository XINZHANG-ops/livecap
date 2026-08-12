#!/bin/bash
set -e
cd "$(dirname "$0")"

SRC="Engine.swift App.swift"
BIN=livecap
APP=LiveCap.app

swiftc -O -parse-as-library $SRC -o $BIN

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/LiveCap"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>LiveCap</string>
  <key>CFBundleDisplayName</key><string>LiveCap</string>
  <key>CFBundleIdentifier</key><string>com.xinzhang.livecap</string>
  <key>CFBundleExecutable</key><string>LiveCap</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
  <key>LSUIElement</key><true/>
  <key>NSMicrophoneUsageDescription</key>
  <string>LiveCap listens to your microphone to caption and translate what you say.</string>
  <key>NSSpeechRecognitionUsageDescription</key>
  <string>LiveCap transcribes your speech on-device to produce live captions.</string>
</dict>
</plist>
PLIST

codesign --force --sign - --identifier com.xinzhang.livecap "$APP" 2>/dev/null
echo "built: $BIN (headless) and $APP"
