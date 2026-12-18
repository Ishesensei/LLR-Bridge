# Copyright (c) 2026 ishesensei. Personal use only. See LICENSE.
"""Private working copies. Authority always comes from the current phone session."""
import contextlib
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import subprocess
import tempfile
import sys

from llr import private_write


def digest(text):
    return hashlib.sha256(text.encode()).hexdigest()


def syntax(text):
    if re.search(r"^(<<<<<<<|=======|>>>>>>>)", text, re.M):
        raise ValueError("Resolve conflict markers first")
    proc = subprocess.run(["node", "--check"], input=text.encode(), capture_output=True)
    if proc.returncode:
        raise ValueError("Syntax check failed. Inspect the private candidate with node --check.")


def dependencies(base, live, candidate):
    validator = Path(__file__).resolve().parent / "validation" / "check.cjs"
    try:
        result = subprocess.run(
            ["node", str(validator)],
            input=json.dumps(dict(base=base, live=live, candidate=candidate)).encode(),
            capture_output=True, timeout=20)
    except subprocess.TimeoutExpired as exc:
        raise ValueError("Dependency analysis timed out. Review blocked.") from exc
    if result.returncode:
        if b"MODULE_NOT_FOUND" in result.stderr:
            raise ValueError("Install draft dependencies with npm --prefix validation ci --ignore-scripts")
        raise ValueError("Cannot analyze dependencies. Check script syntax and parser compatibility.")
    report = json.loads(result.stdout)
    if report["broken"]:
        missing = ", ".join(f"{x['name']} at lines {x['lines']}" for x in report["broken"][:8])
        raise ValueError("Lost local definition: " + missing + ". Repair the candidate and review again.")
    return report["external"]


def behavior(check, candidate):
    # Only an explicitly selected, trusted local harness is run. No shell, phone
    # configuration or script-supplied command. The harness owns its fixtures.
    path = Path(check).expanduser().resolve(strict=True)
    if path.suffix != ".py" or not path.is_file():
        raise ValueError("Choose a trusted local Python behavior check")
    env = {k: os.environ[k] for k in ("PATH", "SYSTEMROOT", "TEMP", "TMP", "TMPDIR")
           if k in os.environ}
    evidence = hashlib.sha256(path.read_bytes()).hexdigest()
    try:
        with tempfile.TemporaryDirectory() as work:
            result = subprocess.run([sys.executable, "-I", str(path)], cwd=work,
                                    env=env, input=candidate.encode(), timeout=30,
                                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except subprocess.TimeoutExpired as exc:
        raise ValueError("Behavior check timed out. Review blocked.") from exc
    if result.returncode or hashlib.sha256(path.read_bytes()).hexdigest() != evidence:
        raise ValueError("Behavior check failed or changed. Fix and review again.")
    return evidence


def merge(base, mine, live):
    if live == base or live == mine:
        return mine, False
    with tempfile.TemporaryDirectory() as folder:
        paths = [Path(folder) / label for label in ("mine", "base", "phone")]
        for path, content in zip(paths, (mine, base, live)):
            path.write_bytes(content.encode())
        result = subprocess.run(["git", "merge-file", "--stdout", "--diff3",
                                 "-L", "mine", "-L", "base", "-L", "phone", *paths],
                                capture_output=True)
        if not 0 <= result.returncode <= 127:
            raise ValueError("Merge failed. Original files retained.")
        return result.stdout.decode(), bool(result.returncode)


def parser(commands):
    draft = commands.add_parser("draft", help="Isolated edits to existing ordinary scripts")
    sub = draft.add_subparsers(dest="operation", required=True)
    sub.add_parser("list")
    start = sub.add_parser("start")
    start.add_argument("script")
    start.add_argument("task")
    for name in ("sync", "review", "commit", "inspect", "offer"):
        p = sub.add_parser(name)
        p.add_argument("draft_id")
        if name == "review":
            p.add_argument("--check", help="Trusted Python test reading candidate JavaScript from stdin")
        if name in ("offer", "commit"):
            p.add_argument("review_hash")
        if name == "offer":
            p.add_argument("summary")


def assignment(client, state):
    status = client.command("status")
    board = status["board"]
    row = board["rows"].get(state["task"])
    if board.get("hold") or not row or row["state"] not in ("working", "resumed"):
        raise ValueError("Task unavailable or paused. Stop and check the Island.")
    if client.agent != row["lead"] and client.agent not in row.get("accepted", []):
        raise ValueError("No current assignment. Wait for owner assignment and acceptance.")
    return [row.get("generation", 0), row["lead"], row["state"], digest(row["goal"])]


@contextlib.contextmanager
def claim(client, state):
    name = state["script"]
    check = client.command("check")
    if check.get("unread") or name in check["locks"]:
        raise ValueError("Read inbox and check active locks before claiming.")
    client.command("claim", script=name, task="[%s] Integrate private draft" % state["task"])
    holder = {"release": True}
    try:
        yield holder
    finally:
        if holder["release"]:
            client.command("release", script=name)


def run(client, operation, draft_id=None, script=None, task=None, review_hash=None, check=None, summary=None):
    if not client.agent:
        raise ValueError("Set LLR_AGENT")
    root = Path.home() / ".llr-drafts" / client.cache.stem
    root.mkdir(mode=0o700, parents=True, exist_ok=True)
    # Serialize only this local identity. OS releases the lock on process death.
    with (root / ".lock").open("a+b") as lock:
        if os.name == "nt":
            import msvcrt
            lock.seek(0)
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        else:
            import fcntl
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return execute(client, root, operation, draft_id, script, task, review_hash, check, summary)


def execute(client, root, operation, draft_id, script, task, review_hash, check, summary):
    if operation == "list":
        client.command("check")
        return [p.parent.name for p in root.glob("*/state.json")]
    start = operation == "start"
    if start:
        if not re.fullmatch(r"T[0-9]+", task) or re.search(
                r"^__|bridge|^(HiveMind|Re_DynamicIsland|AgentGuide|ClaudeSetup)$", script, re.I):
            raise ValueError("Use an assigned T number and an ordinary script")
        draft_id = secrets.token_hex(12)
    if not re.fullmatch(r"[a-f0-9]{24}", draft_id):
        raise ValueError("Invalid draft ID")
    folder = root / draft_id
    record = folder / "state.json"
    if start:
        state = dict(task=task, script=script, phase="editing")
        state["assignment"] = assignment(client, state)
        with claim(client, state):
            live = client.command("pull", script=script)["text"]
            folder.mkdir(mode=0o700, parents=True, exist_ok=False)
            private_write(folder / "base.js", live)
            private_write(folder / "work.js", live)
            private_write(record, json.dumps(state))
        return dict(id=draft_id, edit=str(folder / "work.js"), base=digest(live))
    state = json.loads(record.read_text(encoding="utf8"))
    script = state["script"]
    current = assignment(client, state)
    def save(phase):
        state["phase"] = phase
        private_write(record, json.dumps(state))
    def read(name):
        return (folder / name).read_bytes().decode()
    def snapshot(text):
        key = digest(text)
        private_write(folder / (key + ".js"), text)
        return key
    live = client.command("pull", script=script)["text"]
    if state["phase"] == "offered":
        result = client.command("decision")
        if result.get("id") != state.get("offer_id"):
            raise ValueError("No matching receipt. Check the Island. Never replay an uncertain offer.")
        return dict(receipt=result, matches=digest(live)==state["sent"])
    if state["phase"] in ("sending", "verified"):
        matches = digest(live) == state["sent"]
        if matches:
            save("verified")
        return dict(matches=matches, phase=state["phase"], live=digest(live),
                    message="Submission closed. Inspect history if different. Never replay.")
    if operation == "inspect":
        return dict(task=state["task"], script=script, phase=state["phase"],
                    live=digest(live), assignment_changed=current != state["assignment"])
    session = digest(client.cache.read_bytes().decode())
    if operation == "sync":
        mine = read("work.js")
        snapshot(mine)
        candidate, conflict = merge(read("base.js"), mine, live)
        if (folder / "candidate.js").exists():
            snapshot(read("candidate.js"))
        state.update(assignment=current, session=session, latest=snapshot(live), mine=digest(mine))
        save("syncing")
        private_write(folder / "candidate.js", candidate)
        save("conflict" if conflict else "merged")
        return dict(conflict=conflict, candidate=str(folder / "candidate.js"),
                    compare_with=str(folder / (state["latest"]+".js")),
                    concurrent_changes=live != read("base.js"))
    if (state.get("session") != session or state["assignment"] != current or
            digest(live) != state.get("latest") or digest(read("work.js")) != state.get("mine")):
        raise ValueError("Session, assignment or source changed. Review inbox and sync again.")
    if state["phase"] == "syncing":
        raise ValueError("Sync interrupted. Run sync again.")
    candidate = read("candidate.js")
    if not candidate.strip() or candidate == live:
        raise ValueError("Empty or already installed. Nothing to submit.")
    fingerprint = digest(candidate)
    if operation == "review":
        # Revoke prior evidence even if this new attempt fails halfway through.
        state.pop("validation", None)
        save("checking")
        syntax(candidate)
        base = read("base.js")
        external = dependencies(base, live, candidate)
        required = live != base or bool(external)
        if required and not check:
            names = ", ".join(x["name"] for x in external[:8])
            reason = ("New external references: " + names) if names else "Concurrent changes"
            raise ValueError(reason + ". Pass --check PATH to a trusted behavior test.")
        evidence = behavior(check, candidate) if check else None
        state["validation"] = dict(candidate=fingerprint, live=digest(live),
                                   behavior=evidence, required=required)
        save("reviewed")
        return dict(review_hash=fingerprint, base=digest(live), external=external,
                    behavior_sha256=evidence, next="Inspect the checked diff before committing.")
    proof = state.get("validation", {})
    if (operation not in ("commit", "offer") or state["phase"] != "reviewed" or
            review_hash != fingerprint or proof.get("candidate") != fingerprint or
            proof.get("live") != digest(live) or (proof.get("required", True) and not proof.get("behavior"))):
        raise ValueError("Review the exact candidate first.")
    if operation == "offer":
        if not summary or not summary.strip() or len(summary)>180 or len(summary.splitlines())!=1:
            raise ValueError("Write a single-line owner summary of up to 180 characters")
        if client.command("check").get("unread"):
            raise ValueError("Check your inbox before offering")
        state["sent"] = snapshot(candidate)
        save("offered")
        result = client.command("offer", script=script, task=state["task"], text=candidate,
                                base=digest(live), summary=summary)
        state["offer_id"] = result["id"]
        save("offered")
        return result
    with claim(client, state) as holder:
        fresh = client.command("pull", script=script)["text"]
        if fresh != live or assignment(client, state) != current or client.command("check").get("unread"):
            raise ValueError("Phone changed or inbox unread. Review and sync again.")
        state["sent"] = snapshot(candidate)
        save("sending")
        # A lost reply may mean success. Never issue another mutation on ambiguity.
        holder["release"] = False
        client.command("push", script=script, text=candidate)
        if client.command("pull", script=script)["text"] != candidate:
            raise ValueError("Readback differs. Inspect revisions. Never replay.")
        save("verified")
    return dict(phase="verified", sha256=fingerprint, backup=state["latest"])
