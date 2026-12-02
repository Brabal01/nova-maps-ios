"""Export named Nova Maps simulator captures from Xcode result bundles."""

import json
import os
import re
import shutil
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory


SCREENSHOT = re.compile(r"V32-(\d{2}-[a-z0-9-]+)")
BUILD = Path("build")
BUNDLES = {
    "standard": "NovaMapsTests",
    "compact": "NovaMaps-compact",
    "large": "NovaMaps-large",
}


def export(bundle: Path, output: Path) -> int:
    with TemporaryDirectory() as temporary:
        temp = Path(temporary)
        subprocess.run(["xcrun", "xcresulttool", "export", "attachments", "--path",
                        str(bundle), "--output-path", str(temp)], check=True, timeout=90)
        manifest = temp / "manifest.json"
        if not manifest.exists():
            return 0
        count = 0
        for test in json.loads(manifest.read_text()):
            for attachment in test["attachments"]:
                label = attachment.get("suggestedHumanReadableName", "")
                match = SCREENSHOT.search(label)
                if match is None:
                    continue
                source = temp / attachment["exportedFileName"]
                if source.suffix.lower() != ".png":
                    continue
                output.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source, output / f"{match[1]}.png")
                count += 1
        return count


if __name__ == "__main__":
    required = os.getenv("REQUIRE_SCREENSHOTS", "true").lower() == "true"
    captured = 0
    for name, stem in BUNDLES.items():
        results = [path for path in BUILD.glob(f"{stem}*.xcresult") if (path / "Info.plist").is_file()]
        if results:
            result = max(results, key=lambda path: path.stat().st_mtime)
            try:
                count = export(result, BUILD / "screenshots" / name)
            except subprocess.SubprocessError as error:
                if required:
                    raise
                print(f"{name}: attachments unavailable from the incomplete result ({error})")
                continue
            print(f"{name}: {count} named simulator screenshots")
            captured += count
    if not captured and required:
        raise SystemExit("No named simulator screenshots in the available test results")
