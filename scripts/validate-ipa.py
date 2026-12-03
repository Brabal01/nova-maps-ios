"""Strict Release IPA validator for Nova Maps SideStore distribution (Milestone 5)."""

import argparse
import hashlib
import json
import plistlib
import re
import stat
import subprocess
import sys
import tempfile
from pathlib import Path
from zipfile import ZipFile


FORBIDDEN_DEBUG_MARKERS = [
    "--nova-uitest-fixtures",
    "InterfaceFixtures",
    "debugTrafficPreview",
    "openNavigationSimulation",
    "Demo traffic preview",
]

FORBIDDEN_API_KEY_PATTERNS = [
    ("google_api_key", re.compile(rb"AIza[0-9A-Za-z_-]{35}")),
    ("google_oauth_secret", re.compile(rb"GOCSPX-[0-9A-Za-z_-]{28}")),
]


def parse_project_versions(project_yml: Path) -> tuple[str | None, str | None]:
    text = project_yml.read_text(encoding="utf-8")
    ver_match = re.search(r'MARKETING_VERSION:\s*"?([^"\s]+)"?', text)
    bld_match = re.search(r'CURRENT_PROJECT_VERSION:\s*"?([^"\s]+)"?', text)
    return (ver_match.group(1) if ver_match else None, bld_match.group(1) if bld_match else None)


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def run_cmd(cmd: list[str]) -> tuple[int, str, str]:
    proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
    return proc.returncode, proc.stdout, proc.stderr


def validate_ipa(ipa_path: Path, project_yml: Path | None, output_json: Path | None) -> int:
    errors: list[str] = []
    checks: dict[str, bool | str] = {}

    if not ipa_path.is_file():
        print(f"ERROR: IPA not found: {ipa_path}", file=sys.stderr)
        return 1

    expected_version, expected_build = (None, None)
    if project_yml and project_yml.is_file():
        expected_version, expected_build = parse_project_versions(project_yml)

    ipa_sha256 = sha256_file(ipa_path)
    checks["sha256"] = ipa_sha256

    with ZipFile(ipa_path) as archive:
        if archive.testzip() is not None:
            errors.append("ZIP CRC verification failed")
            checks["zipCrc"] = False
        else:
            checks["zipCrc"] = True

        names = archive.namelist()
        app_bundles = sorted({
            parts[1]
            for name in names
            for parts in [name.split("/")]
            if len(parts) >= 2 and parts[0] == "Payload" and parts[1].endswith(".app")
        })
        if len(app_bundles) != 1:
            errors.append(f"Expected exactly 1 .app bundle under Payload/, found: {app_bundles}")
            checks["singleAppBundle"] = False
        else:
            checks["singleAppBundle"] = True

        app_name = app_bundles[0] if app_bundles else "NovaMaps.app"
        prefix = f"Payload/{app_name}/"

        # Verify no files exist outside Payload/<App>.app/
        outside = [n for n in names if not n.startswith(prefix) and n != "Payload/" and n != prefix]
        if outside:
            errors.append(f"Unexpected entries outside {prefix}: {outside[:5]}")
            checks["cleanPayload"] = False
        else:
            checks["cleanPayload"] = True

        # Check forbidden signing / entitlement resources
        forbidden_files = [
            n for n in names
            if "_CodeSignature" in n or n.endswith("embedded.mobileprovision") or n.endswith(".entitlements")
        ]
        if forbidden_files:
            errors.append(f"Unexpected signing or entitlement files in unsigned SideStore IPA: {forbidden_files[:5]}")
            checks["noUnexpectedEntitlementsOrSignatures"] = False
        else:
            checks["noUnexpectedEntitlementsOrSignatures"] = True

        # Check Info.plist
        info_path = prefix + "Info.plist"
        info: dict = {}
        if info_path not in names:
            errors.append("Missing Info.plist in app bundle")
        else:
            info = plistlib.loads(archive.read(info_path))
            bundle_id = info.get("CFBundleIdentifier")
            min_os = info.get("MinimumOSVersion")
            version = str(info.get("CFBundleShortVersionString", ""))
            build = str(info.get("CFBundleVersion", ""))
            bg_modes = sorted(info.get("UIBackgroundModes", []))
            edition = info.get("NovaBuildEdition")

            checks["bundleIdentifier"] = bundle_id == "cz.novamaps.ios"
            if not checks["bundleIdentifier"]:
                errors.append(f"Unexpected CFBundleIdentifier: {bundle_id}")

            checks["minimumOSVersion"] = min_os == "18.0"
            if not checks["minimumOSVersion"]:
                errors.append(f"Unexpected MinimumOSVersion: {min_os}")

            checks["sideStoreEdition"] = edition == "SideStore"
            if not checks["sideStoreEdition"]:
                errors.append(f"Unexpected NovaBuildEdition: {edition}")

            checks["versionMatchesProject"] = (expected_version is None or version == expected_version)
            if not checks["versionMatchesProject"]:
                errors.append(f"Version mismatch: IPA={version}, project.yml={expected_version}")

            checks["buildMatchesProject"] = (expected_build is None or build == expected_build)
            if not checks["buildMatchesProject"]:
                errors.append(f"Build mismatch: IPA={build}, project.yml={expected_build}")

            checks["backgroundModes"] = bg_modes == ["audio", "location"]
            if not checks["backgroundModes"]:
                errors.append(f"Unexpected UIBackgroundModes: {bg_modes}")

            has_when_in_use = bool(info.get("NSLocationWhenInUseUsageDescription"))
            has_always = any(k.startswith("NSLocationAlways") for k in info)
            checks["locationUsageDescription"] = has_when_in_use and not has_always
            if not checks["locationUsageDescription"]:
                errors.append("Expected NSLocationWhenInUseUsageDescription without NSLocationAlways*")

        # Check English & Czech localizations
        en_strings = prefix + "en.lproj/Localizable.strings"
        cs_strings = prefix + "cs.lproj/Localizable.strings"
        has_en = en_strings in names and archive.getinfo(en_strings).file_size > 0
        has_cs = cs_strings in names and archive.getinfo(cs_strings).file_size > 0
        checks["localizationsENandCS"] = has_en and has_cs
        if not checks["localizationsENandCS"]:
            errors.append(f"Missing required localization files (en={has_en}, cs={has_cs})")

        # Check Privacy Manifest
        privacy_path = prefix + "PrivacyInfo.xcprivacy"
        if privacy_path not in names:
            errors.append("Missing PrivacyInfo.xcprivacy in app bundle")
            checks["privacyManifest"] = False
        else:
            try:
                privacy_plist = plistlib.loads(archive.read(privacy_path))
                valid_privacy = isinstance(privacy_plist.get("NSPrivacyAccessedAPITypes"), list)
                checks["privacyManifest"] = valid_privacy
                if not valid_privacy:
                    errors.append("PrivacyInfo.xcprivacy missing NSPrivacyAccessedAPITypes list")
            except Exception as exc:
                errors.append(f"Invalid PrivacyInfo.xcprivacy plist: {exc}")
                checks["privacyManifest"] = False

        # Extract executable to inspect ARM64 architecture and absence of Debug fixture symbols
        executable_name = info.get("CFBundleExecutable", "NovaMaps")
        exec_member = prefix + executable_name
        if exec_member not in names:
            errors.append(f"Missing executable {exec_member}")
            checks["arm64Architecture"] = False
            checks["noDebugFixturesInBinary"] = False
        else:
            exec_info = archive.getinfo(exec_member)
            has_exec_bit = bool((exec_info.external_attr >> 16) & stat.S_IXUSR)
            checks["executablePermission"] = has_exec_bit
            if not has_exec_bit:
                errors.append("Executable permission bit missing in IPA")

            with tempfile.TemporaryDirectory() as tmpdir:
                bin_path = Path(tmpdir) / executable_name
                bin_path.write_bytes(archive.read(exec_member))

                # Check arm64 via xcrun lipo when on macOS
                rc, out, _ = run_cmd(["xcrun", "lipo", "-archs", str(bin_path)])
                if rc == 0:
                    archs = out.strip()
                    checks["arm64Architecture"] = archs == "arm64"
                    if archs != "arm64":
                        errors.append(f"Expected arm64 architecture, got: {archs}")
                else:
                    checks["arm64Architecture"] = "skipped-non-macos"

                # Scan binary bytes for leaked Debug fixture strings
                raw_bytes = bin_path.read_bytes()
                leaked = [
                    marker for marker in FORBIDDEN_DEBUG_MARKERS
                    if marker.encode("utf-8") in raw_bytes
                ]
                checks["noDebugFixturesInBinary"] = len(leaked) == 0
                if leaked:
                    errors.append(f"Detected Debug fixture markers in Release binary: {leaked}")

                # Scan binary and Info.plist for embedded live API keys
                plist_bytes = archive.read(info_path) if info_path in names else b""
                leaked_keys = [
                    label for label, pattern in FORBIDDEN_API_KEY_PATTERNS
                    if pattern.search(raw_bytes) or pattern.search(plist_bytes)
                ]
                checks["noEmbeddedApiKeys"] = len(leaked_keys) == 0
                if leaked_keys:
                    errors.append(f"Detected embedded API key patterns in Release IPA: {leaked_keys}")

    report = {
        "ipaPath": str(ipa_path),
        "version": str(info.get("CFBundleShortVersionString", "")),
        "build": str(info.get("CFBundleVersion", "")),
        "bundleIdentifier": info.get("CFBundleIdentifier", ""),
        "sha256": ipa_sha256,
        "sizeBytes": ipa_path.stat().st_size,
        "passed": len(errors) == 0,
        "checks": checks,
        "errors": errors,
    }

    if output_json:
        output_json.parent.mkdir(parents=True, exist_ok=True)
        output_json.write_text(json.dumps(report, indent=2, sort_keys=True), encoding="utf-8")

    print(f"IPA Validation: {'PASSED' if report['passed'] else 'FAILED'}")
    print(f"  Version: {report['version']} ({report['build']}), Bundle: {report['bundleIdentifier']}")
    print(f"  SHA-256: {report['sha256']}")
    for err in errors:
        print(f"  ERROR: {err}", file=sys.stderr)

    return 0 if report["passed"] else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", type=Path)
    parser.add_argument("--project", type=Path, default=Path("project.yml"))
    parser.add_argument("--output", type=Path, default=None)
    args = parser.parse_args()
    raise SystemExit(validate_ipa(args.ipa, args.project, args.output))
