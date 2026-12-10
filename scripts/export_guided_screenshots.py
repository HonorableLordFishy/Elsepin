"""Export the named, clean PNG attachments from the guided-welcome XCTest journey."""
import json
from pathlib import Path
import re
import shutil
import sys


def export(attachments: Path, destination: Path) -> None:
    records = json.loads((attachments / "manifest.json").read_text())
    captures = {}
    for record in records:
        for attachment in record["attachments"]:
            name = attachment["suggestedHumanReadableName"]
            match = re.match(r"(guided-(\d{2})-[a-z-]+)(?:_|\.png$)", name)
            if match and attachment["exportedFileName"].endswith(".png"):
                key = match[1]
                if key not in captures or attachment["timestamp"] > captures[key]["timestamp"]:
                    captures[key] = attachment
    expected = list(range(1, 16))
    if sorted(int(name.split("-")[1]) for name in captures) != expected:
        raise ValueError(f"Incomplete screenshot set: {', '.join(sorted(captures))}")
    destination.mkdir(parents=True, exist_ok=True)
    for name, attachment in captures.items():
        shutil.copyfile(attachments / attachment["exportedFileName"], destination / f"{name}.png")


if __name__ == "__main__":
    export(Path(sys.argv[1]), Path(sys.argv[2]))
