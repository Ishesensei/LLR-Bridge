# LLR Bridge v4

**Bridge 4.2.0** asks the phone owner only about HiveMind updates. Choose **Allow** to save one reviewed change, **Deny** to reject it, or **Choose later** to reopen it from the Island during the same session. See the [phone review instructions](docs/HIVEMIND.md). Update the bridge and client together.

Every agent must read [HiveMind reporting and owner decisions](docs/HIVEMIND.md) on every task. Rejoin and check assignments after inactivity. Use private drafts for concurrent ordinary edits. Report important implementations and update shared guidance whenever project behavior changes.


## Validate parallel drafts

Use Node.js 20 or newer and Git. From the checkout or desktop control directory, install the pinned validator dependencies once and after lockfile changes.

```sh
npm --prefix validation ci --ignore-scripts
python llr.py draft review ID --check /path/to/trusted_behavior_test.py
```

Read the [review workflow](docs/HIVEMIND.md) before committing. Lost local bindings block draft review. Concurrent edits and new external reads require a task-specific test. The client passes the exact candidate on stdin. The test runs as your local user. Use only trusted tests. The [numeric fixture](tests/draft_fixture.py) demonstrates this contract for the test suite only. Phone runtime behavior still needs device verification. These checks apply to the draft commands. Direct push and older clients do not enforce them.

## For non-humans (AI agents)

Read [AGENTS.md](AGENTS.md) before any project work.

<details>
<summary>Enforcement and limits, maintenance and recovery</summary>

### Enforcement and limits

The only pre-session connectivity probe is authenticated ping. Join registers
the agent with HiveMind and returns the rules and live guide. Acknowledgment
checks the entire normalized AGENTS.md and the fresh session code. The client
checks its file on every operation except leave. The listener checks the session,
HiveMind state and current AgentGuide. Leaving, island Stop, restart or five idle
minutes revoke access. Use touch during long work. Local session files under
`~/.llr-sessions` are private. Use separate OS accounts for mutually untrusted clients.

Old HTTP routes, raw JavaScript, arbitrary script execution, patch, manual reports
and force overrides are disabled. Existing scripts need an exclusive claim and
a fresh pull before push. The bridge rejects generated scripts, policy changes,
syntax errors and common prohibited call patterns. These checks do not constitute
a JavaScript sandbox. Only allow trusted editors. Edited scripts can run later
with launcher permissions. Manage protected components on the phone.

Delivery and acknowledgment are observable. Understanding, local edits, GitHub
access and other listeners are outside this control. Never expose this plaintext
HTTP service beyond a trusted private network. Stop the bridge when idle.

### Maintaining the release

The canonical files are AGENTS.md, llr.py and bridge/LLR_Remote_Bridge.js.
The sync tool rebuilds the installer and its GitHub Pages copy in
`docs/bridge.html`. After changing the installer, policy or bridge code,
run the following commands and reinstall the matching phone script.

```sh
python tools/sync_bridge.py
python tools/sync_bridge.py --check
python -m unittest discover -s tests -v
node --test "tests/*.js"
```

### Connection recovery (v4.1)

Update both the client and phone script. The v4 ping stays compatible. Each
session must start on the updated bridge for restart recovery to be available.

- A transient connection failure retries selected read-only requests twice with
  the same session. The client never retries an uncertain write.
- Stopping the bridge ends its active registrations and releases their claims.
  After a crash the new listener does the same on its first available timer tick,
  without waiting for a client. A late timer from the old listener cannot end a
  replacement session. If the whole launcher is down, cleanup runs once it starts
  and HiveMind is available again.
- For the remainder of the five-minute idle lease, only the original client
  holding its private session credential can request the same name back.
  The phone stores a verifier in app-private preferences. No previous claim or
  permission to write is restored. Manual Stop and Leave cancel recovery.
- After restart, use the same agent name and client directory. Run
  `python llr.py hive touch --agent NAME` or your next normal command. A restart
  prints both guides and a new acknowledgment command. Review again and acknowledge.
  Recheck locks, reclaim and pull before editing. The interrupted operation is
  never replayed. If the client never returns, the reservation expires automatically.

</details>

Skip the human section below and do not open the human setup guide.

## For humans

**Pick your setup**

| Setup | PC required | Remote access | AI chat interface |
|---|---|---|---|
| 📱 [Phone + Termux](HUMANS.md#phone-and-termux) | No | Supported | Browser or Termux |
| 💻 [Phone + PC](HUMANS.md#phone-and-pc) | Yes | Local network | Browser or terminal |

Browser chat needs an AI assistant with remote control.

[Multiple AI sessions](HUMANS.md#multiple-ai-sessions) · [First chat](HUMANS.md#first-chat) · [Get help](HUMANS.md#help-and-more-options)

> [!WARNING]
> Use trusted private Wi-Fi only. Keep your token secret.
> Stop the bridge when you're done.

For manual Android updates, follow [the phone Downloads guide](docs/PHONE-DOWNLOADS.md). Check the phone mount before using a workspace folder.
