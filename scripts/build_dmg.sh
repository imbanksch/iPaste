#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="iPaste"
SCHEME="iPaste"
CONFIGURATION="Release"
BUILD_DIR="$ROOT_DIR/build"
ARCHIVE_DIR="$BUILD_DIR/archive"
EXPORT_DIR="$BUILD_DIR/export"
DMG_DIR="$BUILD_DIR/dmg"
VERSION_FILE="$ROOT_DIR/VERSION"
APP_VERSION="${VERSION:-$(tr -d '[:space:]' < "$VERSION_FILE")}"
BUILD_NUMBER="$(date +%Y%m%d%H%M)"
DMG_PATH="$BUILD_DIR/${APP_NAME}-${APP_VERSION}.dmg"
LATEST_DMG_PATH="$BUILD_DIR/${APP_NAME}-latest.dmg"
INFO_PLIST="$ROOT_DIR/iPaste/Info.plist"
INFO_BACKUP="$BUILD_DIR/Info.plist.backup"

cd "$ROOT_DIR"

if ! xcodebuild -version >/dev/null 2>&1; then
  echo "Xcode 命令行工具不可用。请先运行：sudo xcodebuild -license"
  exit 1
fi

"$ROOT_DIR/scripts/generate_icon.swift"

rm -rf "$BUILD_DIR"
mkdir -p "$EXPORT_DIR" "$DMG_DIR"
cp "$INFO_PLIST" "$INFO_BACKUP"
trap 'cp "$INFO_BACKUP" "$INFO_PLIST" 2>/dev/null || true' EXIT

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $APP_VERSION" "$INFO_PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$INFO_PLIST"

xcodebuild \
  -project "$ROOT_DIR/iPaste.xcodeproj" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination "generic/platform=macOS" \
  -derivedDataPath "$ARCHIVE_DIR" \
  ARCHS="arm64 x86_64" \
  ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="-" \
  build

APP_PATH="$(find "$ARCHIVE_DIR/Build/Products/$CONFIGURATION" -maxdepth 1 -name "${APP_NAME}.app" -print -quit)"
if [[ -z "$APP_PATH" ]]; then
  echo "未找到 ${APP_NAME}.app"
  exit 1
fi

cp -R "$APP_PATH" "$DMG_DIR/"
ln -s /Applications "$DMG_DIR/Applications"
codesign --force --deep --sign - "$DMG_DIR/${APP_NAME}.app"

hdiutil create \
  -volname "${APP_NAME}-${APP_VERSION}" \
  -srcfolder "$DMG_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH"
cp "$DMG_PATH" "$LATEST_DMG_PATH"

echo "打包完成：$DMG_PATH"
echo "最新版快捷副本：$LATEST_DMG_PATH"
file "$DMG_DIR/${APP_NAME}.app/Contents/MacOS/${APP_NAME}" || true
lipo -archs "$DMG_DIR/${APP_NAME}.app/Contents/MacOS/${APP_NAME}" || true
