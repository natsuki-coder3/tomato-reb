#!/bin/sh
# Run on macOS with Xcode and XcodeGen installed.
set -eu
cd "$(dirname "$0")"

ipa=TomatoPersonal-unsigned.ipa
build_root="$PWD/build"
case "$#:${1:-}" in
  0:) ;;
  1:--player-test)
    ipa=TomatoPlayerTest-unsigned.ipa
    build_root="$PWD/build/player-test"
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
mkdir -p "$output"
# Stage and archive on the output filesystem so the final rename replaces the
# previous IPA only after every packaging step succeeds.
staging=$(mktemp -d "$output/.ipa-stage.XXXXXXXX")
cleanup() { rm -rf -- "$staging"; }
trap cleanup 0
trap 'exit 1' HUP INT TERM
mkdir -p "$staging/Payload"
ditto "$app" "$staging/Payload/TomatoPersonal.app"
ditto -c -k --keepParent "$staging/Payload" "$staging/$ipa"
if [ ! -f "$staging/$ipa" ] || [ ! -s "$staging/$ipa" ]; then
  printf '%s\n' 'IPA packaging did not produce a nonempty regular file.' >&2
  exit 1
fi
if [ -d "$output/$ipa" ]; then
  printf '%s\n' 'The IPA destination is a directory.' >&2
  exit 1
fi
mv -f "$staging/$ipa" "$output/$ipa"
printf 'Created ios/build/unsigned/%s. Signing is required.\n' "$ipa"
