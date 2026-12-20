#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="StayLit"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICON_SRC="$ROOT_DIR/Resources/AppIcon.icns"
INFO_PLIST_SRC="$ROOT_DIR/Resources/Info.plist"

# Optional Developer ID signing identity, e.g.:
#   SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./scripts/bundle.sh
# Defaults to ad-hoc signing ("-") for local use.
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
BUILD_CONFIG="${BUILD_CONFIG:-release}"
# Architectures to build. Release builds default to a universal binary so Intel Macs on
# macOS 15 are supported; set ARCHS="arm64" (or "x86_64") for a faster single-arch build.
if [[ "$BUILD_CONFIG" == "release" ]]; then
  ARCHS="${ARCHS:-arm64 x86_64}"
else
  ARCHS="${ARCHS:-}"
fi
REGENERATE_ICON=false
MAKE_ZIP=false

for arg in "$@"; do
  case "$arg" in
    --regenerate-icon)
      REGENERATE_ICON=true
      ;;
    --zip)
      MAKE_ZIP=true
      ;;
    *)
      echo "Unknown option: $arg" >&2
      echo "Usage: $0 [--regenerate-icon] [--zip]" >&2
      exit 1
      ;;
  esac
done

if [[ "$REGENERATE_ICON" == true || ! -f "$ICON_SRC" ]]; then
  echo "Generating AppIcon.icns..."
  swift "$ROOT_DIR/scripts/generate-icon.swift"
fi

BUILD_ARGS=(--package-path "$ROOT_DIR" -c "$BUILD_CONFIG")
for arch in $ARCHS; do
  BUILD_ARGS+=(--arch "$arch")
done
if [[ -n "${SWIFT_BUILD_FLAGS:-}" ]]; then
  # shellcheck disable=SC2206
  EXTRA_FLAGS=(${SWIFT_BUILD_FLAGS})
  BUILD_ARGS+=("${EXTRA_FLAGS[@]}")
fi

# SwiftPM stamps the deployment target as the SDK version, which makes macOS treat the app as built
# with an old SDK (pre-Liquid Glass controls). Stamp the real SDK version instead.
MIN_MACOS="$(plutil -extract LSMinimumSystemVersion raw "$INFO_PLIST_SRC")"
SDK_VERSION="$(xcrun --sdk macosx --show-sdk-version)"
BUILD_ARGS+=(-Xlinker -platform_version -Xlinker macos -Xlinker "$MIN_MACOS" -Xlinker "$SDK_VERSION")

SHOW_BIN_ARGS=("${BUILD_ARGS[@]}")
if [[ "$BUILD_CONFIG" == "release" ]]; then
  BUILD_ARGS+=(-Xswiftc -Osize)
fi

echo "Building $APP_NAME ($BUILD_CONFIG)..."
swift build "${BUILD_ARGS[@]}"

BIN_PATH="$(swift build "${SHOW_BIN_ARGS[@]}" --show-bin-path)/$APP_NAME"

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
if [[ "$BUILD_CONFIG" == "release" ]]; then
  strip -x "$MACOS_DIR/$APP_NAME"
fi
cp "$INFO_PLIST_SRC" "$CONTENTS_DIR/Info.plist"
cp "$ICON_SRC" "$RESOURCES_DIR/AppIcon.icns"
printf 'APPL????' > "$CONTENTS_DIR/PkgInfo"

plutil -lint "$CONTENTS_DIR/Info.plist"

for arch in $ARCHS; do
  if ! lipo "$MACOS_DIR/$APP_NAME" -verify_arch "$arch"; then
    echo "error: $MACOS_DIR/$APP_NAME is missing architecture $arch" >&2
    exit 1
  fi
done

if [[ "$SIGN_IDENTITY" == "-" ]]; then
  echo "Signing $APP_BUNDLE (ad-hoc)..."
  codesign --force --deep --sign - "$APP_BUNDLE"
else
  echo "Signing $APP_BUNDLE with identity: $SIGN_IDENTITY..."
  codesign --force --deep --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP_BUNDLE"
fi
codesign --verify --deep --strict "$APP_BUNDLE"

echo "Built $APP_BUNDLE"
ls -lh "$MACOS_DIR/$APP_NAME" "$RESOURCES_DIR/AppIcon.icns" "$CONTENTS_DIR/Info.plist" "$CONTENTS_DIR/PkgInfo"

if [[ "$MAKE_ZIP" == true ]]; then
  VERSION="$(plutil -extract CFBundleShortVersionString raw "$CONTENTS_DIR/Info.plist")"
  ZIP_PATH="$BUILD_DIR/$APP_NAME-$VERSION.zip"
  rm -f "$ZIP_PATH"
  # ditto keeps the code signature, extended attributes, and bundle structure intact.
  ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"
  echo "Packaged $ZIP_PATH"
  shasum -a 256 "$ZIP_PATH"
fi
