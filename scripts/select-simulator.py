"""Pick an available iPhone on the newest installed, available iOS runtime."""

import json
import re
import sys


IOS_RUNTIME = re.compile(r"com\.apple\.CoreSimulator\.SimRuntime\.iOS-(\d+(?:-\d+)*)(-[A-Za-z].*)?")


def select_device(inventory):
    candidates = []
    for runtime, devices in inventory["devices"].items():
        match = IOS_RUNTIME.fullmatch(runtime)
        if not match:
            continue
        version = tuple(int(part) for part in match[1].split("-"))
        if version[0] < 18:
            continue
        is_generic_runtime = match[2] is None
        for device in devices:
            if device.get("isAvailable") and device["name"].startswith("iPhone"):
                candidates.append((
                    version,
                    device["state"] == "Booted",
                    is_generic_runtime,
                    device["name"],
                    device["udid"],
                ))
    return max(candidates)[-1] if candidates else None


if __name__ == "__main__":
    device = select_device(json.load(sys.stdin))
    if device is None:
        sys.exit("No available iPhone simulator with iOS 18 or newer")
    print(device)
