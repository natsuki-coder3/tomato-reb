#!/bin/sh
# Run on macOS with Xcode and XcodeGen installed.
set -eu
cd "$(dirname "$0")"
xcodegen generate --spec project.yml
xcodebuild -project TomatoPersonal.xcodeproj -scheme TomatoPersonal \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath "$PWD/build/DerivedData" CODE_SIGNING_ALLOWED=NO build
app="$PWD/build/DerivedData/Build/Products/Release-iphoneos/TomatoPersonal.app"
test -d "$app"
mkdir -p build/unsigned/Payload
ditto "$app" build/unsigned/Payload/TomatoPersonal.app
cd build/unsigned
ditto -c -k --keepParent Payload TomatoPersonal-unsigned.ipa
printf '%s\n' 'Created ios/build/unsigned/TomatoPersonal-unsigned.ipa; signing is required.'
