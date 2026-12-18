# HiveMind & Async Multi-Agent Guide

Keep context lean: read `AGENTS.md` + this guide once per session, use `hive check` before claiming, pushing or leaving, and always `hive leave` on completion or cancellation.

## Async Multi-Agent Editing & Sleep / Wake Recovery

Multiple agents may work concurrently on the same script using private drafts (`LLR_AGENT` set). Private drafts hold **no** long-lived phone lock, so agents can sleep or pause without blocking peers.

1. **Start**: Find your assigned task ID (`T#`) in `hive status`. Run `python llr.py draft start SCRIPT T25` (briefly claims, snapshots baseline, releases). Edit only the returned `work.js`.
2. **Sleep / Idle / Wake Mid-Edit**:
   - After >5 idle minutes, your session expires and any active claim is released; rejoin with `hive join` + `hive ack` and recheck `hive status` / `hive check`.
   - After a bridge restart, run `python llr.py hive touch --agent NAME` (or your next normal command) with the same agent name to resume and re-acknowledge.
   - Resume only a currently authorized task. Respect Island pauses/stops immediately. Never borrow another agent's session.
3. **Sync After Peer Edits**: Run `python llr.py draft sync ID` (3-way `git merge-file` between your `work.js`, baseline, and latest phone source). Inspect `candidate.js` and resolve any conflict markers.
4. **Verify & Commit**:
   - Install validator deps once per checkout: `npm --prefix validation ci --ignore-scripts` (Node.js 20+ and Git required).
   - Run `python llr.py draft review ID [--check TRUSTED_TEST.py]`. Review checks syntax (`node --check`) and lost local definitions. A trusted Python behavior test (reads candidate UTF-8 on stdin, exits 0 within 30s) is mandatory when phone contents changed since draft start or a new external read appears.
   - Run `python llr.py draft commit ID HASH` (atomically reclaims, re-verifies assignment/content, pushes once, reads back, and releases). Never bypass a failed review with raw `push`.
5. **Uncertain Response**: Never replay a write. Run `draft inspect ID` and `hive revs` to reconcile history first.

## Communication Rules

- **Coordinate overlaps**: Use `python llr.py hive say "msg" --to NAME --script SCRIPT` for shared contracts.
- **Report material changes**: Use `hive notice` (single-line fields, <=240 chars total) when a change affects other agents, prompts, or shared behavior:
  `python llr.py hive notice published "Component" "What changed" "Tests passed" "Next action"`
- **Stages**: `staged` (saved file), `published` (verified repo change), `installed` (verified on device), `pending` / `blocked` / `failed` / `reverted`.
- **Handoffs**: Start unfinished `hive leave` summaries with `Pending:` or `Incomplete:` and the next step. Never send credentials, tokens, or private paths.

## Owner Decisions (Expanded Island)

- The bridge uses configured token auth only (no key or signing system). Only the phone owner decides on the expanded Island.
- A blocked claim grants no write permission; check `hive check` as the same agent. Missing, busy, mismatched, or pending means stop (never resubmit to force a prompt).
- **Allow**: permits only the requested action. **Deny / Throw out**: ends request (no retry). **Keep pending**: leaves for later.

## Keep Guidance Current

`AGENTS.md` is compared byte-for-byte with `/LLR-Remote_Bridge` on the phone. Keep evolving operational rules here in `docs/HIVEMIND.md` (and `docs/PHONE-DOWNLOADS.md` for manual staging) so client/phone protocol stays compatible without requiring bridge reinstalls.

## Optional owner review for ordinary drafts (bridge 4.1.1)

When the owner asks to review an ordinary change, use `python llr.py draft offer ID HASH "Summary of the exact change"` after draft review. Use a clear description of impact. No new credentials are required. Never fall back to commit or push to get around an owner decision. The offer flow only covers existing editable /OrbTheme scripts. It cannot update the bridge, HiveMind, AgentGuide, Re_DynamicIsland or generated scripts.

One proposal is held in memory for the active session. The Island opens a review card. Allow rechecks the assignment, conflicts and source, makes a private backup, and attempts a verified save. Deny and Throw out end the request. Ignore leaves it pending until the session ends or the bridge restarts. Do not prompt again. Keep the session active during review. Read `python llr.py draft inspect ID` for a matching decision and content check. If the state is unclear, inspect revisions. Never replay. Report the result and leave. The latest backup replaces the previous one. Only an unambiguous failed save with an intact claim can be automatically rolled back.

This is opt-in. Regular push and draft commit retain their existing behavior. The public bridge has no publisher key workflow. A legacy bridge may expose different commands. Check the installed version.
