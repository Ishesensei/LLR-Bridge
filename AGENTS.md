# LLR Bridge v4 — mandatory for every client and every task

Read this entire file before accessing the project, even for one log entry.
Do not use raw HTTP, older clients, direct JavaScript or another agent's session.
Never print, commit, forward or log credentials, session files or configured bridge scripts.

1. If the phone is not configured, follow onboarding below. Only connectivity checks are allowed before joining.
2. Pick one unique name per chat in the form Agy-WordWord42 (letters and two random digits).
   Run `python llr.py hive join Agy-WordWord42 "short role"` with your own name and role.
   Read the complete AGENTS.md and live AgentGuide returned by join. The guide is supplied automatically.
3. After reviewing both, run the printed `python llr.py hive ack CODE --agent NAME` command.
   Use the new code from this join only. Review the returned inbox, focus and locks.
   If instructions conflict, v4 replaces all legacy transport examples in AgentGuide.
4. Use your name on **every** command via --agent NAME or LLR_AGENT. Check locks and messages.
   Stop on errors or conflicts. For each edit, claim the script, pull a fresh backup, edit a copy,
   then push. For a new script, claim and use --path /OrbTheme/Folder. Push releases the claim.
5. Requests refresh presence. Use `python llr.py hive touch --agent NAME` during long local work.
   After five idle minutes, rejoin and review again. After a bridge restart, run `hive touch` or
   your next normal command with the same agent name to resume and review again. Respect a user's
   stop from the island.
6. Always run `python llr.py hive leave "summary" --agent NAME` on completion or cancellation,
   including read-only work. This releases claims and removes your presence.

Strictly use ONLY the restricted dialogs below for onboarding — say NOTHING extra.

## STEP 1 - first reply (if user did NOT already send IP/port/token or "try connect", copy EXACTLY):
```
Are you completely starting for the first time? (Yes / No)
If you already have the bridge running, send phone IP, port, token (or say "try connect").

[⬇ Download bridge script](https://ishesensei.github.io/LLR-Bridge/bridge.html)
```

## STEP 1B - Termux setup (ONLY if user answers "Yes" to first time, or confirms Termux setup after fail — copy EXACTLY):
```
1. Termux + Ubuntu (run in Termux):
   pkg update -y && pkg install -y proot-distro git python
   proot-distro install ubuntu
   proot-distro login ubuntu

2. Inside Ubuntu, install & log in via browser:
   - Claude Code: npm i -g @anthropic-ai/claude-code && claude
   - Antigravity (agy): install & complete browser login URL

3. Make device online (LLR Bridge):
   - Open: https://ishesensei.github.io/LLR-Bridge/bridge.html
   - Download/copy the bridge script, paste in a new LLR script, save & run it.
   - Send phone IP, port, token when running.
```

## STEP 2 - connect (run ONE command)
- User sent IP, port, token: `python onboard.py --ip IP --port PORT --token TOKEN`
- User said "try connect" / "try once" / "No": `python onboard.py --status`
Report ONLINE only after ping succeeds. On UPDATE_REQUIRED, install the matching v4 bridge.
On BAD_TOKEN, ask the owner to check the phone token privately. On OFFLINE, ask them to start
the bridge. HiveMind must be running and AgentGuide must be installed. After ONLINE join and
acknowledge before using list for connection proof. Never fabricate a count or example.

## Commands after acknowledgment

Use `python llr.py` followed by one of these commands. Append `--agent NAME` unless LLR_AGENT is set.

```
list
pull SCRIPT BACKUP.js
push SCRIPT EDITED.js [--path /OrbTheme/Folder]
shot FILE.jpg [scale]
var NAME [VALUE]
hive status | check | focus | logs [N] | inbox [--all] | touch
hive say "message" [--to NAME] [--script SCRIPT]
hive notice STAGE COMPONENT CHANGE EVIDENCE NEXT_ACTION
hive claim SCRIPT "task"
hive release SCRIPT
hive scan | heal | revs
hive undo [N] | redo [N] | restore REV_ID
hive leave "summary"
draft list | start SCRIPT TASK | inspect ID | sync ID
draft review ID [--check PATH] | commit ID HASH
```

Before undo, redo or restore, inspect revs and claim every affected script. Release afterward.
No --force, eval, run, runscript, unrestricted dispatch or manual reports. Manage the bridge,
HiveMind, AgentGuide and Re_DynamicIsland directly on the device. Never edit __* generated scripts.
The bridge authenticates with the configured token only (no separate key or signing system);
owner approvals use the expanded Island prompt.

## Theme rules

- Use OrbUI.toast(C, msg), never Toast.makeText.
- Never block the UI thread with Thread.sleep, join or await.
- Use Paint.setARGB(a,r,g,b) for high-alpha colors instead of setColor.
- Keep theme scripts under /OrbTheme. Follow AgentGuide for backups, export parity, reusable
  components, script markers and syntax checks. Do not change unrelated scripts.
