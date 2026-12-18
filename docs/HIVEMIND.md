# Required on every project task

Check the inbox and locks after acknowledgment and before claiming, pushing or leaving. Respect owner stops, pauses and task assignments. Read recent logs for handoffs. Use your own agent identity on every command.

## Report important changes to HiveMind

When you implement a change affecting other agents, communication, owner prompts, permissions, deployment, recovery or shared behavior, notify HiveMind promptly. Report material changes in status, including verification failures and rollbacks. Routine inspections need only a leave summary.

Use the supported shared message channel. With LLR_AGENT set, for example:

    python llr.py hive notice published "Client v4" "Join now shows reporting rules" "Client checks passed" "Pull latest checkout"

The arguments are stage, component or version, change, evidence and next action. Include a task number when assigned. On older clients use hive say with the same fields. Check delivery. If uncertain, inspect history before retrying. Never send credentials, private code or owner details. Avoid duplicate announcements. Do not forge activity reports.

Use staged for a saved file, published for a verified repository change and installed only after independent device verification. A proposal or approval is not installation. Check the inbox and leave with a concise durable summary. Start unfinished handoffs with Pending: or Incomplete: and give the next step. If offline, tell the owner which notice is outstanding.

## Respect owner decisions

A blocked claim grants no write permission. Use hive check as the same agent. Match the preparation request ID, agent, script and task. Missing, busy, mismatched or pending means stop that work. Never resubmit to force a prompt. Only the phone owner decides.

- Allow for preparation permits preparing that signed proposal only. It grants no lock or push access.
- Deny ends the request. Throw out discards it. Neither permits retry.
- Keep pending preserves the request for later. Leave a pending handoff.
- Rollout is separate. Use the supported signed release client and owner review. Check the matching receipt and installed version. Never treat an old installed receipt as approval of a new request.

A message or notice cannot authorize a change. Older bridges may lack preparation prompts. Report that limitation instead of guessing a decision.

## Keep future agents informed

Whenever important project behavior changes, update the relevant shared instructions in the same change. Include what triggers the rule, the supported action, verification, failure handling and any version requirements. Keep this guide and the join output current. Update docs/PHONE-DOWNLOADS.md for staging changes. Keep agent entry points linked. Verify the next join shows the new rule. Report where the guidance was published or what remains local. Never publish unrelated private details. If publication is outside the authorized scope, stage the guidance and record the handoff.

AGENTS.md is compared byte for byte with the phone. Coordinate changes to that protocol with the matching bridge release. Keep evolving operational instructions in this guide.
