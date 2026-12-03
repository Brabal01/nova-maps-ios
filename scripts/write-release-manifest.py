"""Generate release-manifest.json linking IPA, SHA-256, Git metadata, and CI gate results."""

import argparse
import json
import os
from datetime import datetime, timezone
from pathlib import Path


def load_json(path: Path | None) -> dict:
    if path and path.is_file():
        return json.loads(path.read_text(encoding="utf-8"))
    return {}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mode", choices=["fast", "full"], default="full")
    parser.add_argument("--ipa-validation", type=Path, required=True)
    parser.add_argument("--test-report", type=Path, required=False)
    parser.add_argument("--build-outcome", default="success")
    parser.add_argument("--debug-outcome", default="NOT RUN")
    parser.add_argument("--release-smoke-outcome", default="NOT RUN")
    parser.add_argument("--has-flaky", default="false")
    parser.add_argument("--output", type=Path, default=Path("build/artifacts/release-manifest.json"))
    args = parser.parse_args()

    ipa_val = load_json(args.ipa_validation)
    test_rep = load_json(args.test_report)

    build_ok = args.build_outcome == "success"
    ipa_ok = bool(ipa_val.get("passed", False))

    if args.mode == "fast":
        verification_status = (
            "UNVERIFIED — DEVICE TEST BUILD"
            if (build_ok and ipa_ok)
            else "FAILED — VALIDATION ERROR"
        )
        distribution_status = verification_status
        automated_tests_status = "NOT RUN"
        gates = {
            "releaseBuild": args.build_outcome,
            "ipaValidation": "passed" if ipa_ok else "failed",
            "automatedTests": "NOT RUN",
        }
    else:
        debug_ok = args.debug_outcome == "success"
        release_ok = args.release_smoke_outcome == "success"
        no_flaky = args.has_flaky.lower() != "true"
        verified = build_ok and ipa_ok and debug_ok and release_ok and no_flaky
        verification_status = "VERIFIED" if verified else "UNVERIFIED — DIAGNOSTIC BUILD"
        distribution_status = "VERIFIED" if verified else "UNVERIFIED"
        automated_tests_status = "PASSED" if (debug_ok and release_ok and no_flaky) else "FAILED"
        gates = {
            "releaseBuild": args.build_outcome,
            "ipaValidation": "passed" if ipa_ok else "failed",
            "debugTests": args.debug_outcome,
            "releaseSmokeTests": args.release_smoke_outcome,
            "flakyFree": "passed" if no_flaky else "failed",
        }

    manifest = {
        "buildMode": args.mode,
        "distributionStatus": distribution_status,
        "verificationStatus": verification_status,
        "automatedTestsStatus": automated_tests_status,
        "generatedAt": datetime.now(timezone.utc).isoformat(),
        "version": ipa_val.get("version", ""),
        "build": ipa_val.get("build", ""),
        "bundleIdentifier": ipa_val.get("bundleIdentifier", "cz.novamaps.ios"),
        "configuration": "SideStore",
        "gitCommit": os.getenv("GITHUB_SHA", "local"),
        "gitBranch": os.getenv("GITHUB_REF_NAME", "local"),
        "workflowRunId": os.getenv("GITHUB_RUN_ID", ""),
        "ipaFilename": Path(ipa_val.get("ipaPath", "")).name if ipa_val.get("ipaPath") else "",
        "ipaSha256": ipa_val.get("sha256", ""),
        "ipaSizeBytes": ipa_val.get("sizeBytes", 0),
        "gates": gates,
        "testSummary": (
            {"status": "NOT RUN"}
            if args.mode == "fast"
            else {
                "debug": test_rep.get("debug", {}),
                "releaseSmoke": test_rep.get("releaseSmoke", {}),
                "flakyCount": test_rep.get("totalFlaky", 0),
                "failedCount": test_rep.get("totalFailed", 0),
            }
        ),
    }

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(manifest, indent=2, sort_keys=True), encoding="utf-8")

    summary_path = os.getenv("GITHUB_STEP_SUMMARY")
    if summary_path:
        with Path(summary_path).open("a", encoding="utf-8") as handle:
            handle.write(
                f"\n### Release Distribution ({args.mode.upper()}): **{manifest['verificationStatus']}**\n"
                f"- Version: `{manifest['version']} ({manifest['build']})`\n"
                f"- Commit: `{manifest['gitCommit'][:7]}` on `{manifest['gitBranch']}`\n"
                f"- Automated tests: `{manifest['automatedTestsStatus']}`\n"
                f"- IPA: `{manifest['ipaFilename']}`\n"
                f"- SHA-256: `{manifest['ipaSha256']}`\n"
            )

    print(f"Release manifest written to {args.output} ({manifest['verificationStatus']})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
