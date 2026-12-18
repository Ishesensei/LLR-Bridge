#!/usr/bin/env python3
# Copyright (c) 2026 ishesensei. Personal use only. See https://github.com/ishesensei/llr-bridge/blob/main/LICENSE
"""
setup_llr_control.py  -  one-shot PC setup for controlling Lightning Launcher Revival (LLR) over Wi-Fi.

Run:   python setup_llr_control.py            (asks questions)
  or:  python setup_llr_control.py --ip 192.168.1.50 [--port 8765] [--token TOKEN] [--dir PATH] [--pull] [--yes]
  or:  python setup_llr_control.py --guide    (regenerate AI_GUIDE.md using saved config)
  or:  python setup_llr_control.py --pull --yes --agent Agy-MyName42  (pull scripts using saved config)

What it does
  1. Creates a control folder (default: ~/Documents/LLR-Control) with:
       llr.py, llr (bash wrapper), llr.bat (Windows wrapper), setup_llr_control.py,
       AI_GUIDE.md, and phone/LLR_Remote_Bridge_READY.js (bridge with YOUR token filled in).
  2. Creates or reuses a secret token and saves host+token to ~/.llr_bridge.json (private).
  3. Tests the connection to the phone (ping only), bypassing system proxies.
  4. Writes AI_GUIDE.md: the full manual from the matching AGENTS.md.
  5. Optionally pulls LLR scripts from the phone into scripts/<folder path>/<name>.js (skipping secret/bridge scripts).
The token is never printed.
"""
from pathlib import Path
import os, sys, re, json, secrets, shutil, argparse, time

# Regex used to detect scripts that may hold secret tokens/keys so they are never pulled to PC.
_SECRET_SCRIPT_RE = re.compile(r'X-Token|ServerSocket|"tk_|Bearer ')


HERE = Path(__file__).resolve().parent
ROOT = HERE.parent if HERE.name == "engine" else HERE
sys.path.insert(0, str(ROOT))
from llr import Bridge, CONFIG, private_write as save_private

CFG_PATH = str(CONFIG)


def write_guide(base):
    guide = Path(base) / "AI_GUIDE.md"
    shutil.copyfile(ROOT / "AGENTS.md", guide)
    return guide


def pull_all(base, bridge):
    dest = Path(base) / "scripts"
    backup = dest / "_backups" / time.strftime("pull_%Y%m%d_%H%M%S")
    count = 0
    for item in bridge.command("list"):
        parts = item.strip("/").split("/")
        name = parts[-1]
        if re.search("bridge|^claudesetup$|folder_placeholder", name, re.I):
            continue
        if any(not x.strip(" .") or re.search(r'[<>:"\\|?*]', x) for x in parts):
            continue
        text = bridge.command("pull", script=name)["text"]
        if bridge.token in text or _SECRET_SCRIPT_RE.search(text):
            continue
        for folder in (dest, backup):
            target = folder.joinpath(*parts[:-1], name + ".js")
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(text.encode("utf8"))
        count += 1
    print("Pulled %d scripts -> %s" % (count, dest))


def _pc_lan_ip(phone_ip):
    import socket
    for target in ((phone_ip, 9), ("8.8.8.8", 80)):
        if not target[0] or target[0].startswith("127."):
            continue
        try:
            s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            s.connect(target)
            ip = s.getsockname()[0]
            s.close()
            if ip and not ip.startswith("127."):
                return ip
        except Exception:
            pass
    return socket.gethostbyname(socket.gethostname())


def serve_once(base, host, port=8770, minutes=5):
    """Serve phone/LLR_Remote_Bridge_READY.js ONCE on the LAN, then stop. Prints URL / SENT / TIMEOUT lines."""
    from http.server import HTTPServer, BaseHTTPRequestHandler
    f = os.path.join(base, "phone", "LLR_Remote_Bridge_READY.js")
    if not os.path.exists(f): print("ERROR no phone script yet - create the setup first", flush=True); return
    data = open(f, "rb").read()
    phone_ip = host.split(":")[0]
    pcip = _pc_lan_ip(phone_ip)
    path = "/" + secrets.token_hex(5) + "/bridge.txt"
    state = {"sent": None}
    class H(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path == path:
                self.send_response(200); self.send_header("Content-Type", "text/plain; charset=utf-8")
                self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)
                state["sent"] = self.client_address[0]
            else:
                self.send_response(404); self.end_headers()
        def log_message(self, *a): pass
    try:
        srv = HTTPServer(("0.0.0.0", port), H)
    except Exception as e:
        print("ERROR cannot open port %d: %s" % (port, e), flush=True); return
    srv.timeout = 1
    print("URL http://%s:%d%s" % (pcip, port, path), flush=True)
    end = time.time() + minutes * 60
    while state["sent"] is None and time.time() < end:
        srv.handle_request()
    srv.server_close()
    print(("SENT " + state["sent"]) if state["sent"] else "TIMEOUT", flush=True)

def print_qr(text):
    try:
        import qrcode
    except Exception:
        print("NOQR"); return
    q = qrcode.QRCode(border=4); q.add_data(text); q.make(fit=True)
    for row in q.get_matrix(): print("".join("1" if c else "0" for c in row))


def ask(q, default=None, yes=False):
    if yes: return default
    v = input("%s%s: " % (q, " [%s]" % default if default else "")).strip()
    return v or default

def _default_base():
    home_docs = os.path.join(os.path.expanduser("~"), "Documents")
    return os.path.join(home_docs if os.path.isdir(home_docs) else os.path.expanduser("~"), "LLR-Control")

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--agent", default=os.getenv("LLR_AGENT"))
    ap.add_argument("--ip"); ap.add_argument("--port", default="8765"); ap.add_argument("--token")
    ap.add_argument("--dir"); ap.add_argument("--pull", action="store_true"); ap.add_argument("--yes", action="store_true")
    ap.add_argument("--new-token", action="store_true", help="ignore the saved token and make a new one")
    ap.add_argument("--guide", action="store_true", help="refresh AI_GUIDE.md from AGENTS.md")
    ap.add_argument("--serve", action="store_true", help="share the phone script once over Wi-Fi (prints URL/SENT/TIMEOUT)")
    ap.add_argument("--qr", help="print a QR code of this text as rows of 0/1")
    a = ap.parse_args()
    if a.qr:
        print_qr(a.qr); return
    if a.serve:
        c = {}
        try: c = json.load(open(CFG_PATH, encoding="utf-8"))
        except Exception: pass
        serve_once(a.dir or _default_base(), c.get("host", "127.0.0.1:8765")); return

    old = {}
    if os.path.exists(CFG_PATH):
        try: old = json.load(open(CFG_PATH, encoding="utf-8"))
        except Exception: old = {}

    # --guide alone should work non-interactively using saved config
    auto_yes = a.yes or (a.guide and bool(old.get("host") and old.get("token")))

    print("\n=== LLR remote control - PC setup ===\n")

    base = a.dir or ask("Control folder", _default_base(), auto_yes)
    os.makedirs(os.path.join(base, "phone"), exist_ok=True)
    for d in ("scripts", "scripts/_backups", "shots", "tmp"): os.makedirs(os.path.join(base, d), exist_ok=True)

    old_host = old.get("host", "")
    ip = a.ip or ask("Phone IP address (shown in the bridge toast, e.g. 192.168.1.50)", old_host.split(":")[0] or None, auto_yes)
    if not ip: sys.exit("Need the phone's IP. Re-run with --ip.")
    host = ip if ":" in ip else "%s:%s" % (ip, a.port)

    token = a.token or (None if a.new_token else old.get("token"))
    if not token:
        token = "llr-" + secrets.token_urlsafe(24)
    save_private(CONFIG, json.dumps({"host": host, "token": token}, indent=2))
    save_private(Path(base) / ".bridge_token", token + "\n")

    # client + wrappers + copy of setup_llr_control.py so AI_GUIDE commands work in control folder
    for rel in ("LICENSE", "llr.py", "llr_drafts.py", "validation/check.cjs", "validation/package.json", "validation/package-lock.json", "docs/HIVEMIND.md", "docs/PHONE-DOWNLOADS.md", "AGENTS.md", "onboard.py", "bridge/LLR_Remote_Bridge.js"):
        target = Path(base) / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        if (ROOT / rel).resolve() != target.resolve():
            shutil.copyfile(ROOT / rel, target)
    open(os.path.join(base, "llr"), "w", encoding="utf-8", newline="\n").write('#!/bin/bash\nexec python3 "$(dirname "$0")/llr.py" "$@"\n')
    try: os.chmod(os.path.join(base, "llr"), 0o755); os.chmod(os.path.join(base, "llr.py"), 0o755)
    except Exception: pass
    py_exe = sys.executable
    bat = '@echo off\r\nif exist "%s" (\r\n  "%s" "%%~dp0llr.py" %%*\r\n) else (\r\n  python "%%~dp0llr.py" %%*\r\n)\r\n' % (py_exe, py_exe)
    open(os.path.join(base, "llr.bat"), "w", encoding="utf-8").write(bat)
    ignore = Path(base) / ".gitignore"
    existing = ignore.read_text(encoding="utf8").splitlines() if ignore.exists() else []
    patterns = (".bridge_token", "llr_bridge.json", "phone/LLR_Remote_Bridge_READY.js")
    if not all(line in existing for line in patterns):
        with ignore.open("a", encoding="utf8") as f:
            f.write("\n" + "\n".join(line for line in patterns if line not in existing) + "\n")
    try:
        src_self = os.path.abspath(__file__)
        dst_self = os.path.abspath(os.path.join(base, "setup_llr_control.py"))
        if src_self != dst_self:
            shutil.copy2(src_self, dst_self)
    except Exception:
        pass

    # bridge with the token filled in (secret file!)
    ready = (ROOT / "bridge/LLR_Remote_Bridge.js").read_text(encoding="utf8").replace('"CHANGE_ME_TO_A_LONG_RANDOM_STRING"', json.dumps(token))
    port = host.split(":")[1]
    ready = ready.replace("var PORT    = 8765;", "var PORT    = %s;" % int(port))
    save_private(Path(base) / "phone" / "LLR_Remote_Bridge_READY.js", ready)

    print("Folder ready : %s" % base)
    print("Config saved : %s  (private, holds the token)" % CFG_PATH)
    print("Phone script : %s" % os.path.join(base, "phone", "LLR_Remote_Bridge_READY.js"))

    print("AI guide     : %s" % write_guide(base))
    bridge = Bridge(host, token, a.agent)
    try:
        pong = bridge.command("ping")
    except (OSError, ValueError) as e:
        print("No answer or token REJECTED:", e)
        print("Start HiveMind and the v4 READY script on your phone.")
        if a.pull:
            sys.exit(1)
        return
    if pong != "pong v4":
        sys.exit("Update required. Stop the old bridge and install the matching READY script.")
    print("  OK  ->", pong)
    if a.pull:
        try:
            pull_all(base, bridge)
        except (OSError, ValueError) as e:
            sys.exit("Pull failed: %s" % e)
    print("Read AGENTS.md, join and acknowledge before accessing project data.")


if __name__ == "__main__":
    main()
