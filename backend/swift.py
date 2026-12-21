"""Shared, process-isolated Swift entry point for the web app and MCP."""
import json
import os
import subprocess
from pathlib import Path
from threading import BoundedSemaphore

ROOT = Path(__file__).resolve().parents[1]
ENGINE = Path(os.getenv("ASTRAL_ENGINE", ROOT / "build/web/release/BirthChart"))
WORKERS = BoundedSemaphore(3)


class InputError(ValueError):
    pass


def calculate(operation, payload):
    if not ENGINE.is_file():
        raise RuntimeError("Build the Swift engine first (see README).")
    with WORKERS:
        result = subprocess.run([ENGINE, operation], input=json.dumps(payload, allow_nan=False).encode(),
                                capture_output=True, timeout=45)
    if result.returncode == 2:
        raise InputError("Check the date (1850–2049), local time, coordinates and calculation settings.")
    if result.returncode:
        raise RuntimeError("The Swift engine could not calculate this chart.")
    data = json.loads(result.stdout)
    # JSONEncoder keeps digits attached to the previous word.
    for chart in (data, data.get("boy_chart", {}), data.get("girl_chart", {})):
        sav = chart.get("ashtakavarga", {}).get("sarvashtakavarga", {})
        if "is337_valid" in sav:
            sav["is_337_valid"] = sav.pop("is337_valid")
    return data
