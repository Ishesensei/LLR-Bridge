#!/usr/bin/env python3
# Copyright (c) 2026 ishesensei. Personal use only. See https://github.com/ishesensei/llr-bridge/blob/main/LICENSE
"""LLR v4 client. Read AGENTS.md, join with a unique name, then acknowledge."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import sys
import tempfile
import time
import urllib.error
import urllib.request

RULES = Path(__file__).resolve().with_name("AGENTS.md")
CONFIG = Path.home() / ".llr_bridge.json"


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


OPENER = urllib.request.build_opener(urllib.request.ProxyHandler({}), NoRedirect())


def private_write(path, text):
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", encoding="utf8", delete=False) as f:
        try:
            f.write(text)
            f.close()
            os.replace(f.name, path)
        finally:
            if os.path.exists(f.name):
                os.unlink(f.name)


def cfg():
    host, token = os.getenv("LLR_HOST"), os.getenv("LLR_TOKEN")
    for path in (Path.cwd() / "llr_bridge.json", CONFIG):
        if not (host and token) and path.is_file():
            d = json.loads(path.read_text(encoding="utf8"))
            host, token = host or d.get("host"), token or d.get("token")
    if not (host and token):
        raise ValueError("Run onboard.py or set LLR_HOST and LLR_TOKEN")
    return host, token


class Bridge:
    def __init__(self, host, token, agent=None):
        self.host, self.token, self.agent = host, token, agent
        key = hashlib.sha256(json.dumps([host, token, agent]).encode()).hexdigest()
        self.cache = Path.home() / ".llr-sessions" / (key + ".json")

    def request(self, data=None, session=None):
        headers = {"X-Token": self.token}
        body, path = None, "/ping"
        if data is not None:
            headers.update({"X-Agent": self.agent, "Content-Type": "application/json"})
            if session:
                headers["X-Session"] = session
            body, path = json.dumps(data, ensure_ascii=False).encode(), "/v4/hive"
        req = urllib.request.Request("http://" + self.host + path, data=body, headers=headers)
        try:
            with OPENER.open(req, timeout=5 if data is None else 60) as response:
                result = response.read().decode("utf8")
        except urllib.error.HTTPError as e:
            msg = e.read(512).decode("utf8", "replace").replace(self.token, "[redacted]")
            raise ValueError("HTTP %d %s" % (e.code, msg)) from None
        return result if data is None else json.loads(result)

    def review(self, data, rules):
        if data["rules"] != rules:
            self.request(dict(action="leave", summary="AGENTS.md mismatch"), data["session"])
            raise ValueError("AGENTS.md mismatch. Update the client and phone together.")
        record = dict(session=data["session"], digest=hashlib.sha256(rules.encode()).hexdigest())
        private_write(self.cache, json.dumps(record))
        try:
            coordination = (RULES.parent / "docs" / "HIVEMIND.md").read_text(encoding="utf8")
        except (OSError, UnicodeError):
            coordination = ("Use draft review --check with trusted behavior tests for concurrent edits. Rejoin and recheck assignments after inactivity. Never replay a write. Report important changes via hive say and hive leave. Update shared "
                            "instructions with every important change. Only HiveMind updates have a phone decision. "
                            "Allow applies one reviewed change. Deny ends it. Choose later leaves it pending. "
                            "Read docs/HIVEMIND.md from the full checkout.")
        manual = RULES.parent / "docs" / "PHONE-DOWNLOADS.md"
        try:
            instructions = manual.read_text(encoding="utf8")
        except (OSError, UnicodeError):
            instructions = ("Manual phone updates require docs/PHONE-DOWNLOADS.md. "
                            "Obtain the complete checkout before staging phone files.")
        return (rules + "\n--- Required HiveMind coordination ---\n" + coordination +
                "\n--- Manual phone updates ---\n" + instructions +
                "\n--- Device AgentGuide ---\n" + data["guide"] +
                "\nAfter reviewing all sections, run python llr.py hive ack " + data["code"] +
                " --agent " + self.agent)

    def connected_request(self, payload, session):
        # Only retry reads. A lost response does not mean the device rejected a write.
        read = payload["action"] in ("list", "status", "logs", "focus", "check", "touch", "revs")
        for delay in (0.4, 1.2, 0):
            try:
                return self.request(payload, session)
            except OSError as exc:
                if not read:
                    raise ValueError("Connection lost. Command not retried. Verify the phone state first.") from exc
                if not delay:
                    raise ValueError("Bridge disconnected. Retry with the same agent name when online.") from exc
                print("Bridge disconnected. Retrying with the same session...", file=sys.stderr)
                time.sleep(delay)

    def command(self, action, **kwargs):
        if action == "ping":
            return self.request()
        if not self.agent:
            raise ValueError("Read AGENTS.md. Use --agent Agy-Name42 or set LLR_AGENT")
        if action == "join":
            if self.request() != "pong v4":
                raise ValueError("Install the v4 bridge first. No legacy fallback.")
            rules = RULES.read_text(encoding="utf8")
            data = self.request(dict(action=action, **kwargs))
            return self.review(data, rules)
        if not self.cache.is_file():
            raise ValueError("Read AGENTS.md and run hive join for this agent first")
        record = json.loads(self.cache.read_text(encoding="utf8"))
        if action != "leave":
            rules = RULES.read_text(encoding="utf8")
            if hashlib.sha256(rules.encode()).hexdigest() != record["digest"]:
                raise ValueError("AGENTS.md changed. Leave, update and rejoin.")
            if action == "ack":
                kwargs["rules"] = rules
        try:
            result = self.connected_request(dict(action=action, **kwargs), record["session"])
        except ValueError as exc:
            if str(exc) != "HTTP 409 BRIDGE_RESTARTED" or action == "leave":
                raise
            pending = self.request({"action":"resume"}, record["session"])
            review = self.review(pending, rules)
            raise ValueError("Bridge restarted. Previous claims released. Review again, then "
                             "reclaim and pull before editing. Command not replayed.\n" + review) from None
        if action == "leave":
            self.cache.unlink()
        return result


def parse(argv):
    flags = argparse.ArgumentParser(add_help=False, allow_abbrev=False)
    flags.add_argument("--agent", default=os.getenv("LLR_AGENT"))
    opts, args = flags.parse_known_args(argv)
    parser = argparse.ArgumentParser(description=__doc__, parents=[flags], allow_abbrev=False)
    commands = parser.add_subparsers(dest="command", required=True)
    if (RULES.parent / "llr_drafts.py").is_file():
        from llr_drafts import parser as draft_parser
        draft_parser(commands)
    for name in ("ping", "list"):
        commands.add_parser(name)
    pull = commands.add_parser("pull")
    pull.add_argument("script")
    pull.add_argument("out", nargs="?")
    push = commands.add_parser("push")
    push.add_argument("script")
    push.add_argument("file")
    push.add_argument("--path")
    shot = commands.add_parser("shot")
    shot.add_argument("out")
    shot.add_argument("scale", type=float, default=0.4, nargs="?")
    var = commands.add_parser("var")
    var.add_argument("name")
    var.add_argument("value", nargs="?")
    hive = commands.add_parser("hive").add_subparsers(dest="action", required=True)
    for name in ("status", "touch", "check", "focus", "scan", "heal", "revs"):
        hive.add_parser(name)
    hive.add_parser("decision", help="Read your HiveMind update decision")
    propose = hive.add_parser("propose", help="Ask the phone owner to review one HiveMind change")
    for field in ("task", "original", "candidate", "summary"):
        propose.add_argument(field)
    join = hive.add_parser("join")
    join.add_argument("identity")
    join.add_argument("role")
    hive.add_parser("ack").add_argument("code")
    hive.add_parser("leave", aliases=["end"]).add_argument("summary", nargs="?", default="Done")
    hive.add_parser("inbox").add_argument("--all", action="store_true")
    notice = hive.add_parser("notice", help="Send a change summary through hive say")
    notice.add_argument("stage", choices=("implemented", "staged", "published", "installed",
                                          "pending", "blocked", "failed", "reverted"))
    for field in ("component", "change", "evidence", "next_action"):
        notice.add_argument(field)
    say = hive.add_parser("say")
    say.add_argument("msg")
    say.add_argument("--to", default="all")
    say.add_argument("--script", default="")
    claim = hive.add_parser("claim")
    claim.add_argument("script")
    claim.add_argument("task")
    hive.add_parser("release").add_argument("script")
    hive.add_parser("logs", aliases=["log"]).add_argument("limit", type=int, nargs="?", default=5)
    for name in ("undo", "redo"):
        hive.add_parser(name).add_argument("steps", type=int, nargs="?", default=1)
    hive.add_parser("restore").add_argument("revId")
    values = vars(parser.parse_args(args))
    cmd = values.pop("command")
    action = values.pop("action", cmd)
    values.pop("agent")
    agent = values.pop("identity", opts.agent)
    if action == "notice":
        if any(not v.strip() or len(v.splitlines()) != 1 for v in values.values()):
            notice.error("Use nonempty single-line fields")
        msg = "[{stage}] {component} | {change} | Check: {evidence} | Next: {next_action}".format(**values)
        if len(msg) > 240:
            notice.error("Shorten the notice to 240 characters including labels")
        return agent, "say", dict(to="all", script="", msg=msg)
    return agent, {"end":"leave", "log":"logs"}.get(action, action), values


def main(argv):
    agent, action, params = parse(argv)
    bridge = Bridge(*cfg(), agent)
    if action == "draft":
        from llr_drafts import run
        print(json.dumps(run(bridge, **params), ensure_ascii=False))
        return
    out = params.pop("out", None)
    if action == "propose":
        original = Path(params.pop("original")).read_bytes()
        params["base"] = hashlib.sha256(original).hexdigest()
        params["text"] = Path(params.pop("candidate")).read_bytes().decode("utf8")
        params["script"] = "HiveMind"
    if action == "push":
        params["text"] = Path(params.pop("file")).read_text(encoding="utf8")
    result = bridge.command(action, **{k:v for k,v in params.items() if v is not None})
    if action == "pull":
        out = out or params["script"] + ".js"
        Path(out).write_bytes(result["text"].encode())
        print("saved", out)
    elif action == "shot":
        Path(out).write_bytes(base64.b64decode(result, validate=True))
        print("saved", out)
    elif action == "list":
        print("\n".join(result))
    else:
        print(result if isinstance(result, str) else json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    try:
        main(sys.argv[1:])
    except (ValueError, OSError) as exc:
        sys.exit(str(exc))
