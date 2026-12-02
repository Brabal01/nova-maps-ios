#!/usr/bin/env bash
set -euo pipefail

xcrun simctl list devices available -j > build/logs/apple-smoke-simulators.json
simulator_id="$(python3 scripts/select-simulator.py standard < build/logs/apple-smoke-simulators.json)"
xcrun simctl bootstatus "$simulator_id" -b >/dev/null
trap 'xcrun simctl shutdown "$simulator_id" || true' EXIT

action=test-without-building
if [[ ${NOVA_BUILD_LIVE_TEST:-false} == true ]]; then action='test'; fi

TEST_RUNNER_NOVA_LIVE_ROUTING=1 xcodebuild -project NovaMaps.xcodeproj -scheme NovaMaps -configuration Debug \
  -destination "id=$simulator_id" -destination-timeout 180 -derivedDataPath build/simulator \
  -parallel-testing-enabled NO -only-testing:NovaMapsTests/LiveNavigationAccuracyTests \
  "$action" 2>&1 | tee build/logs/apple-guidance-smoke.log

grep 'NOVA_LIVE_ROUTES total_requested=' build/logs/apple-guidance-smoke.log
