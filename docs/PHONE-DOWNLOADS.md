# Manual LLR updates on Android

Use this procedure when the owner asks for a file on the phone. Follow AGENTS.md and the current device guide. Respect stops, locks and owner decisions.

## Locate the phone folder

1. First list `ls -la "/sdcard/Download/LLR Update"`. If unavailable, try `ls -la "/storage/emulated/0/Download/LLR Update"`. Both paths may point to the same folder. Use one and quote the full path.
2. If both fail, report the two errors. Verify access before saying the phone is unreachable. A remote checkout may lack the Android mount. `~/Downloads` is a separate workspace. Label any workspace fallback explicitly.
3. Read the folder's AGENTS.md if present. Before accessing project content, join HiveMind, review the returned guidance, acknowledge and check inbox, focus and locks.

## Select the source

Inspect filenames, version headers, exact destination and local revisions. Compare the latest verified source with the installed version where permitted. A newer setup bundle can contain older components. Preserve local edits. Record the source version and SHA-256. Never print, stage or publish configured bridges, credentials, keys or sessions. Use a clean template for bridge updates.

Known destinations on OrbTheme phones (verify on the device)

- LLR-Bridge template → /LLR-Remote_Bridge
- Re_DynamicIsland → /OrbTheme/Reusables/Re_DynamicIsland
- AgentGuide → /OrbTheme/AgentGuide
- HiveMind → /OrbTheme/Core/HiveMind

## Stage a manual file

Edit a private copy. Preserve originals and backups. Choose a descriptive new .js filename with component, version and revision. Use exclusive creation. If the name exists, compare the existing file or choose another revision. Never overwrite it.

Example for a prepared, secret-free file with a verified destination directory

```python
from pathlib import Path
import hashlib
import subprocess

def stage(source, folder, filename):
    if Path(filename).name != filename or not filename.endswith(".js"):
        raise ValueError("Expected a single .js filename")
    data = Path(source).read_bytes()
    target = Path(folder) / filename
    with target.open("xb") as output:
        output.write(data)
    subprocess.run(["node", "--check", str(target)], check=True,
                   stderr=subprocess.DEVNULL)
    if target.read_bytes() != data:
        raise IOError("Saved bytes differ")
    return target, hashlib.sha256(data).hexdigest()
```

If verification fails, flag the file as unusable. Never run an installer to check it. Report the full phone path, destination script, version, verification result and installation status. For manual installation tell the owner to back up the target, replace only that script and follow its activation instructions. A saved file is staged. Claim installation only after verification. Folder access alone never authorizes installation, live replacement or publishing.

## Live changes and blocked requests

For concurrent ordinary edits use the private draft workflow in docs/HIVEMIND.md. Never place private drafts in Downloads. For ordinary live edits check inbox, claim, pull a fresh backup, edit a copy, syntax-check, check inbox again and push. Leave HiveMind on completion or cancellation.

A blocked claim grants no write access. On bridges with Island approval prompts, read `hive check` using the same agent. Match the agent, script, task and request ID before acting. Never repeat a blocked claim to trigger another prompt. Missing, mismatched, busy or pending means stop. Older bridges may have no approval prompt field.

- Allow on an expanded Island prompt permits only the requested action. It grants no separate lock, installation or push rights unless explicitly granted.
- Deny and Throw out end the request.
- Keep pending leaves the decision on the phone for later.

The bridge authenticates with the configured token only (no separate key or signing system). Only the owner decides on the expanded Island. Check the actual client commands before promising submission. Never simulate an owner decision.
