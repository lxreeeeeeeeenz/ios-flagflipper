#!/bin/bash
set -euo pipefail

rm -rf build/
mkdir -p build

echo "Build Started!"
echo

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "installing xcodegen..."
  brew install xcodegen
fi

xcodegen generate

xcodebuild \
  -project FlagFlipper.xcodeproj \
  -scheme FlagFlipper \
  -configuration Release \
  -sdk iphoneos \
  -arch arm64e \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  archive \
  -archivePath "$PWD/build/FlagFlipper.xcarchive" 2>&1 | tee build/xcodebuild.log
XC_EXIT=${PIPESTATUS[0]}
if [ "$XC_EXIT" -ne 0 ]; then
  echo ""; echo "=== LAST 60 LINES OF RAW LOG ==="; tail -60 build/xcodebuild.log; echo "==="
  exit "$XC_EXIT"
fi

APP_PATH="$PWD/build/FlagFlipper.xcarchive/Products/Applications/FlagFlipper.app"
if [ ! -d "$APP_PATH" ]; then
  echo "Missing app at $APP_PATH"
  exit 1
fi
rm -rf "$PWD/build/Payload"
mkdir -p "$PWD/build/Payload"
cp -R "$APP_PATH" "$PWD/build/Payload/"

if ! command -v ldid >/dev/null 2>&1; then
  echo "ERROR: ldid not installed. Install with: brew install ldid" >&2
  exit 1
fi
ldid -S "$PWD/build/Payload/FlagFlipper.app/FlagFlipper"
(cd "$PWD/build" && /usr/bin/zip -qry FlagFlipper.ipa Payload)

echo
echo "build successful!"
echo "ipa at: build/FlagFlipper.ipa"
exit 0
