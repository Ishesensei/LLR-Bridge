# Copyright (c) 2026 ishesensei. Personal use only. See https://github.com/ishesensei/llr-bridge/blob/main/LICENSE
import contextlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import llr

ROOT = Path(__file__).resolve().parents[1]
NAME = "Agy-CedarPuff41"


class ClientTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.home = Path(directory.name)
        home = patch.object(Path, "home", return_value=self.home)
        home.start()
        self.addCleanup(home.stop)
        self.client = llr.Bridge("localhost", "demo", NAME)

    def test_session_and_version(self):
        join = dict(session="private-id", rules=llr.RULES.read_text(encoding="utf8"),
                    guide="LIVE GUIDE", code="abcdef01")
        with patch.object(self.client, "request", side_effect=["pong v4", join, {}, {}]) as api:
            output = self.client.command("join", role="work")
            self.assertNotIn("private-id", output)
            self.assertIn("LIVE GUIDE", output)
            self.assertIn("hive ack abcdef01", output)
            self.assertIn(join["rules"], output)
            if os.name == "posix":
                self.assertEqual(self.client.cache.stat().st_mode & 0o777, 0o600)
            self.client.command("ack", code="abcdef01")
            api.assert_called_with(dict(action="ack", rules=join["rules"], code="abcdef01"), "private-id")
            stale = self.home / "new.md"
            stale.write_text("stale")
            with patch.object(llr, "RULES", stale):
                with self.assertRaisesRegex(ValueError, "changed"):
                    self.client.command("logs")
                self.client.command("leave")
            self.assertFalse(self.client.cache.exists())
        with patch.object(self.client, "request", return_value="pong v3") as api:
            with self.assertRaisesRegex(ValueError, "legacy"):
                self.client.command("join", role="work")
            api.assert_called_once_with()

    def test_denied_pull_preserves_local_file(self):
        dest = self.home / "script.js"
        dest.write_text("unchanged")
        with patch.object(llr, "cfg", return_value=("localhost", "demo")):
            with self.assertRaisesRegex(ValueError, "join"):
                llr.main(["pull", "Demo", str(dest), "--agent", NAME])
        self.assertEqual(dest.read_text(), "unchanged")

    def test_argument_order(self):
        agent, action, values = llr.parse(["hive", "logs", "5", "--agent", NAME])
        self.assertEqual((agent, action, values), (NAME, "logs", {"limit":5}))
        self.assertEqual(llr.parse(["--agent", NAME, "pull", "Demo"])[2]["out"], None)
        with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            llr.parse(["push", "Demo", "test.js", "--force"])

    def test_hivemind_proposal(self):
        base = self.home / "base.js"
        work = self.home / "work.js"
        base.write_bytes(b"1\r\n")
        work.write_bytes(b"2\r\n")
        with patch.object(llr, "cfg", return_value=("localhost", "demo")), \
             patch.object(llr.Bridge, "command", return_value={"state":"pending"}) as send, \
             contextlib.redirect_stdout(io.StringIO()):
            llr.main(["hive", "propose", "T8", str(base), str(work), "Fix", "--agent", NAME])
        send.assert_called_once_with("propose", script="HiveMind", task="T8", text="2\r\n",
                                     summary="Fix", base=llr.hashlib.sha256(base.read_bytes()).hexdigest())
        with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            llr.parse(["draft", "offer", "id", "hash", "message", "--agent", NAME])

    def test_installer(self):
        base = self.home / "setup"
        env = dict(os.environ, HOME=str(self.home), USERPROFILE=str(self.home))
        for source in (ROOT / "engine" / "setup_llr_control.py", base / "setup_llr_control.py"):
            subprocess.run([sys.executable, str(source), "--yes", "--dir", str(base),
                            "--ip", "127.0.0.1:1", "--token", "installer_test"],
                           env=env, check=True, capture_output=True)
            for name in ("AGENTS.md","llr.py","llr_drafts.py","validation/check.cjs","validation/package.json","validation/package-lock.json","docs/HIVEMIND.md","docs/PHONE-DOWNLOADS.md","bridge/LLR_Remote_Bridge.js"):
                self.assertEqual((base/name).read_bytes(), (ROOT/name).read_bytes())
            ready = (base / "phone/LLR_Remote_Bridge_READY.js").read_text(encoding="utf8")
            self.assertIn('var TOKEN   = "installer_test"', ready)
            self.assertIn('"/v4/hive"', ready)
            self.assertNotIn('"/eval"', ready)
        subprocess.run([sys.executable, "tools/sync_bridge.py", "--check"], cwd=ROOT, check=True)


if __name__ == "__main__":
    unittest.main()
