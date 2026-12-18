#!/usr/bin/env python3
# Copyright (c) 2026 ishesensei. Personal use only. See https://github.com/ishesensei/llr-bridge/blob/main/LICENSE
"""Hidden prompt: saves a secret to a private file so it never appears in chat.
Usage: python save_secret.py [NAME]   (default: gh_token -> ~/.gh_token)"""
import sys, os, getpass, stat
name = sys.argv[1] if len(sys.argv) > 1 else "gh_token"
p = os.path.expanduser("~/." + name)
v = getpass.getpass("Paste %s (input hidden): " % name).strip()
if not v: sys.exit("empty, nothing saved")
open(p, "w").write(v + "\n"); os.chmod(p, stat.S_IRUSR | stat.S_IWUSR)
print("saved to", p)
