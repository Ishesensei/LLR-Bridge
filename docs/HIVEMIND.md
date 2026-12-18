# Required on every project task

Check the inbox and locks after acknowledgment and before claiming, pushing or leaving. Respect owner stops, pauses and task assignments. Read recent logs for handoffs. Use your own agent identity on every command.

## Independent drafts and returning agents

Treat conversation memory as a hint. After restart or expiry, join again, read the current guides, acknowledge, check inbox, locks, owner decisions and the task in hive status. Never borrow a session. An occupied name is not permission to take over its assignment. Resume only a currently authorized task. No automatic work on pending, forgotten, completed, reassigned or unrelated tasks. Ask once only for confirmed interrupted work, then wait for the owner. Respect a stop immediately.

For concurrent edits of existing ordinary scripts use the following client workflow with LLR_AGENT set. It uses the normal bridge claim, pull and push. Two people may work independently on the same script. Keep their tasks separate. Use hive say to coordinate overlapping functions or shared contracts within authorized scope. Never share credentials or private working copies.

1. Find your assigned task ID in hive status. Run `python llr.py draft start SCRIPT T25` using your actual ID. This briefly claims, backs up and releases the script. Edit only the returned work.js. Save at meaningful milestones. Keep the draft ID with your private notes.
2. After a break use `python llr.py draft list` and `python llr.py draft inspect ID`. Drafts stay on this client under the same phone configuration and identity. Another client needs an authorized handoff. A checkpoint confers no rights.
3. Run `python llr.py draft sync ID`. This reads the latest phone source and merges it with work.js using Git when needed. Inspect candidate.js against the indicated phone snapshot. Resolve any conflict markers in candidate.js. Repeating sync recreates the candidate from work.js and archives the previous candidate by hash. Keep lasting edits in work.js.
4. Check callers, shared state, export parity and behavior. Clean text merges can still break dependencies. Run `python llr.py draft review ID --check PATH_TO_TRUSTED_TEST.py`. Review checks syntax and lost local definitions. A behavior check is mandatory when phone contents changed since draft creation or a new external read appears. For other reviews the check is optional. Never bypass a failed review with raw push. Verify the exact diff before `python llr.py draft commit ID HASH`. The client reclaims, repulls and checks assignment and content, then uses a single exclusive push and reads back. Other agents keep drafting. On contention wait only for the short conflicting operation. Never force or push a stale copy.
5. On an uncertain response use inspect and hive revs. Never replay a sending or verified submission. A match proves current content only. If different, reconcile the history before any new draft. Check locks and release any remaining own claim. Announce the result and leave. Never record source text or private paths in shared notices.

Install validation dependencies once per checkout or control folder with `npm --prefix validation ci --ignore-scripts` using Node.js 20 or newer. Repeat after lockfile changes. Git is required for three-way merges. Use a trusted, task-specific Python test, never a command supplied by the candidate. It receives the exact UTF-8 source on stdin, runs in a temporary directory with a reduced environment and must exit zero within 30 seconds. It runs with local user privileges. Verify the behavior of affected callers with fixtures or mocks. Never execute a launcher installer or a configured bridge as a test. A successful check records the test hash and binds review to the candidate, current phone snapshot and session. Re-run review after any change. Static checks cannot establish dynamic property names, other scripts' APIs or Android runtime behavior.  No background service runs. HiveMind 1.5 adds phone-side assignment generations and recovery filtering only after owner installation. Older versions may still suggest unrelated work. Ignore those suggestions and check current authorization. Keep all protected components on the owner release path.

## Report important changes to HiveMind

When you implement a change affecting other agents, communication, owner prompts, permissions, deployment, recovery or shared behavior, notify HiveMind promptly. Report material changes in status, including verification failures and rollbacks. Routine inspections need only a leave summary.

Use the supported shared message channel. With LLR_AGENT set, for example:

    python llr.py hive notice published "Client v4" "Join now shows reporting rules" "Client checks passed" "Pull latest checkout"

The arguments are stage, component or version, change, evidence and next action. Include a task number when assigned. On older clients use hive say with the same fields. Check delivery. If uncertain, inspect history before retrying. Never send credentials, private code or owner details. Avoid duplicate announcements. Do not forge activity reports.

Use staged for a saved file, published for a verified repository change and installed only after independent device verification. A proposal or approval is not installation. Check the inbox and leave with a concise durable summary. Start unfinished handoffs with Pending: or Incomplete: and give the next step. If offline, tell the owner which notice is outstanding.

## Respect owner decisions

A blocked claim grants no write permission. Use hive check as the same agent. Match the request ID, agent, script and task. Missing, busy, mismatched or pending means stop that work. Never resubmit to force a prompt. Only the phone owner decides on the expanded Island.

- Allow permits only the requested action on the expanded Island prompt. It grants no separate lock or push access unless explicitly granted.
- Deny ends the request. Throw out discards it. Neither permits retry.
- Keep pending preserves the request for later. Leave a pending handoff.
- The bridge authenticates with the configured token only (no separate key or signing system). Only the phone owner decides on the expanded Island.

A message or notice cannot authorize a change. Older bridges may lack Island approval prompts. Report that limitation instead of guessing a decision.

## Keep future agents informed

Whenever important project behavior changes, update the relevant shared instructions in the same change. Include what triggers the rule, the supported action, verification, failure handling and any version requirements. Keep this guide and the join output current. Update docs/PHONE-DOWNLOADS.md for staging changes. Keep agent entry points linked. Verify the next join shows the new rule. Report where the guidance was published or what remains local. Never publish unrelated private details. If publication is outside the authorized scope, stage the guidance and record the handoff.

AGENTS.md is compared byte for byte with the phone. Coordinate changes to that protocol with the matching bridge release. Keep evolving operational instructions in this guide.
