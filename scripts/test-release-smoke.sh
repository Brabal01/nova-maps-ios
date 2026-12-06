#!/usr/bin/env bash
set -euo pipefail

mkdir -p build/logs
xcrun simctl list devices available -j > build/logs/simulators-release.json

simulator_id="$(python3 scripts/select-simulator.py iphone14 < build/logs/simulators-release.json 2>/dev/null || true)"
if [[ -z "$simulator_id" ]]; then
  simulator_id="$(python3 scripts/select-simulator.py notch < build/logs/simulators-release.json 2>/dev/null ||
    python3 scripts/select-simulator.py standard < build/logs/simulators-release.json ||
    python3 scripts/select-simulator.py < build/logs/simulators-release.json)"
fi

echo "Running Release (SideStore) smoke tests on simulator $simulator_id"
xcrun simctl bootstatus "$simulator_id" -b 2>&1 | tee build/logs/simulator-release-boot.log
xcrun simctl status_bar "$simulator_id" override --time '9:41'

result_path="build/NovaMaps-ReleaseSmoke.xcresult"
if [[ -e "$result_path" ]]; then
  result_path="build/NovaMaps-ReleaseSmoke-$(date +%Y%m%d-%H%M%S).xcresult"
fi

# Build the actual SideStore Release configuration for simulator testing (no Debug fixtures).
xcodebuild -project NovaMaps.xcodeproj -scheme NovaMaps-ReleaseSmoke -configuration SideStore \
  -destination "id=$simulator_id" -destination-timeout 180 \
  -derivedDataPath build/release-simulator \
  CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES \
  build-for-testing 2>&1 | tee build/logs/release-smoke-build.log

# Execute pure Release smoke UI tests with ZERO retries so flakiness cannot be masked.
xcodebuild -project NovaMaps.xcodeproj -scheme NovaMaps-ReleaseSmoke -configuration SideStore \
  -destination "id=$simulator_id" -destination-timeout 180 \
  -derivedDataPath build/release-simulator -resultBundlePath "$result_path" \
  -parallel-testing-enabled NO \
  -only-testing:NovaMapsUITests/ReleaseSmokeTests \
  test-without-building 2>&1 | tee build/logs/simulator-release-smoke.log

if [[ ${CI:-} == true ]]; then
  xcrun simctl shutdown "$simulator_id" || true
fi
