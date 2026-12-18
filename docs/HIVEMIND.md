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

## HiveMind updates on bridge 4.2.0

Only a proposed update to the existing `/OrbTheme/Core/HiveMind` opens a phone decision. Regular theme edits retain their claim, backup, review and commit process. The bridge, AgentGuide, Island and generated scripts remain unavailable for direct bridge edits. Never use another script to apply a blocked change.

With an active assignment and the matching client, use the following commands with your own task number and agent identity. Pull a fresh base, edit a separate candidate, run syntax and behavior checks and inspect the diff before submitting.

```sh
python llr.py pull HiveMind original.js
# Prepare candidate.js from original.js and test it.
node --check candidate.js
python llr.py hive propose T12 original.js candidate.js "Describe the exact change"
python llr.py hive decision
```

The owner sees the agent, task, summary, candidate digest and changed region. Only the phone can decide.

- **Allow** rechecks the assignment, session, source and exclusive claim. The bridge backs up the previous text, saves the exact candidate and verifies it. Restart LLR to activate it.
- **Deny** closes the request without saving. Do not reoffer it.
- **Choose later** or dismiss leaves the request in the Island under **Review update**. Open it there while the session is active. Only one request can wait. Departure, timeout or a bridge restart cancels it.

Read the result with the submitting session. Match both request ID and SHA-256. Confirm installed text by pulling it again. Do not retry an uncertain submission, submit a decision remotely or substitute push or commit. Stop on a conflict or an expired, missing or mismatched receipt. Old draft offers are closed. Inspect revisions before proceeding.

## Keep Guidance Current

The phone compares AGENTS.md byte for byte. Keep the handshake compatible and document the current phone workflow here and in docs/PHONE-DOWNLOADS.md.
