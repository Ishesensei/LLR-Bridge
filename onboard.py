#!/usr/bin/env python3
# Copyright (c) 2026 ishesensei. Personal use only. See https://github.com/ishesensei/llr-bridge/blob/main/LICENSE
"""Configure the bridge and check connectivity without opening a project session."""
import argparse
import json
from pathlib import Path

from llr import Bridge, CONFIG, private_write


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ip")
    parser.add_argument("--port", default="8765", type=int)
    parser.add_argument("--token")
    parser.add_argument("--token-file")
    parser.add_argument("--status", action="store_true")
    args = parser.parse_args()
    if args.ip:
        token = args.token or (Path(args.token_file).expanduser().read_text().strip() if args.token_file else None)
        if not token:
            parser.error("need --token-file or --token")
        config = dict(host="%s:%s" % (args.ip, args.port), token=token)
        private_write(CONFIG, json.dumps(config))
    elif CONFIG.is_file():
        config = json.loads(CONFIG.read_text())
    else:
        return "NOT_CONFIGURED"
    try:
        pong = Bridge(config["host"], config["token"]).command("ping")
    except ValueError as exc:
        return "BAD_TOKEN" if "401" in str(exc) else "OFFLINE"
    except OSError:
        return "OFFLINE"
    if pong != "pong v4":
        return "UPDATE_REQUIRED"
    print("ONLINE v4. Read AGENTS.md and run python llr.py hive join Agy-Name42 \"role\"")


if __name__ == "__main__":
    raise SystemExit(main())
