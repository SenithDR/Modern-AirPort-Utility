#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Tarmac"
PRODUCT_NAME="Tarmac"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICON_PATH="$ROOT_DIR/Assets/AppIcon.icns"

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

rm -rf "$APP_BUNDLE" "$BUILD_DIR/AirPortExpress.app"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

if [[ -f "$ICON_PATH" ]]; then
    cp "$ICON_PATH" "$RESOURCES_DIR/AppIcon.icns"
fi
if [[ -f "$ROOT_DIR/Assets/AppIcon.png" ]]; then
    if command -v sips >/dev/null 2>&1; then
        sips -z 512 512 "$ROOT_DIR/Assets/AppIcon.png" --out "$RESOURCES_DIR/AppIcon.png" >/dev/null
        sips -z 180 180 "$ROOT_DIR/Assets/AppIcon.png" --out "$RESOURCES_DIR/AppIcon-180.png" >/dev/null
    else
        cp "$ROOT_DIR/Assets/AppIcon.png" "$RESOURCES_DIR/AppIcon.png"
        cp "$ROOT_DIR/Assets/AppIcon.png" "$RESOURCES_DIR/AppIcon-180.png"
    fi
fi

cat > "$CONTENTS_DIR/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>Tarmac</string>
    <key>CFBundleIdentifier</key>
    <string>com.tarmac.utility</string>
    <key>CFBundleName</key>
    <string>Tarmac</string>
    <key>CFBundleDisplayName</key>
    <string>Tarmac</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.1.0</string>
    <key>CFBundleVersion</key>
    <string>4</string>
    <key>LSMinimumSystemVersion</key>
    <string>26.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSLocalNetworkUsageDescription</key>
    <string>Tarmac discovers and manages AirPort base stations and AirPlay 2 devices on your local network.</string>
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

echo "Signing bundle (ad-hoc, binding Info.plist for Local Network access)..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign -dvv "$APP_BUNDLE" 2>&1 | grep -E "Identifier=|Info.plist=|Signature=" || true

echo "Bundle created successfully at $APP_BUNDLE"
