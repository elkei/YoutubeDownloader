#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VENDOR_BIN="$ROOT_DIR/vendor/bin"
mkdir -p "$VENDOR_BIN"

echo "==> Downloading standalone yt-dlp_macos..."
curl -fL "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos" \
  -o "$VENDOR_BIN/yt-dlp"
chmod +x "$VENDOR_BIN/yt-dlp"
echo "    Saved: $VENDOR_BIN/yt-dlp"

echo "==> Downloading static ffmpeg for macOS..."
TMP_GZ="$(mktemp /tmp/ffmpeg-XXXXXX.gz)"
trap 'rm -f "$TMP_GZ"' EXIT

ARCH="$(uname -m)"
if [[ "$ARCH" == "arm64" ]]; then
  FFMPEG_URL="https://github.com/eugeneware/ffmpeg-static/releases/download/b6.1.1/ffmpeg-darwin-arm64.gz"
else
  FFMPEG_URL="https://github.com/eugeneware/ffmpeg-static/releases/download/b6.1.1/ffmpeg-darwin-x64.gz"
fi

curl -fL "$FFMPEG_URL" -o "$TMP_GZ"
gunzip -c "$TMP_GZ" > "$VENDOR_BIN/ffmpeg"
chmod +x "$VENDOR_BIN/ffmpeg"
echo "    Saved: $VENDOR_BIN/ffmpeg"

echo "==> Downloading standalone deno (JS runtime for YouTube)..."
TMP_DENO_ZIP="$(mktemp /tmp/deno-XXXXXX.zip)"
trap 'rm -f "$TMP_GZ" "$TMP_DENO_ZIP"' EXIT

if [[ "$ARCH" == "arm64" ]]; then
  DENO_URL="https://github.com/denoland/deno/releases/latest/download/deno-aarch64-apple-darwin.zip"
else
  DENO_URL="https://github.com/denoland/deno/releases/latest/download/deno-x86_64-apple-darwin.zip"
fi

curl -fL "$DENO_URL" -o "$TMP_DENO_ZIP"
unzip -o "$TMP_DENO_ZIP" deno -d "$VENDOR_BIN"
chmod +x "$VENDOR_BIN/deno"
echo "    Saved: $VENDOR_BIN/deno"

echo "==> Verifying downloaded binaries..."
"$VENDOR_BIN/yt-dlp" --version
"$VENDOR_BIN/ffmpeg" -version | head -n 1
"$VENDOR_BIN/deno" --version | head -n 1
echo "==> All standalone binaries are ready in vendor/bin!"
