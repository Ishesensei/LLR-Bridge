# Copyright (c) 2026 ishesensei. Personal use only. See LICENSE.
"""Behavior check only for the numeric draft test fixtures, never phone code."""
import re
import subprocess
import sys

src = sys.stdin.read()
if not re.fullmatch(r"(?:var (?:[abc]|x[0-5])=[0-9];\n|// space\n)+", src):
    sys.exit(2)
checks = ("a===2 && b===1 && c===3" if "var a=" in src else
          "[x0,x1,x2,x3,x4,x5].every(x=>x===0 || x===1)")
subprocess.run(["node", "-"], input=(src+"if(!("+checks+"))process.exit(1);").encode(),
               timeout=5, check=True)
