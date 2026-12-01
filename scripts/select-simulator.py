"""Pick an available iPhone on the newest installed, available iOS runtime."""

import json
import sys


def select_device(inventory):
    candidates = []
    for runtime, devices in inventory["devices"].items():
        if not runtime.startswith("com.apple.CoreSimulator.SimRuntime.iOS-"):
            continue
        version = tuple(int(part) for part in runtime.removeprefix(
            "com.apple.CoreSimulator.SimRuntime.iOS-"
        ).split("-"))
        if version[0] < 18:
            continue
        for device in devices:
            if device.get("isAvailable") and device["name"].startswith("iPhone"):
                candidates.append((version, device["state"] == "Booted", device["name"], device["udid"]))
    return max(candidates)[-1] if candidates else None


if __name__ == "__main__":
    device = select_device(json.load(sys.stdin))
    if device is None:
        sys.exit("No available iPhone simulator with iOS 18 or newer")
    print(device)
