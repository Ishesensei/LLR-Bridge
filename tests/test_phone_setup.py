import hashlib
import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import phone_connect as phone
from tools.phone_check import check_socket


class PhoneSetupTests(unittest.TestCase):
    def setUp(self):
        folder = TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        self.config = self.folder / ".llr_bridge.json"
        for item in [patch.object(phone, "CONFIG", self.config),
                     patch("builtins.input", return_value="n"),
                     patch.dict(os.environ, {"LLR_TOKEN": "", "LLR_HOST": ""}),
                     patch("sys.stdin.isatty", return_value=True)]:
            item.start()
            self.addCleanup(item.stop)
        self.old = json.dumps({"host": "127.0.0.1:8765", "token": "old"})

    def test_published_checksum(self):
        root = Path(__file__).resolve().parents[1]
        digest = hashlib.sha256((root / "docs/setup.sh").read_bytes()).hexdigest()
        guide = (root / "HUMANS.md").read_text(encoding="utf8")
        self.assertIn(digest, guide)
        self.assertEqual(guide.split("## Multiple AI sessions")[0].count("```sh"), 1)

    def test_repair(self):
        self.config.write_text(self.old)
        with patch.object(phone.Bridge, "command", side_effect=[ValueError("HTTP 401"), "pong v4"]), \
                patch("getpass.getpass", return_value="new"):
            phone.connect()
        self.assertEqual(json.loads(self.config.read_text())["token"], "new")
        if os.name == "posix":
            self.assertEqual(self.config.stat().st_mode & 0o777, 0o600)

    def test_no_overwrite(self):
        self.config.write_text(self.old)
        for result in [OSError(), "pong v3", ValueError("HTTP 401")]:
            with patch.object(phone.Bridge, "command", side_effect=[result]), \
                    patch("getpass.getpass", return_value=""), self.assertRaises(SystemExit):
                phone.connect()
            self.assertEqual(self.config.read_text(), self.old)

    def test_first_connection(self):
        with patch.object(phone.Bridge, "command", return_value="pong v4"), \
                patch("getpass.getpass", return_value="example"):
            phone.connect()
        self.assertEqual(json.loads(self.config.read_text())["host"], "127.0.0.1:8765")

    @unittest.skipUnless(os.name == "posix", "Unix sockets")
    def test_runtime(self):
        runtime = self.folder / "run"
        runtime.mkdir()
        runtime.chmod(0o755)
        check_socket(runtime)
        self.assertEqual(runtime.stat().st_mode & 0o777, 0o700)
        link = self.folder / "link"
        link.symlink_to(runtime)
        with self.assertRaises(RuntimeError):
            check_socket(link)
