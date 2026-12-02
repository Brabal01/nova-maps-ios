"""Pick an available iPhone on the newest installed, available iOS runtime."""

import json
import re
import sys


IOS_RUNTIME = re.compile(r"com\.apple\.CoreSimulator\.SimRuntime\.iOS-(\d+(?:-\d+)*)(-[A-Za-z].*)?")


def newest_runtime(inventory):
    candidates = []
    for runtime in inventory.get("devices", {}).keys():
        match = IOS_RUNTIME.fullmatch(runtime)
        if not match:
            continue
        version = tuple(int(part) for part in match[1].split("-"))
        if version[0] < 18:
            continue
        is_generic_runtime = match[2] is None
        candidates.append((version, is_generic_runtime, runtime))
    return max(candidates)[-1] if candidates else None


def select_device(inventory, profile="auto"):
    patterns = {
        "iphone14": re.compile(r"^iPhone 14$"),
        "notch": re.compile(r"^iPhone (?:14|13|16e|17e|18e)$"),
        "standard": re.compile(r"iPhone \d+$"),
        "compact": re.compile(r"iPhone (?:SE|\d+e)"),
        "large": re.compile(r"iPhone .*Pro Max"),
    }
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
            if (device.get("isAvailable") and device["name"].startswith("iPhone")
                    and (profile == "auto" or patterns[profile].search(device["name"]))):
                candidates.append((
                    version,
                    device["state"] == "Booted",
                    is_generic_runtime,
                    device["name"],
                    device["udid"],
                ))
    return max(candidates)[-1] if candidates else None


if __name__ == "__main__":
    inventory = json.load(sys.stdin)
    profile = sys.argv[1] if len(sys.argv) > 1 else "auto"
    if profile == "runtime":
        rt = newest_runtime(inventory)
        if rt is None:
            sys.exit("No available iOS 18+ simulator runtime")
        print(rt)
        sys.exit(0)
    device = select_device(inventory, profile)
    if device is None:
        sys.exit(f"No available {profile} iPhone simulator with iOS 18 or newer")
    print(device)
