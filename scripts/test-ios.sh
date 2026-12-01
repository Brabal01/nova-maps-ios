#!/usr/bin/env bash
set -euo pipefail

mkdir -p build/logs
xcrun simctl list devices available -j > build/logs/simulators.json
simulator_id="$(python3 scripts/select-simulator.py < build/logs/simulators.json)"
echo "Using iPhone simulator $simulator_id"
# Result bundles must have a new path when manually repeating the script.
result_path="build/NovaMapsTests.xcresult"
if [[ -e "$result_path" ]]; then
  result_path="build/NovaMapsTests-$(date +%Y%m%d-%H%M%S).xcresult"
fi

xcodebuild -project NovaMaps.xcodeproj -scheme NovaMaps -configuration Debug \
  -destination "id=$simulator_id" -destination-timeout 180 \
  -derivedDataPath build/simulator -resultBundlePath "$result_path" \
  -parallel-testing-enabled NO test 2>&1 | tee build/logs/simulator-tests.log
