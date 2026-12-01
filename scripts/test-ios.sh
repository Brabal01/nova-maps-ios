#!/usr/bin/env bash
set -euo pipefail

mkdir -p build/logs
xcrun simctl list devices available -j > build/logs/simulators.json
simulator_id="$(python3 scripts/select-simulator.py standard < build/logs/simulators.json ||
  python3 scripts/select-simulator.py < build/logs/simulators.json)"
echo "Using iPhone simulator $simulator_id"
xcrun simctl bootstatus "$simulator_id" -b 2>&1 | tee build/logs/simulator-boot.log
xcrun simctl status_bar "$simulator_id" override --time '9:41' --dataNetwork wifi \
  --wifiMode active --wifiBars 3 --batteryState unplugged --batteryLevel 100
# The simulated position is only used by the Free Drive UX check.
xcrun simctl location "$simulator_id" set "49.594,17.251"
# Result bundles must have a new path when manually repeating the script.
result_path="build/NovaMapsTests.xcresult"
if [[ -e "$result_path" ]]; then
  result_path="build/NovaMapsTests-$(date +%Y%m%d-%H%M%S).xcresult"
fi

xcodebuild -project NovaMaps.xcodeproj -scheme NovaMaps -configuration Debug \
  -destination "id=$simulator_id" -destination-timeout 180 \
  -derivedDataPath build/simulator -resultBundlePath "$result_path" \
  -parallel-testing-enabled NO -retry-tests-on-failure -test-iterations 2 \
  test 2>&1 | tee build/logs/simulator-tests.log

for profile in compact large; do
  if device_id="$(python3 scripts/select-simulator.py "$profile" < build/logs/simulators.json)"; then
    echo "Checking the explorer on the $profile simulator $device_id"
    xcrun simctl bootstatus "$device_id" -b 2>&1 | tee "build/logs/simulator-$profile-boot.log"
    xcrun simctl status_bar "$device_id" override --time '9:41' --dataNetwork wifi \
      --wifiMode active --wifiBars 3 --batteryState unplugged --batteryLevel 100
    xcodebuild -project NovaMaps.xcodeproj -scheme NovaMaps -configuration Debug \
      -destination "id=$device_id" -destination-timeout 180 \
      -derivedDataPath build/simulator -resultBundlePath "build/NovaMaps-$profile.xcresult" \
      -parallel-testing-enabled NO -retry-tests-on-failure -test-iterations 2 \
      -only-testing:NovaMapsUITests/ExplorerSmokeTests/testCompactExplorerAtCurrentSize \
      test-without-building 2>&1 | tee "build/logs/simulator-$profile-tests.log"
  fi
done
