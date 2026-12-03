"""Analyze Xcode simulator test logs and .xcresult bundles to detect failures and flaky retries."""

import argparse
import json
import os
import re
import sys
from collections import defaultdict
from pathlib import Path


# Matches standard XCTest log lines:
# Test Case '-[NovaMapsTests.Foo testBar]' passed (0.012 seconds).
# Test Case '-[NovaMapsTests.Foo testBar]' failed (1.234 seconds).
TEST_CASE_RE = re.compile(
    r"Test Case '([^']+)'\s+(passed|failed|skipped)\s+\(([\d.]+)\s+seconds\)",
    re.IGNORECASE,
)


def parse_log_file(path: Path) -> dict[str, list[str]]:
    outcomes: dict[str, list[str]] = defaultdict(list)
    if not path.is_file():
        return outcomes
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        match = TEST_CASE_RE.search(line)
        if match:
            name = match.group(1).strip()
            status = match.group(2).lower()
            outcomes[name].append(status)
    return outcomes


def merge_outcomes(paths: list[Path]) -> dict[str, list[str]]:
    merged: dict[str, list[str]] = defaultdict(list)
    for path in paths:
        for name, statuses in parse_log_file(path).items():
            merged[name].extend(statuses)
    return merged


def write_github_output(values: dict[str, str]) -> None:
    out_path = os.getenv("GITHUB_OUTPUT")
    if not out_path:
        return
    with Path(out_path).open("a", encoding="utf-8") as handle:
        for key, value in values.items():
            handle.write(f"{key}={value}\n")


def write_step_summary(markdown: str) -> None:
    summary_path = os.getenv("GITHUB_STEP_SUMMARY")
    if not summary_path:
        return
    with Path(summary_path).open("a", encoding="utf-8") as handle:
        handle.write(markdown + "\n")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--logs", nargs="*", type=Path, default=[])
    parser.add_argument("--release-log", type=Path, default=None)
    parser.add_argument("--output", type=Path, default=Path("build/logs/test-report.json"))
    args = parser.parse_args()

    debug_outcomes = merge_outcomes(args.logs)
    release_outcomes = parse_log_file(args.release_log) if args.release_log else {}

    def classify(outcomes: dict[str, list[str]]) -> dict:
        passed = []
        failed = []
        flaky = []
        skipped = []
        for test_name, attempts in sorted(outcomes.items()):
            if "failed" in attempts and "passed" in attempts:
                flaky.append({"test": test_name, "attempts": attempts})
            elif attempts[-1] == "failed":
                failed.append({"test": test_name, "attempts": attempts})
            elif attempts[-1] == "skipped":
                skipped.append(test_name)
            else:
                passed.append(test_name)
        return {
            "total": len(outcomes),
            "passedCount": len(passed),
            "failedCount": len(failed),
            "flakyCount": len(flaky),
            "skippedCount": len(skipped),
            "failed": failed,
            "flaky": flaky,
            "skipped": skipped,
        }

    debug_summary = classify(debug_outcomes)
    release_summary = classify(release_outcomes)

    total_flaky = debug_summary["flakyCount"] + release_summary["flakyCount"]
    total_failed = debug_summary["failedCount"] + release_summary["failedCount"]

    report = {
        "debug": debug_summary,
        "releaseSmoke": release_summary,
        "totalFailed": total_failed,
        "totalFlaky": total_flaky,
        "flakyTests": debug_summary["flaky"] + release_summary["flaky"],
        "failedTests": debug_summary["failed"] + release_summary["failed"],
    }

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True), encoding="utf-8")

    lines = [
        "## Nova Maps CI Test & Flaky Report",
        "",
        "| Suite | Total | Passed | Failed | Flaky (retried) | Skipped |",
        "| --- | ---: | ---: | ---: | ---: | ---: |",
        f"| Debug (Unit + UI) | {debug_summary['total']} | {debug_summary['passedCount']} | {debug_summary['failedCount']} | {debug_summary['flakyCount']} | {debug_summary['skippedCount']} |",
        f"| Release Smoke (`SideStore`) | {release_summary['total']} | {release_summary['passedCount']} | {release_summary['failedCount']} | {release_summary['flakyCount']} | {release_summary['skippedCount']} |",
        "",
    ]

    if report["failedTests"]:
        lines.append("### Failed Tests")
        for item in report["failedTests"]:
            lines.append(f"- `{item['test']}` ({', '.join(item['attempts'])})")
        lines.append("")

    if report["flakyTests"]:
        lines.append("### Flaky Tests Detected (Failed then Passed on Retry — Blocks Verified IPA)")
        for item in report["flakyTests"]:
            lines.append(f"- `{item['test']}` ({', '.join(item['attempts'])})")
        lines.append("")

    markdown = "\n".join(lines)
    print(markdown)
    write_step_summary(markdown)
    write_github_output({
        "has_flaky": "true" if total_flaky > 0 else "false",
        "failed_count": str(total_failed),
        "flaky_count": str(total_flaky),
        "debug_passed": str(debug_summary["passedCount"]),
        "release_passed": str(release_summary["passedCount"]),
    })
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
