"""Publish only bounded numeric observations from the synthetic joystick trial."""

import argparse
import json
import math
from pathlib import Path
import re

FIELDS = {
    "target_mph", "accepted_mph", "accepted_path_mph", "accepted", "accepted_per_s",
    "median_dispatch_ms", "median_adapter_ms", "max_dispatch_ms", "max_adapter_ms", "elapsed_ms", "stick_magnitude",
    "marker_inputs", "interpolations_requested", "camera_callbacks", "recenters_requested",
    "camera_start_m", "camera_end_m", "follow_start", "follow_end", "cpu_us",
    "peak_rss_start_bytes", "peak_rss_end_bytes",
}
LANES = {
    "timer_overrun", "pre_adapter", "ack_to_actor", "actor_handling",
    "ack_to_marker", "marker_handler", "camera_handler",
}
PROFILE_FIELDS = {f"{lane}_{field}" for lane in LANES for field in ("n", "median_ms", "max_ms", "total_ms")}
MAP_SOURCE = Path("Elsepin/Features/Map/MapHomeView.swift")


def focused_compiler_errors(lines, source_lines):
    pattern = re.compile(r"(?:^|/)Elsepin/Features/Map/MapHomeView[.]swift:(\d{1,5}):\d{1,4}: error: (.{1,220})$")
    for line in lines:
        match = pattern.search(line.rstrip())
        if not match:
            continue
        index = int(match[1]) - 1
        if not 0 <= index < len(source_lines):
            continue
        source = source_lines[index]
        if "joystickScreenPoint(" in source:
            statement = "main_actor_projection"
        elif "pitch: Double(sketchViewport.camera?.pitch" in source:
            statement = "normalized_uikit_pitch"
        else:
            continue
        # Keep the message for the two known statements only. Never emit
        # diagnostics carrying paths, interpolation or other source text.
        message = match[2] if re.fullmatch(r"[A-Za-z0-9 .,:'?()\-‘’]{1,220}", match[2]) else "compiler diagnostic withheld"
        yield {"source": MAP_SOURCE.as_posix(), "line": index + 1,
               "statement": statement, "message": message}


def read_trials(lines):
    trials = []
    for line in lines:
        match = re.search(r"(?:^|\s)ELSEPIN_JOYSTICK_CAPTURE (\{[^\r\n]{1,6500}\})\s*$", line)
        if not match:
            continue
        try:
            row = json.loads(match[1])
        except ValueError:
            continue
        if (isinstance(row, dict) and set(row) == FIELDS | PROFILE_FIELDS
                and all(type(v) in (float, int) and 0 <= v <= 1e11 and math.isfinite(v) for v in row.values())
                and row["target_mph"] in (3, 85, 200)
                and all(row[field] in (0, 1) for field in ("follow_start", "follow_end"))
                and all(0 <= row[lane + "_n"] <= 128 for lane in LANES)
                and all(row[lane + "_n"] > 0 for lane in ("timer_overrun", "pre_adapter", "ack_to_actor"))):
            trials.append(row)
        if len(trials) == 4:
            break
    return trials


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--compiler", action="store_true")
    args = parser.parse_args()
    if args.compiler:
        with args.log.open(encoding="utf-8", errors="replace") as log:
            for row in focused_compiler_errors(log, MAP_SOURCE.read_text(encoding="utf-8").splitlines()):
                print("JOYSTICK_MAP_COMPILE_ERROR " + json.dumps(row, sort_keys=True))
        return 0
    with args.log.open(encoding="utf-8", errors="replace") as log:
        trials = read_trials(log)
    for row in trials[:3]:
        print("JOYSTICK_MAP_CAPTURE " + json.dumps(row, sort_keys=True, allow_nan=False))
    print("JOYSTICK_CAPTURE_VALID_ROWS", len(trials))
    return 0 if [row["target_mph"] for row in trials] == [3, 85, 200] else 1


if __name__ == "__main__":
    raise SystemExit(main())
