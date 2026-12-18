"""Connect to a bridge on this phone. Only save a new key after a v4 pong."""
import getpass
import json
import os
from pathlib import Path
import sys
from llr import Bridge, CONFIG, private_write


def connect():
    if os.getenv("LLR_HOST") or os.getenv("LLR_TOKEN") or Path("llr_bridge.json").exists():
        raise SystemExit("Custom connection settings found. Use python3 llr.py ping, then codex.")
    previous = None
    if CONFIG.exists():
        try:
            cfg = json.loads(CONFIG.read_text(encoding="utf8"))
            host, token = cfg["host"], cfg["token"]
            previous = token
        except (ValueError, KeyError, TypeError, OSError):
            raise SystemExit("Check ~/.llr_bridge.json. Your file was left untouched.") from None
        if not isinstance(host, str) or not isinstance(token, str):
            raise SystemExit("Check the host and token in ~/.llr_bridge.json.")
        if host.split(":")[0] not in ("127.0.0.1", "localhost"):
            raise SystemExit("Saved address is not local. Use python3 llr.py ping, then codex.")
    else:
        host, token = "127.0.0.1:8765", ""
    if not token:
        print("Start LLR_Remote_Bridge in the launcher. Keep port 8765.")
    while True:
        if not token:
            if not sys.stdin.isatty():
                raise SystemExit("Open an interactive terminal to enter your token.")
            token = getpass.getpass("Bridge token (hidden, Enter to cancel): ").strip()
            if not token:
                raise SystemExit("Cancelled. No changes.")
        try:
            pong = Bridge(host, token).command("ping")
        except ValueError as exc:
            if "401" in str(exc):
                print("Token rejected. Try the token from your running phone script.")
                token = ""
                continue
            raise SystemExit("Invalid bridge response. Check the token and port.") from None
        except OSError:
            if sys.stdin.isatty() and input(f"Offline at {host}. Start the bridge. Retry? [Y/n] ").lower() in ("", "y"):
                continue
            raise SystemExit("Offline. Saved settings unchanged.") from None
        if pong != "pong v4":
            raise SystemExit("Update the phone script to match the client.")
        if token != previous:
            private_write(CONFIG, json.dumps(dict(host=host, token=token)))
        print("ONLINE v4")
        return


if __name__ == "__main__":
    connect()
