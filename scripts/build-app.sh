#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="OpenCodingDesktopPet"
CONFIGURATION_INPUT="${CONFIGURATION:-debug}"
CONFIGURATION="$(printf '%s' "$CONFIGURATION_INPUT" | tr '[:upper:]' '[:lower:]')"
case "$CONFIGURATION" in
  debug|release)
    ;;
  *)
    echo "Invalid CONFIGURATION='$CONFIGURATION_INPUT'. Accepted values are: debug, release." >&2
    exit 1
    ;;
esac
BUILD_DIR="$ROOT_DIR/.build"
APP_DIR="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

cd "$ROOT_DIR"
swift build -c "$CONFIGURATION" --product "$APP_NAME"
BIN_PATH="$(swift build --show-bin-path -c "$CONFIGURATION" --product "$APP_NAME")"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH/$APP_NAME" "$MACOS_DIR/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"

echo "Built $APP_DIR"
