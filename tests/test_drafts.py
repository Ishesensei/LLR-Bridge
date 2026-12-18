# Copyright (c) 2026 ishesensei. Personal use only. See LICENSE.
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from llr_drafts import run, dependencies, merge

FIXTURE = Path(__file__).with_name('draft_fixture.py')


class DraftTests(unittest.TestCase):
    agent = "Agy-MintLeaf52"

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        root = Path(tmp.name)
        home = patch.object(Path, "home", return_value=root)
        home.start()
        self.addCleanup(home.stop)
        self.cache = root / "session"
        self.cache.write_text("first")
        self.source = "var a=1;\nvar b=1;\nvar c=1;\n"
        self.row = dict(lead=self.agent, state="working", goal="Change a")
        self.lock = self.lost = False
        self.writes = 0
        info = run(self, "start", script="Demo", task="T1")
        self.id = info["id"]
        self.work = Path(info["edit"])
        self.work.write_text(self.source.replace("a=1", "a=2"))
        self.assertFalse(self.lock)

    def command(self, op, **kw):
        if op == "status":
            return dict(board=dict(rows={"T1": self.row}))
        if op == "check":
            return dict(locks={}, unread=[])
        if op == "pull":
            return dict(text=self.source)
        if op == "claim":
            self.assertFalse(self.lock)
            self.lock = True
        elif op == "release":
            self.lock = False
        elif op == "push":
            self.assertTrue(self.lock)
            self.writes += 1
            self.source = kw["text"]
            self.lock = False
            if self.lost:
                raise OSError("reply lost")
        else:
            self.fail(op)

    def review(self):
        self.assertFalse(run(self,"sync",self.id)["conflict"])
        return run(self,"review",self.id,check=FIXTURE if "c=3" in self.source else None)["review_hash"]

    def test_parallel_changes(self):
        self.source = self.source.replace("c=1","c=3")
        run(self,"commit",self.id,review_hash=self.review())
        self.assertIn("a=2", self.source)
        self.assertIn("c=3", self.source)

    def test_lost_ack(self):
        h = self.review()
        self.lost = True
        with self.assertRaises(OSError):
            run(self,"commit",self.id,review_hash=h)
        self.assertTrue(run(self,"commit",self.id,review_hash=h)["matches"])
        self.assertEqual(self.writes,1)

    def test_changed_state(self):
        h = self.review()
        for obj, key, value in [(self.row,"generation",2),(self.row,"lead","New")]:
            obj[key] = value
            with self.assertRaises(ValueError):
                run(self,"commit",self.id,review_hash=h)
            obj[key] = self.agent if key == "lead" else 0
        self.cache.write_text("new login")
        with self.assertRaises(ValueError):
            run(self,"commit",self.id,review_hash=h)
        h = self.review()
        self.source += "// parallel change\n"
        with self.assertRaises(ValueError):
            run(self,"commit",self.id,review_hash=h)
        self.assertEqual(self.writes,0)

    def test_overlap(self):
        self.source = self.source.replace("a=1","a=3")
        self.assertTrue(run(self,"sync",self.id)["conflict"])
        with self.assertRaises(ValueError):
            run(self,"review",self.id)
        self.assertEqual(self.writes,0)

    def test_renamed_function_and_concurrent_caller(self):
        base = "function value(){return 1;}\n// gap\nvar x=0;\n"
        renamed = base.replace("value", "amount")
        caller = base + "var y=value();\n"
        for mine, live in [(renamed, caller), (caller, renamed)]:
            candidate, conflict = merge(base, mine, live)
            self.assertFalse(conflict)
            with self.assertRaisesRegex(ValueError, "Lost local definition: value"):
                dependencies(base, live, candidate)
            self.assertEqual(dependencies(base, live, candidate.replace("y=value()", "y=amount()")), [])

    def test_scopes_and_android_globals(self):
        base = "function f(){let local=LL.getContext(); return local;}"
        self.assertEqual(dependencies(base, base, base+"// local()"), [])
        bad = base.replace("let local", "let changed")
        with self.assertRaisesRegex(ValueError, "local"):
            dependencies(base, base, bad)
        report = dependencies(base, base, base+"\nnewApi()")
        self.assertEqual(report[0]["name"], "newApi")

    def test_behavior_required_and_failure_revokes_review(self):
        self.source = self.source.replace("c=1","c=3")
        run(self,"sync",self.id)
        with self.assertRaisesRegex(ValueError, "Concurrent changes"):
            run(self,"review",self.id)
        h = run(self,"review",self.id,check=FIXTURE)["review_hash"]
        bad = self.work.parent / "reject.py"
        bad.write_text("raise SystemExit(1)")
        with self.assertRaisesRegex(ValueError,"Behavior check failed"):
            run(self,"review",self.id,check=bad)
        with self.assertRaises(ValueError):
            run(self,"commit",self.id,review_hash=h)
        self.assertEqual(self.writes,0)

    def test_runtime_failure_and_hash_drift(self):
        self.source = self.source.replace("c=1","c=4")
        run(self,"sync",self.id)
        with self.assertRaisesRegex(ValueError,"Behavior check failed"):
            run(self,"review",self.id,check=FIXTURE)
        self.source = self.source.replace("c=4","c=3")
        h = self.review()
        (self.work.parent/"candidate.js").write_text("var bad=0;")
        with self.assertRaises(ValueError):
            run(self,"commit",self.id,review_hash=h)
        self.assertEqual(self.writes,0)
