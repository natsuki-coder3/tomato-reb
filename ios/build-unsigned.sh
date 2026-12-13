#!/bin/sh
# Run on macOS with Xcode and XcodeGen installed.
set -eu
cd "$(dirname "$0")"

ipa=TomatoPersonal-unsigned.ipa
build_root="$PWD/build"
staging="$PWD/build/unsigned"
case "$#:${1:-}" in
  0:) ;;
  1:--player-test)
    ipa=TomatoPlayerTest-unsigned.ipa
    build_root="$PWD/build/player-test"
    staging="$build_root"
    set -- 'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) PLAYER_TEST' \
      PRODUCT_BUNDLE_IDENTIFIER=local.tomato.personal.playertest \
      'INFOPLIST_KEY_CFBundleDisplayName=Tomato Player Test'
    ;;
  *) printf '%s\n' 'Usage: sh ios/build-unsigned.sh [--player-test]' >&2; exit 2 ;;
esac

xcodegen generate --spec project.yml
xcodebuild -project TomatoPersonal.xcodeproj -scheme TomatoPersonal \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath "$build_root/DerivedData" CODE_SIGNING_ALLOWED=NO "$@" build
app="$build_root/DerivedData/Build/Products/Release-iphoneos/TomatoPersonal.app"
test -d "$app"
output="$PWD/build/unsigned"
mkdir -p "$output" "$staging/Payload"
ditto "$app" "$staging/Payload/TomatoPersonal.app"
ditto -c -k --keepParent "$staging/Payload" "$output/$ipa"
printf 'Created ios/build/unsigned/%s. Signing is required.\n' "$ipa"
