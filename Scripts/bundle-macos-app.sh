#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="AirPortExpress"
PRODUCT_NAME="AirPortExpressApp"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "Building $PRODUCT_NAME (release, arm64)..."
cd "$ROOT_DIR"
if [[ -z "${DEVELOPER_DIR:-}" && -d "/Applications/Xcode.app/Contents/Developer" ]]; then
    export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
fi
swift build -c release --product "$PRODUCT_NAME"

BIN_PATH="$(swift build -c release --show-bin-path)/$PRODUCT_NAME"
if [[ ! -x "$BIN_PATH" ]]; then
    echo "Error: Built executable not found at $BIN_PATH" >&2
    exit 1
fi

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

cat > "$CONTENTS_DIR/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>AirPortExpress</string>
    <key>CFBundleIdentifier</key>
    <string>com.airportexpress.utility</string>
    <key>CFBundleName</key>
    <string>AirPortExpress</string>
    <key>CFBundleDisplayName</key>
    <string>AirPortExpress</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>26.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSLocalNetworkUsageDescription</key>
    <string>AirPortExpress discovers and manages AirPort base stations and AirPlay 2 devices on your local network.</string>
    <key>NSBonjourServices</key>
    <array>
        <string>_airport._tcp</string>
        <string>_airplay._tcp</string>
        <string>_raop._tcp</string>
    </array>
</dict>
</plist>
PLIST

echo "Verifying binary links (no private frameworks)..."
LINKED="$(otool -L "$MACOS_DIR/$APP_NAME")"
echo "$LINKED"
if echo "$LINKED" | grep -q "/System/Library/PrivateFrameworks"; then
    echo "Error: Binary links against a private Apple framework." >&2
    exit 1
fi

echo "Bundle created successfully at $APP_BUNDLE"
