#!/bin/zsh

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT_PATH="$ROOT_DIR/CodexAccountSwitcher.xcodeproj"
SCHEME="CodexAccountSwitcher"
DERIVED_DATA_PATH="$ROOT_DIR/.derivedData"
LOCAL_HOME_PATH="$ROOT_DIR/.localhome"
CACHE_PATH="$ROOT_DIR/.cache"
SOURCE_PACKAGES_PATH="$ROOT_DIR/.sourcepackages"
DIST_PATH="$ROOT_DIR/dist"
APP_NAME="CodexAccountSwitcher.app"
APP_BUILD_PATH="$DERIVED_DATA_PATH/Build/Products/Release/$APP_NAME"
APP_DIST_PATH="$DIST_PATH/$APP_NAME"
ZIP_PATH="$DIST_PATH/CodexAccountSwitcher-macOS.zip"

mkdir -p \
  "$DERIVED_DATA_PATH" \
  "$LOCAL_HOME_PATH" \
  "$CACHE_PATH/clang/ModuleCache" \
  "$SOURCE_PACKAGES_PATH" \
  "$DIST_PATH"

export HOME="$LOCAL_HOME_PATH"
export XDG_CACHE_HOME="$CACHE_PATH"
export CLANG_MODULE_CACHE_PATH="$CACHE_PATH/clang/ModuleCache"

rm -rf "$APP_DIST_PATH" "$ZIP_PATH"

xcodebuild \
  -project "$PROJECT_PATH" \
  -scheme "$SCHEME" \
  -configuration Release \
  -derivedDataPath "$DERIVED_DATA_PATH" \
  -clonedSourcePackagesDirPath "$SOURCE_PACKAGES_PATH" \
  CODE_SIGNING_ALLOWED=NO \
  clean build

if [[ ! -d "$APP_BUILD_PATH" ]]; then
  echo "Build succeeded but app bundle was not found at: $APP_BUILD_PATH" >&2
  exit 1
fi

ditto "$APP_BUILD_PATH" "$APP_DIST_PATH"
ditto -c -k --sequesterRsrc --keepParent "$APP_DIST_PATH" "$ZIP_PATH"

echo "App bundle: $APP_DIST_PATH"
echo "Zip package: $ZIP_PATH"
