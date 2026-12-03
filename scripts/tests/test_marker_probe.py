import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from project_probe_trace import project
from validation_marker_probe import ANCHOR, BACKGROUND, GUARD, marker_probe_enabled, marker_probe_sources


def sample(**updates):
    record = dict(sequence=1, probe=1, generation=1, event="native_changed", native=1,
                  usage="held", matches=-1, milliseconds=123)
    record.update(updates)
    return record


class MarkerProbeTests(unittest.TestCase):
    def test_probe_requires_explicit_build_opt_in(self):
        self.assertFalse(marker_probe_enabled({}))
        self.assertFalse(marker_probe_enabled({"ELSEPIN_MARKER_PICKER_PROBE": "0"}))
        self.assertTrue(marker_probe_enabled({"ELSEPIN_MARKER_PICKER_PROBE": "1"}))
        for value in ["", "true", "false", "yes", "2"]:
            with self.subTest(value=value), self.assertRaises(ValueError):
                marker_probe_enabled({"ELSEPIN_MARKER_PICKER_PROBE": value})

    def test_default_keeps_production_source_and_ignores_stale_generated_copy(self):
        repo = Path(__file__).resolve().parents[2]
        production = (repo / "Locus/Features/Map/MapOptionsMenu.swift").read_bytes()
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            target = root / "Locus/Features/Map/MapOptionsMenu.swift"
            target.parent.mkdir(parents=True)
            target.write_bytes(production)
            self.assertEqual(marker_probe_sources(root), ([], []))
            self.assertEqual(target.read_bytes(), production)
            self.assertFalse((root / ".build").exists())
            _, sources = marker_probe_sources(root, enabled=True)
            generated = root / sources[0]["path"]
            previous_bytes = generated.read_bytes()
            self.assertEqual(marker_probe_sources(root), ([], []))
            self.assertEqual(generated.read_bytes(), previous_bytes)
            self.assertEqual(target.read_bytes(), production)

    def test_retains_native_swiftui_divergence_and_next_turn_order(self):
        rows = [sample(), sample(sequence=2, event="next_turn", usage="moving", milliseconds=124)]
        self.assertEqual(project(json.dumps(rows).encode()), rows)

    def test_rejects_unknown_or_unsafe_values_before_public_projection(self):
        for updates in [dict(event="arbitrary text"), dict(usage="unknown"), dict(native=3),
                        dict(probe=True), dict(milliseconds=-1), dict(matches=999), dict(extra="value")]:
            with self.subTest(updates=updates), self.assertRaises((ValueError, TypeError)):
                project(json.dumps([sample(**updates)]).encode())
        for raw in [b"[]", b"{}", b"not-json", b" " * 32769,
                    json.dumps([sample(sequence=2)]).encode(),
                    json.dumps([sample(milliseconds=200), sample(sequence=2, milliseconds=100)]).encode()]:
            with self.subTest(raw=raw[:80]), self.assertRaises((ValueError, TypeError)):
                project(raw)

    def test_generated_copy_preserves_current_production_source_and_rejects_drift(self):
        repo = Path(__file__).resolve().parents[2]
        production = (repo / "Locus/Features/Map/MapOptionsMenu.swift").read_bytes()
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            target = root / "Locus/Features/Map/MapOptionsMenu.swift"
            target.parent.mkdir(parents=True)
            target.write_bytes(production)
            excluded, sources = marker_probe_sources(root, enabled=True)
            generated = (root / sources[0]["path"]).read_text(encoding="utf-8")
            self.assertEqual(excluded, ["Features/Map/MapOptionsMenu.swift"])
            self.assertEqual(target.read_bytes(), production)
            original_text = production.decode("utf-8").replace("\r\n", "\n")
            self.assertEqual(generated, GUARD + original_text.replace(ANCHOR, ANCHOR + BACKGROUND, 1))
            for source in ["missing anchor", ANCHOR + "\n" + ANCHOR]:
                target.write_text(source, encoding="utf-8")
                with self.assertRaises(ValueError):
                    marker_probe_sources(root, enabled=True)


if __name__ == "__main__":
    unittest.main()
