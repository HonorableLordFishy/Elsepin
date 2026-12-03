"""Project only validated synthetic marker-probe records; never print raw input."""
import argparse
import json
from pathlib import Path
import subprocess
import uuid

JOURNEYS = ("marker_paged", "marker_active", "marker_idle")
EVENTS = {"swiftui_initial", "swiftui_changed", "discovery", "attached", "native_changed", "next_turn", "detached"}
KEYS = {"sequence", "probe", "generation", "event", "native", "usage", "matches", "milliseconds"}


def project(raw):
    if not isinstance(raw, bytes) or len(raw) > 32_768:
        raise ValueError("invalid_trace")
    rows = json.loads(raw)
    if not isinstance(rows, list) or not 1 <= len(rows) <= 80:
        raise ValueError("invalid_trace")
    previous_time = -1
    for sequence, row in enumerate(rows, 1):
        if not isinstance(row, dict) or set(row) != KEYS:
            raise ValueError("invalid_trace")
        if (row["event"] not in EVENTS or row["usage"] not in {"held", "moving"}
                or any(type(row[key]) is not int for key in ("sequence", "probe", "generation", "native", "matches", "milliseconds"))
                or row["sequence"] != sequence or not 1 <= row["probe"] <= 100
                or not 0 <= row["generation"] <= 100 or row["native"] not in {-2, -1, 0, 1, 2}
                or row["matches"] not in {-1, 0, 1, 2}
                or not 0 <= row["milliseconds"] <= 600_000
                or row["milliseconds"] < previous_time):
            raise ValueError("invalid_trace")
        previous_time = row["milliseconds"]
    return rows


def main(device):
    try:
        if str(uuid.UUID(device)).upper() != device.upper():
            raise ValueError("invalid_device")
        command = ["xcrun", "simctl", "get_app_container", device, "com.n3mostudio.elsepin.validation", "data"]
        result = subprocess.run(command, capture_output=True, check=True, timeout=20)
        container = Path(result.stdout.decode("utf-8").strip())
        if len(result.stdout) > 8192 or not container.is_absolute():
            raise ValueError("invalid_container")
    except (OSError, ValueError, UnicodeError, subprocess.SubprocessError):
        print('MARKER_PROBE {"status":"container_unavailable"}', flush=True)
        return 1
    for journey in JOURNEYS:
        file = container / "Library/Caches" / ("marker-probe-" + journey + ".json")
        try:
            if file.stat().st_size > 32_768:
                raise ValueError("invalid_trace")
            rows = project(file.read_bytes())
        except (OSError, ValueError, TypeError):
            print("MARKER_PROBE " + json.dumps({"journey": journey, "status": "unavailable_or_invalid"}), flush=True)
            continue
        for row in rows:
            print("MARKER_PROBE " + json.dumps({"journey": journey, **row}, sort_keys=True), flush=True)
        if len(rows) == 80:
            print("MARKER_PROBE " + json.dumps({"journey": journey, "status": "possibly_capped"}), flush=True)
    return 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--device", required=True)
    raise SystemExit(main(parser.parse_args().device))
