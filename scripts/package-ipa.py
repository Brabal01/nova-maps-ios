"""Package and verify an unsigned SideStore device build."""

import argparse
import plistlib
import stat
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile


def package(app: Path, destination: Path) -> None:
    with (app / "Info.plist").open("rb") as stream:
        info = plistlib.load(stream)
    executable = app / info["CFBundleExecutable"]
    if info.get("NovaBuildEdition") != "SideStore" or info.get("CFBundlePackageType") != "APPL":
        raise ValueError("Expected the SideStore application bundle")
    if info.get("DTPlatformName") != "iphoneos" or not executable.is_file():
        raise ValueError("Expected a complete iPhone device build")
    if info.get("CFBundleIdentifier") != "cz.novamaps.ios" or info.get("MinimumOSVersion") != "18.0":
        raise ValueError("Unexpected device bundle identifier or minimum iOS")
    if destination.name != f"NovaMaps-v{info['CFBundleShortVersionString']}-SideStore.ipa":
        raise ValueError("IPA filename does not match the bundle version")
    if not str(info.get("CFBundleVersion", "")).isdigit():
        raise ValueError("Expected a numeric build number")
    if sorted(info.get("UIBackgroundModes", [])) != ["audio", "location"]:
        raise ValueError("Expected navigation background location and audio")
    if not info.get("NSLocationWhenInUseUsageDescription") or any(
        key.startswith("NSLocationAlways") for key in info
    ):
        raise ValueError("Expected When In Use location without Always authorization")
    for item in app.rglob("*"):
        if item.is_symlink() or item.name in {"_CodeSignature", "embedded.mobileprovision"}:
            raise ValueError(f"Unexpected link or signing resource in bundle: {item}")
    if not executable.stat().st_mode & stat.S_IXUSR:
        raise ValueError("App executable permission is missing")

    prefix = f"Payload/{app.name}/"
    temporary = destination.with_suffix(".ipa.part")
    try:
        with ZipFile(temporary, "w", ZIP_DEFLATED) as archive:
            for entry in sorted(app.rglob("*")):
                archive.write(entry, prefix + entry.relative_to(app).as_posix())
        with ZipFile(temporary) as archive:
            if archive.testzip() is not None:
                raise ValueError("IPA archive has an invalid CRC")
            if not all(name.startswith(prefix) for name in archive.namelist()):
                raise ValueError("IPA contains files outside its Payload bundle")
            binary = archive.getinfo(prefix + executable.name)
            if not (binary.external_attr >> 16) & stat.S_IXUSR:
                raise ValueError("IPA lost executable permission")
        temporary.replace(destination)
    finally:
        temporary.unlink(missing_ok=True)
    print(f"Verified IPA structure: {destination}")
    print(f"Verified {info['CFBundleIdentifier']} {info['CFBundleShortVersionString']} ({info['CFBundleVersion']})")
    print("Verified iOS 18.0, background location and audio, and When In Use authorization description")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    package(args.app, args.destination)
