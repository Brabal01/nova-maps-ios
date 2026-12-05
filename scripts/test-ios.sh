#!/usr/bin/env bash
set -euo pipefail

mkdir -p build/logs
xcrun simctl list devices available -j > build/logs/simulators.json

# Prefer iPhone 14 (classic notch, no Dynamic Island); create one if the device type is installed.
simulator_id="$(python3 scripts/select-simulator.py iphone14 < build/logs/simulators.json 2>/dev/null || true)"
if [[ -z "$simulator_id" ]]; then
  runtime_id="$(python3 scripts/select-simulator.py runtime < build/logs/simulators.json 2>/dev/null || true)"
  if [[ -n "$runtime_id" ]]; then
    if created_id="$(xcrun simctl create "iPhone 14" com.apple.CoreSimulator.SimDeviceType.iPhone-14 "$runtime_id" 2>/dev/null)"; then
      echo "Created iPhone 14 simulator ($created_id) on $runtime_id"
      simulator_id="$created_id"
      xcrun simctl list devices available -j > build/logs/simulators.json
    fi
  fi
fi

if [[ -z "$simulator_id" ]]; then
  simulator_id="$(python3 scripts/select-simulator.py notch < build/logs/simulators.json 2>/dev/null ||
    python3 scripts/select-simulator.py standard < build/logs/simulators.json ||
    python3 scripts/select-simulator.py < build/logs/simulators.json)"
fi

echo "Using primary iPhone simulator $simulator_id"
xcrun simctl bootstatus "$simulator_id" -b 2>&1 | tee build/logs/simulator-boot.log
xcrun simctl status_bar "$simulator_id" override --time '9:41'
# The simulated position is only used by the Free Drive UX check.
xcrun simctl location "$simulator_id" set "49.594,17.251"
# Result bundles must have a new path when manually repeating the script.
result_path="build/NovaMapsTests.xcresult"
if [[ -e "$result_path" ]]; then
  result_path="build/NovaMapsTests-$(date +%Y%m%d-%H%M%S).xcresult"
fi

primary_status=0
test_selection=()
if [[ ${NOVAMAPS_RUN_UNIT_TESTS:-true} == false ]]; then
  test_selection+=(-skip-testing:NovaMapsTests)
fi
if [[ ${NOVAMAPS_RUN_UI_TESTS:-true} == false ]]; then
  test_selection+=(-skip-testing:NovaMapsUITests)
fi
xcodebuild -project NovaMaps.xcodeproj -scheme NovaMaps -configuration Debug \
  -destination "id=$simulator_id" -destination-timeout 180 \
  -derivedDataPath build/simulator -resultBundlePath "$result_path" \
  -parallel-testing-enabled NO -retry-tests-on-failure -test-iterations 2 \
  "${test_selection[@]}" test 2>&1 | tee build/logs/simulator-tests.log || primary_status=$?

if [[ ${CI:-} == true ]]; then
  # Keep a single active simulator while switching device profiles on the runner.
  xcrun simctl shutdown "$simulator_id" || true
fi

if [[ ${NOVAMAPS_RUN_UI_TESTS:-true} == false ]]; then exit "$primary_status"; fi

test_profile() {
  local device_id="$1" result="$2" log="$3"
  xcodebuild -project NovaMaps.xcodeproj -scheme NovaMaps -configuration Debug \
    -destination "id=$device_id" -destination-timeout 180 \
    -derivedDataPath build/simulator -resultBundlePath "$result" \
    -parallel-testing-enabled NO -retry-tests-on-failure -test-iterations 2 \
    -only-testing:NovaMapsUITests/ExplorerSmokeTests/testCompactExplorerAtCurrentSize \
    test-without-building 2>&1 | tee "$log"
}

for profile in compact large; do
  if device_id="$(python3 scripts/select-simulator.py "$profile" < build/logs/simulators.json)"; then
    echo "Checking the explorer on the $profile simulator $device_id"
    xcrun simctl bootstatus "$device_id" -b 2>&1 | tee "build/logs/simulator-$profile-boot.log"
    xcrun simctl status_bar "$device_id" override --time '9:41'
    profile_result="build/NovaMaps-$profile.xcresult"
    if [[ -e "$profile_result" ]]; then
      profile_result="build/NovaMaps-$profile-$(date +%Y%m%d-%H%M%S).xcresult"
    fi
    if test_profile "$device_id" "$profile_result" "build/logs/simulator-$profile-tests.log"; then
      :
    else
      status=$?
      if [[ $status != 134 ]]; then exit "$status"; fi
      echo "CoreSimulator aborted before the $profile test. Rebooting that device for one retry."
      xcrun simctl shutdown "$device_id" || true
      xcrun simctl bootstatus "$device_id" -b 2>&1 | tee -a "build/logs/simulator-$profile-boot.log"
      xcrun simctl status_bar "$device_id" override --time '9:41'
      test_profile "$device_id" "${profile_result%.xcresult}-retry.xcresult" "build/logs/simulator-$profile-retry.log"
    fi
    if [[ ${CI:-} == true ]]; then xcrun simctl shutdown "$device_id" || true; fi
  fi
done

exit "$primary_status"
