#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
OUT_DIR="$REPO_DIR/dist"
ARCH="${RELEASE_ARCH:-$(uname -m)}"
RAW_VERSION="${RELEASE_VERSION:-1.0.0}"
VERSION="${RAW_VERSION#v}"
APP_SRC="$REPO_DIR/build/Capture.app"

cd "$REPO_DIR"

echo "1/2 Building release Capture.app (v${VERSION}, ${ARCH})..."
make app VERSION="$VERSION"

echo "2/2 Creating DMG, ZIP, and SHA256SUMS in dist/..."
STAGE_DIR="/tmp/capture-release-stage"
DMG_ROOT="$STAGE_DIR/dmg-root"
BASE_NAME="Capture-${VERSION}-macos-${ARCH}"
DMG_PATH="$OUT_DIR/${BASE_NAME}.dmg"
ZIP_PATH="$OUT_DIR/${BASE_NAME}.zip"

rm -rf "$STAGE_DIR" "$DMG_PATH" "$ZIP_PATH"
mkdir -p "$DMG_ROOT" "$OUT_DIR"

ditto "$APP_SRC" "$DMG_ROOT/Capture.app"
ln -s /Applications "$DMG_ROOT/Applications"

hdiutil create \
  -volname "Capture" \
  -srcfolder "$DMG_ROOT" \
  -ov \
  -format UDZO \
  "$DMG_PATH" >/dev/null

ditto -c -k --sequesterRsrc --keepParent "$APP_SRC" "$ZIP_PATH"
(cd "$OUT_DIR" && shasum -a 256 "${BASE_NAME}.dmg" "${BASE_NAME}.zip" > SHA256SUMS.txt)

rm -rf "$STAGE_DIR"
echo "Release artifacts ready:"
ls -lh "$DMG_PATH" "$ZIP_PATH" "$OUT_DIR/SHA256SUMS.txt"
