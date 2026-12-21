#!/usr/bin/env python3
"""
Vedic Kundli Application Launcher.
Starts the high-speed local HTTP backend server and launches the browser.
"""

import os
import sys
import webbrowser
from backend.server import run_server
from backend.swift import ENGINE

DEFAULT_PORT = 8765

def main():
    if not ENGINE.is_file():
        sys.exit("Build the engine first with swift build --package-path web --scratch-path build/web -c release")
    port = DEFAULT_PORT
    if len(sys.argv) > 1:
        try:
            port = int(sys.argv[1])
        except ValueError:
            pass

    url = f"http://localhost:{port}/"
    print("=" * 65)
    print("      🕉️   VEDIC KUNDLI APPLICATION   🕉️")
    print("      High-Precision Ephemeris & Parashari Analytics")
    print("=" * 65)
    print(f"✨ Local Web UI: {url}")
    print("✨ Powered by AstralEngine · Nirayana DE440s")
    print("✨ Press Ctrl+C to stop the server anytime.")
    print("=" * 65)

    # Open browser automatically if not running headless
    try:
        webbrowser.open(url)
    except Exception:
        pass

    run_server(port)

if __name__ == "__main__":
    main()
