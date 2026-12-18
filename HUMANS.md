# Set up LLR Bridge

**Bridge 4.2.0** asks the phone owner only about HiveMind updates. Choose **Allow** to save one reviewed change, **Deny** to reject it, or **Choose later** to reopen it from the Island during the same session. See the [phone review instructions](docs/HIVEMIND.md). Update the bridge and client together.

Every agent must read [HiveMind reporting and owner decisions](docs/HIVEMIND.md) on every task. Rejoin and check assignments after inactivity. Use private drafts for concurrent ordinary edits. Report important implementations and update shared guidance whenever project behavior changes.


**Humans only.** AI agents, stop here. Follow [AGENTS.md](AGENTS.md).

### Before you start

- Back up Lightning Launcher Revival (LLR).
- Check that OrbTheme's **AgentGuide** is installed.
- Start **HiveMind** in LLR.

> [!WARNING]
> Use trusted private Wi-Fi only. The connection is unencrypted.
> Never share your token or finished script.

[Phone + Termux](#phone-and-termux) · [Phone + PC](#phone-and-pc)

[Codex sign-in](#sign-in-to-codex) · [Browser pairing](#connect-your-browser) · [Multiple sessions](#multiple-ai-sessions)

## Phone and Termux

### Ubuntu and Codex

**1. Open [Termux](https://termux.dev/) and paste once**

```sh
bash -c '
set -e
if ! command -v curl >/dev/null; then
  if [ -f /etc/os-release ] && grep -q "^ID=ubuntu" /etc/os-release; then
    admin=""
    if [ "$(id -u)" != 0 ]; then admin=sudo; fi
    $admin apt-get update
    $admin apt-get install -y curl ca-certificates
  else
    pkg update -y
    pkg install -y curl
  fi
fi
file=$(mktemp)
cleanup() { rm -f -- "$file"; }
trap cleanup EXIT
fetch() {
  curl -fsSL --proto "=https" --proto-redir "=https" --retry 2 --connect-timeout 15 --max-time 90 "$1" -o "$file" &&
  echo "c807bf34f5987424d092805c6056fcc0c9f0fcf2906985a3aeb9668735413a45  $file" | sha256sum -c -
}
fetch https://raw.githubusercontent.com/Ishesensei/LLR-Bridge/main/docs/setup.sh ||
fetch https://ishesensei.github.io/LLR-Bridge/setup.sh ||
{ echo "Download or checksum failed. Refresh this guide and check Wi-Fi."; exit 1; }
bash "$file"
'
```

**2. Name your Ubuntu user**

- Enter a new name like `nova`.
- Bridge running? Type **y** and skip to step 4.
- First setup? Type **n**.

**3. Start the bridge once per phone**

- **New bridge?** Open the [installer](https://ishesensei.github.io/LLR-Bridge/bridge.html) if it didn't open.
- Review the terms. Generate a token. Save it privately.
- Keep port `8765`. Tap **Copy script to clipboard**.
- In LLR, create `LLR_Remote_Bridge`. Paste, save and run once.

**4. Return to Termux**

- Paste the bridge token when asked. Wait for **ONLINE v4**.
- Pick **1** for terminal chat or **2** for foreground remote control.
- For the browser walkthrough below, start with **1**.

## Sign in to Codex

**Already signed in?** Go to [terminal chat](#first-chat) or [browser setup](#connect-your-browser).

1. In ChatGPT, open **Settings → Security**.
2. Turn on **Device code authentication for Codex** if available.
3. Return to Termux. The installer starts sign-in automatically.
4. Open the link shown in Termux. Sign in to your own account.
5. Enter the **sign-in code** on that page. Return to Termux.

<details>
<summary>No sign-in code?</summary>

If Codex is open, type `/exit`. In your [Ubuntu profile](#open-your-ubuntu-profile), run

```bash
codex login --device-auth
```

If the setting is unavailable, use another sign-in method offered by Codex.
A managed workspace may require admin approval.

</details>

| What you see | Where it goes |
|---|---|
| Bridge token | Termux, when the bridge asks |
| Sign-in code (you may see 9 digits) | The sign-in page opened from Termux |
| Pairing code (you may see 8 digits) | **Connections**, when adding the device |

Use the exact code shown, including any letters. Never paste codes into chat.

**Terminal only?** [Start your first chat](#first-chat).

**Chose option 2?** Keep Termux open and follow the foreground prompts.
Use the steps below only if you need manual pairing.

## Connect your browser

**Use one route at a time.** Remote control is experimental. Browser menus vary by account.

### Open your Ubuntu profile

1. Inside Codex, type `/exit`. If option **2** is running, press **Ctrl+C** instead.
2. Open a new Termux tab. Replace `nova` with your Ubuntu username.

```bash
proot-distro login ubuntu --user nova -- /bin/bash
```

3. In Ubuntu, open the same project the installer used.

```bash
export PATH="$HOME/.local/bin:$PATH"
export XDG_RUNTIME_DIR="$HOME/.llr-run"
cd "$HOME/$(cat "$XDG_RUNTIME_DIR/client-name")"
```

### Try remote control inside Codex

**1. Start Codex again in Ubuntu**

```bash
codex
```

**2. Inside Codex, type**

```text
/rc
```

**3. Follow the prompts.** If connected, [send your first message](#find-your-chat-in-the-browser).

### Pair manually if needed

**1. Inside Codex, type**

```text
/exit
```

**2. At the Ubuntu shell prompt, start the background server**

```bash
codex remote-control start
```

**3. After it starts, request a pairing code**

```bash
codex remote-control pair
```

**4. In your browser**

- Open ChatGPT with the same account and workspace.
- If available, open **Settings → Connections → Add device**.
- Choose manual pairing. Enter the **pairing code** from step 3.
- Confirm the device name. If the code expired, repeat step 3.

**5. In the same Ubuntu shell, reopen Codex**

```bash
codex
```

<details>
<summary>Server won't start or no pairing option?</summary>

- If the server won't start, use foreground mode in the same Ubuntu shell.

```bash
codex remote-control --no-daemon
```

- Keep Termux open. Follow the on-screen instructions.
- Foreground mode occupies the terminal. Skip the separate `start` and `pair` commands.
- If your browser has no compatible connection option, use terminal chat.
- [Codex sign-in help](https://learn.chatgpt.com/docs/auth) · [Remote control commands](https://learn.chatgpt.com/docs/developer-commands?surface=cli#cli-codex-remote-control)

</details>

### Find your chat in the browser

1. In the **Codex chat** in Termux, type `Hi` and press Enter.
2. Wait for a reply. Keep Termux open.
3. Open **Codex** in your connected browser. Select the paired device.
4. Open the new conversation. Refresh if the list was empty.
5. Send `Reply with OK` in that conversation. Check for the reply in Termux.

Use the same conversation for [your first bridge request](#first-chat).

**Finished?** Type `/exit`. To stop the background server, run this in Ubuntu.

```bash
codex remote-control stop
```

## Multiple AI sessions

**1. Keep the first session open.**

**2. Swipe from the left edge of Termux → New session.**

**3. Paste in the new tab**

```sh
bash ~/llr-start
```

**4. Choose a profile**

- **New user** → Press Enter. Type a fresh name like `pixel`.
- **Returning user** → Type the saved profile name.

**5. Connect**

- If asked whether the bridge is running, type **y**.
- Paste the same bridge token when asked.
- Pick **1** for terminal chat or **2** for browser control.
- [Sign in](#sign-in-to-codex) if prompted. Pair each profile separately.

Use a unique HiveMind name per agent. Work on separate scripts.

## Phone and PC

- Connect both devices to the same private Wi-Fi.
- Find your phone's IP address in its Wi-Fi settings.

**Windows**

1. [Download the ZIP](https://github.com/Ishesensei/LLR-Bridge/archive/refs/heads/main.zip) → **Extract All**.
2. Open `LLR Control.bat`.
3. Install Python if asked.
4. Enter your phone's IP → **Create key & files**.
5. Choose **Put bridge on phone**.
6. Scan the QR code with your phone. Copy the script.
7. In LLR, create `LLR_Remote_Bridge`.
8. Paste the script. Save it. Run it once.
9. On your PC, click **Test connection**.

**Connected? [Start your first chat →](#first-chat)**

<details>
<summary>macOS, Linux or Windows with Python</summary>

1. Download and extract the ZIP above.
2. Open a terminal in the folder containing `llr.py`.
3. On Windows, paste

```sh
python engine/setup_llr_control.py
```

   On macOS or Linux, paste

```sh
python3 engine/setup_llr_control.py
```

4. Enter your phone's IP.
5. Open the control folder shown in the terminal.
6. Copy `phone/LLR_Remote_Bridge_READY.js` to your phone by USB.
7. In LLR, create `LLR_Remote_Bridge`.
8. Paste the file contents. Save and run once.
9. In the control folder, run `python onboard.py --status` on Windows or `python3 onboard.py --status` on macOS and Linux.

</details>

## First chat

**1. Open your phone session or start your PC assistant in `LLR-Control`.**

**2. Paste this message**

> Read AGENTS.md. Use my saved connection. List my scripts.
> Change nothing. Leave the session when done.

**Last session finished?** Run `LLR_Remote_Bridge` again to stop it.

## Help and more options

<details>
<summary>What gets installed?</summary>

- [Review the installer](docs/setup.sh).
- Start in Termux outside Ubuntu. Bash and Fish both work.
- No Ubuntu password is needed.
- Termux installs [Ubuntu](https://github.com/termux/proot-distro) if missing.
- Ubuntu checks Python, Git, Bubblewrap and [Codex](https://developers.openai.com/codex/cli/).
- The script checks the local socket and Codex app-server.
- It downloads LLR-Bridge or updates a clean checkout.
- It creates `~/llr-start`. Your login shell stays the same.

</details>

<details>
<summary>Connection problems</summary>

| Message | Try this |
|---|---|
| Missing Bubblewrap | Rerun setup from Termux. If Android blocks sandboxed commands, use a PC. |
| App-server exited | Rerun setup. The launcher uses foreground mode. |
| Socket error | Use your Ubuntu home folder, outside shared Android storage. |
| Remote unavailable | Check sign-in and pairing. Try terminal chat. |
| NOT_CONFIGURED | Repeat setup in the same terminal environment. |
| OFFLINE | Check the bridge, Wi-Fi, IP and port. |
| BAD_TOKEN | Use the token from the running script. |
| UPDATE_REQUIRED | Update both the phone script and client. |
| Session expired | Join again and use the new code. |

</details>

<details>
<summary>Use the terminal without AI</summary>

1. Open the folder with `llr.py`.
2. Replace `Agy-CedarPuff41` everywhere with your own unique name.
3. Join the session.

```sh
python llr.py hive join Agy-CedarPuff41 "Check the launcher"
```

4. Read both guides. Replace `CODE` with the code shown.

```sh
python llr.py hive ack CODE --agent Agy-CedarPuff41
```

5. Check messages and locks. List scripts if clear.

```sh
python llr.py hive status --agent Agy-CedarPuff41
python llr.py list --agent Agy-CedarPuff41
```

6. Leave when done.

```sh
python llr.py hive leave "Finished launcher check" --agent Agy-CedarPuff41
```

</details>

<details>
<summary>Offline installer, manual setup or existing bridge</summary>

Extract the ZIP from [Phone and PC](#phone-and-pc). Choose one option.

- **Offline** — Open `bridge.html`. Generate a token and copy the script. Paste into LLR and run once.
- **Manual** — Copy `bridge/LLR_Remote_Bridge.js`. Set `TOKEN` to a long random password inside the quotes. Paste into LLR and run once.
- **Already running** — Keep the current script and token.

- On the phone, use the [single setup block](#phone-and-termux).
- On a PC, use [Phone and PC](#phone-and-pc) with the matching script.

**Using a secret manager?**

- Set `LLR_HOST` to `IP:PORT` and supply `LLR_TOKEN`.
- Run `python llr.py ping`. Expect `pong v4`.
- Settings priority is environment → local `llr_bridge.json` → home `.llr_bridge.json`.
- `onboard.py --status` checks only the home file.

</details>

<details>
<summary>Update the bridge</summary>

1. Back up the old script privately.
2. Run it again to stop it.
3. Download the latest client and matching phone script.
4. Replace the old script. Keep your token and port.
5. Start HiveMind, then the bridge.
6. Run `python llr.py ping`. Look for `pong v4`.

</details>

For manual Android updates, follow [the phone Downloads guide](docs/PHONE-DOWNLOADS.md). Check the phone mount before using a workspace folder.
