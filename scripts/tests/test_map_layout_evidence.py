"""Verify that the new screenshot labels export only from their own journeys."""
from base64 import b64decode
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from export_map_zoom_evidence import export

PNG = b64decode(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aW6sAAAAASUVORK5CYII="
)
CAPTURES = {
    "testHeldLocationReopensUnverifiedUntilExplicitStop": {"held-place-label"},
    "testSolidAndGlassChangeRenderedMapControlPreview": {"saved-pin-visibility-settings"},
    "testRestorePreviousPathAfterReopeningKeepsNewSpeed": {
        "route-planner-after-path-restore", "route-leg-recalculated-drive", "route-leg-restored-walk",
    },
    "testSavedPinsCrossCutoffDuringPinchAndStayVisibleWhenRotated": {"moving-route-close", "moving-route-wide"},
}


class LayoutEvidenceExportTests(unittest.TestCase):
    def test_disposable_map_captures_require_the_owning_journey(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "attachments"
            source.mkdir()
            manifest = source / "manifest.json"
            tests = []

            def attachment(title, data=PNG):
                name = f"image-{len(list(source.iterdir()))}.png"
                (source / name).write_bytes(data)
                return {"exportedFileName": name, "suggestedHumanReadableName": title}

            for method, names in CAPTURES.items():
                tests.append({
                    "testIdentifier": f"ElsepinFlowUITests/{method}()",
                    "attachments": [
                        *[attachment(f"{name}_0.png") for name in sorted(names)],
                        attachment("saved-private-screen_0.png"),
                        attachment(f"{sorted(names)[0]}-extra_0.png"),
                    ],
                })
            tests.append({
                "testIdentifier": "ElsepinFlowUITests/testUnrelatedJourney()",
                "attachments": [attachment("moving-route-wide_0.png", PNG + b"unrelated")],
            })
            manifest.write_text(json.dumps(tests), encoding="utf-8")
            ignored = source.parent / "benchmark-only"
            export(source, ignored)
            self.assertFalse(ignored.exists())

            output = source.parent / "layout"
            export(source, output, layout=True)
            expected = {f"{name}.png" for names in CAPTURES.values() for name in names}
            self.assertEqual({file.name for file in output.iterdir()}, expected)
            for path in output.iterdir():
                self.assertEqual(path.read_bytes(), PNG)
