"""Keep the map benchmark's explicitly named crops and measurements."""

import argparse
import json
from pathlib import Path
import re

TEST = "ElsepinPerformanceUITests/testFirstAndRepeatProductionMapZoom"
WORKLOAD = r"map-zoom-(empty|pins|route)-"
IMAGE = re.compile(WORKLOAD + r"(first|repeat)-(initial|useful-proxy|final)(?:_|\.|$)")
MEASUREMENTS = re.compile(WORKLOAD + r"measurements(?:_|\.|$)")
PNG_HEADER = b"\x89PNG\r\n\x1a\n"


def export(source, destination):
    manifest = source / "manifest.json"
    if not manifest.is_file():
        return
    tests = json.loads(manifest.read_text(encoding="utf-8"))
    for index, test in enumerate(tests):
        if TEST not in test.get("testIdentifier", ""):
            continue
        attachments = test.get("attachments", [])
        for attachment in attachments:
            exported = attachment.get("exportedFileName", "")
            if not exported or Path(exported).name != exported:
                continue
            path = source / exported
            if not path.is_file():
                continue
            title = attachment.get("suggestedHumanReadableName", "")
            image = IMAGE.match(title)
            measurement = MEASUREMENTS.match(title)
            if image and path.stat().st_size <= 4_000_000:
                content = path.read_bytes()
                if content.startswith(PNG_HEADER):
                    workload, phase, label = image.groups()
                    destination.mkdir(parents=True, exist_ok=True)
                    (destination / f"{index}-{workload}-{phase}-{label}.png").write_bytes(content)
            if measurement and path.stat().st_size <= 24_000:
                content = json.loads(path.read_text(encoding="utf-8"))
                if isinstance(content, list) and [entry.get("phase") for entry in content] == ["first", "repeat"]:
                    destination.mkdir(parents=True, exist_ok=True)
                    (destination / f"{index}-{measurement[1]}-measurements.json").write_text(
                        json.dumps(content, indent=2) + "\n", encoding="utf-8"
                    )
            # The general validation artifact should omit automatic full-screen
            # captures and duplicate crops from this particular benchmark.
            path.unlink()
        test["attachments"] = []
    manifest.write_text(json.dumps(tests, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    export(args.source, args.destination)
