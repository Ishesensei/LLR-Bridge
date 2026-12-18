# Copyright (c) 2026 ishesensei. Personal use only. See https://github.com/ishesensei/llr-bridge/blob/main/LICENSE
"""Connection loss must never duplicate changes or silently acknowledge rules."""
import contextlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import llr


class RecoveryTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.b = llr.Bridge("localhost", "demo", "Agy-GlowOtter52")
        self.b.cache = Path(directory.name) / "session.json"
        self.join = dict(session="first", code="12345678", guide="phone guide",
                         rules=llr.RULES.read_text(encoding="utf8"))
        with patch.object(self.b, "request", side_effect=["pong v4", self.join]):
            self.b.command("join", role="test role")

    def test_read_retries_transient_disconnect(self):
        with patch.object(self.b, "request", side_effect=[ConnectionRefusedError(), [1, 2]]) as send:
            with patch("time.sleep"), contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(self.b.command("logs"), [1, 2])
            self.assertEqual(send.call_count, 2)
            self.assertEqual(send.call_args_list[0], send.call_args_list[1])

    def test_uncertain_write_never_replayed(self):
        with patch.object(self.b, "request", side_effect=ConnectionResetError()) as send:
            with self.assertRaisesRegex(ValueError, "not retried"):
                self.b.command("push", script="Example", text="1+1")
            self.assertEqual(send.call_count, 1)

    def test_stop_never_rejoins(self):
        with patch.object(self.b, "request", side_effect=ValueError("HTTP 403 HiveMind session has ended")) as send:
            with self.assertRaisesRegex(ValueError, "ended"):
                self.b.command("status")
            self.assertEqual(send.call_count, 1)

    def test_restart_requests_review_with_original_name(self):
        next_session = dict(self.join, session="second", code="87654321")
        with patch.object(self.b, "request", side_effect=[
            ValueError("HTTP 409 BRIDGE_RESTARTED"), next_session
        ]) as send:
            with self.assertRaisesRegex(ValueError, "hive ack 87654321 --agent Agy-GlowOtter52"):
                self.b.command("push", script="Example", text="1+1")
            self.assertEqual([c.args[0]["action"] for c in send.call_args_list], ["push", "resume"])
            self.assertEqual(send.call_args.args[1], "first")
            self.assertEqual(json.loads(self.b.cache.read_text())["session"], "second")
