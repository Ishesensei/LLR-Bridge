# Copyright (c) 2026 ishesensei. Personal use only. See https://github.com/ishesensei/llr-bridge/blob/main/LICENSE
"""Generate the policy literal and the offline installer from canonical sources."""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def replace_line(text, marker, value):
    lines = text.splitlines(keepends=True)
    index, = [i for i, line in enumerate(lines) if line.startswith(marker)]
    lines[index] = marker + json.dumps(value).replace("<", r"\u003c") + ";\n"
    return "".join(lines)


def sync(check):
    policy = (ROOT / "AGENTS.md").read_text(encoding="utf8")
    js = ROOT / "bridge" / "LLR_Remote_Bridge.js"
    html = ROOT / "bridge.html"
    bridge = replace_line(js.read_text(encoding="utf8"), "var RULES = ", policy)
    page = replace_line(html.read_text(encoding="utf8"), "const T=", bridge)
    license_text = (ROOT / "LICENSE").read_text(encoding="utf8")
    page = replace_line(page, "const licenseText=", license_text)
    published = ROOT / "docs" / "bridge.html"
    for path, content in ((js, bridge), (html, page), (published, page)):
        if not path.exists() or path.read_text(encoding="utf8") != content:
            if check:
                raise SystemExit("Outdated %s. Run python tools/sync_bridge.py" % path)
            path.parent.mkdir(exist_ok=True)
            path.write_bytes(content.encode())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    sync(parser.parse_args().check)
