#!/usr/bin/env bash
set -euo pipefail

mkdir -p build/logs build/artifacts
xcodebuild -project NovaMaps.xcodeproj -scheme NovaMaps -configuration SideStore \
  -destination 'generic/platform=iOS' -derivedDataPath build/device \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
  build 2>&1 | tee build/logs/device-build.log

app="build/device/Build/Products/SideStore-iphoneos/NovaMaps.app"
{
  executable="$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$app/Info.plist")"
  test "$(xcrun lipo -archs "$app/$executable")" = arm64
  xcrun vtool -show-build "$app/$executable"
  version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Info.plist")"
  ipa="build/artifacts/NovaMaps-v${version}-SideStore.ipa"
  python3 scripts/package-ipa.py "$app" "$ipa"
  python3 scripts/validate-ipa.py "$ipa" --project project.yml --output build/logs/ipa-validation.json
  shasum -a 256 "$ipa"
} 2>&1 | tee build/logs/ipa.log
