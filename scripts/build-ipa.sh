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
  python3 scripts/package-ipa.py "$app" build/artifacts/NovaMaps-SideStore.ipa
  shasum -a 256 build/artifacts/NovaMaps-SideStore.ipa
} 2>&1 | tee build/logs/ipa.log
