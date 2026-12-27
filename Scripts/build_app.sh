#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="YoutubeDownloader"
BUNDLE_ID="com.youtubedownloader.app"
VERSION="${1:-1.0.0}"

DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
BIN_DIR="$RESOURCES_DIR/bin"

echo "==> Building $APP_NAME ($VERSION) in release mode..."
cd "$ROOT_DIR"
# shellcheck disable=SC2086
swift build -c release ${SWIFT_BUILD_FLAGS:-}

EXECUTABLE_PATH="$ROOT_DIR/.build/release/$APP_NAME"
if [[ ! -f "$EXECUTABLE_PATH" ]]; then
  echo "Error: Built executable not found at $EXECUTABLE_PATH"
  exit 1
fi

echo "==> Creating .app bundle at $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$BIN_DIR"

cp "$EXECUTABLE_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>ko</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>YouTube Downloader</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${VERSION}</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

# Bundle standalone binaries from vendor/bin if available (recommended for distribution)
VENDOR_BIN="$ROOT_DIR/vendor/bin"
for tool in yt-dlp ffmpeg deno; do
  if [[ -x "$VENDOR_BIN/$tool" ]]; then
    echo "==> Bundling $tool from vendor/bin..."
    cp "$VENDOR_BIN/$tool" "$BIN_DIR/$tool"
    chmod +x "$BIN_DIR/$tool"
  else
    echo "Warning: vendor/bin/$tool not found. App will fall back to system/Application Support binaries."
  fi
done

echo "==> Applying ad-hoc code signature..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> Done! App bundle created at: $APP_BUNDLE"
