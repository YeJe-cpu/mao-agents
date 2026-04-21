#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
PROJECT_PATH="$ROOT_DIR/lil-agents.xcodeproj"
SCHEME="LilAgents"
CONFIGURATION="Release"
APP_NAME="Mao Agents.app"

ARCH_MODE="intel"
if [[ "${1:-}" == "--arch" ]]; then
  ARCH_MODE="${2:-intel}"
fi

case "$ARCH_MODE" in
  intel)
    ARCHS_VALUE="x86_64"
    ARCH_TAG="intel"
    ;;
  apple-silicon)
    ARCHS_VALUE="arm64"
    ARCH_TAG="apple-silicon"
    ;;
  universal)
    ARCHS_VALUE="x86_64 arm64"
    ARCH_TAG="universal"
    ;;
  *)
    echo "Unsupported arch mode: $ARCH_MODE"
    echo "Usage: $0 [--arch intel|apple-silicon|universal]"
    exit 1
    ;;
esac

DERIVED_DATA="$ROOT_DIR/.release/DerivedData-$ARCH_TAG"
SOURCE_PACKAGES_DIR="${SOURCE_PACKAGES_DIR:-$ROOT_DIR/.release/SourcePackages}"
OUTPUT_DIR="$ROOT_DIR/dist/release"
mkdir -p "$OUTPUT_DIR" "$SOURCE_PACKAGES_DIR"

APP_PATH="${APP_PATH_OVERRIDE:-$DERIVED_DATA/Build/Products/$CONFIGURATION/$APP_NAME}"

if [[ -z "${APP_PATH_OVERRIDE:-}" ]]; then
  echo "Building $SCHEME ($CONFIGURATION) for: $ARCH_TAG"
  xcodebuild \
    -project "$PROJECT_PATH" \
    -scheme "$SCHEME" \
    -configuration "$CONFIGURATION" \
    -derivedDataPath "$DERIVED_DATA" \
    -clonedSourcePackagesDirPath "$SOURCE_PACKAGES_DIR" \
    -destination "generic/platform=macOS" \
    ARCHS="$ARCHS_VALUE" \
    ONLY_ACTIVE_ARCH=NO \
    build
else
  echo "Reusing existing app bundle: $APP_PATH"
fi

if [[ ! -d "$APP_PATH" ]]; then
  echo "Build succeeded but app not found: $APP_PATH"
  exit 1
fi

EXECUTABLE_PATH="$APP_PATH/Contents/MacOS/Mao Agents"
if [[ ! -f "$EXECUTABLE_PATH" ]]; then
  echo "Executable not found: $EXECUTABLE_PATH"
  exit 1
fi

ACTUAL_ARCHS="$(lipo -archs "$EXECUTABLE_PATH")"
echo "Built executable archs: $ACTUAL_ARCHS"

if [[ "$ARCH_MODE" == "universal" ]]; then
  if [[ "$ACTUAL_ARCHS" != *"x86_64"* ]] || [[ "$ACTUAL_ARCHS" != *"arm64"* ]]; then
    echo "Expected universal binary with x86_64 + arm64, got: $ACTUAL_ARCHS"
    exit 1
  fi
fi

INFO_PLIST="$APP_PATH/Contents/Info.plist"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$INFO_PLIST" 2>/dev/null || echo "0.0.0")"
BUILD_NUMBER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$INFO_PLIST" 2>/dev/null || echo "0")"
ARTIFACT_BASE="MaoAgents-${VERSION}-${BUILD_NUMBER}-${ARCH_TAG}-macos"
ZIP_PATH="$OUTPUT_DIR/${ARTIFACT_BASE}.zip"
DMG_PATH="$OUTPUT_DIR/${ARTIFACT_BASE}.dmg"
SHA_ZIP_PATH="$ZIP_PATH.sha256"
SHA_DMG_PATH="$DMG_PATH.sha256"
STAGE_DIR="$ROOT_DIR/.release/dmg-stage-${ARCH_TAG}"

rm -f "$ZIP_PATH" "$DMG_PATH" "$SHA_ZIP_PATH" "$SHA_DMG_PATH"
ditto -c -k --sequesterRsrc --keepParent "$APP_PATH" "$ZIP_PATH"
shasum -a 256 "$ZIP_PATH" > "$SHA_ZIP_PATH"

rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"
cp -R "$APP_PATH" "$STAGE_DIR/"
ln -s /Applications "$STAGE_DIR/Applications"

hdiutil create \
  -volname "MaoAgents" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH" >/dev/null

rm -rf "$STAGE_DIR"
shasum -a 256 "$DMG_PATH" > "$SHA_DMG_PATH"

echo "Release artifact generated:"
echo "  $ZIP_PATH"
echo "  $DMG_PATH"
echo "Checksums:"
echo "  $SHA_ZIP_PATH"
echo "  $SHA_DMG_PATH"
