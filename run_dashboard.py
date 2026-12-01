"""
Launch the TRISHUL Verification & Waveform Dashboard in your browser.
Usage:
    python run_dashboard.py
    python run_dashboard.py --port 8050 --no-browser
"""

from __future__ import annotations

import argparse
import threading
import webbrowser

from dashboard.server import create_app


def main() -> None:
    parser = argparse.ArgumentParser(description="Launch TRISHUL Local Verification Dashboard")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8050)
    parser.add_argument("--no-browser", action="store_true", help="Do not auto-open the browser")
    args = parser.parse_args()

    url = f"http://{args.host}:{args.port}"
    print(f"TRISHUL Dashboard running at {url} (Ctrl+C to stop)")

    if not args.no_browser:
        threading.Timer(1.0, lambda: webbrowser.open(url)).start()

    app = create_app()
    app.run(host=args.host, port=args.port, debug=False, use_reloader=False)


if __name__ == "__main__":
    main()
