"""Instrument a generated simulator copy, never the production map-options source."""
from pathlib import Path

ANCHOR = '''        Picker("Location icon", selection: $usage) {
            Text("When stopped").tag(MapLocationSymbol.Usage.held)
            Text("While moving").tag(MapLocationSymbol.Usage.moving)
        }'''
BACKGROUND = '''
        .background(ValidationMarkerPickerProbe(usage: usage)
            .allowsHitTesting(false).accessibilityHidden(true))'''
GUARD = '''#if !ELSEPIN_UI_TESTING || !targetEnvironment(simulator)
#error("Marker probe sources are simulator validation only")
#endif
'''


def marker_probe_sources(root: Path):
    relative = "Features/Map/MapOptionsMenu.swift"
    source = (root / "Locus" / relative).read_text(encoding="utf-8")
    if source.count(ANCHOR) != 1:
        raise ValueError("Map-options picker changed; review the passive validation probe")
    output = root / ".build/validation/MapOptionsMenu.swift"
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(GUARD + source.replace(ANCHOR, ANCHOR + BACKGROUND, 1), encoding="utf-8")
    return [relative], [{"path": ".build/validation/MapOptionsMenu.swift"}]
