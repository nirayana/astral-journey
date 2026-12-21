"""Run the same application as run.py on the preview port."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from backend.server import ChartHandler, ROOT, main

if __name__ == "__main__":
    main()
