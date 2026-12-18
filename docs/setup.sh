#!/usr/bin/env bash
# LLR Bridge phone setup. Run with bash from Termux or Ubuntu.
set -euo pipefail
umask 077
# Fish may be the user's login shell. Only this setup process needs Bash.
export SHELL="${BASH:-/bin/bash}"

fail() { printf 'Stopped: %s\n' "$*" >&2; exit 1; }
retry() {
    "$@" && return 0
    echo 'Retrying once in 3 seconds...' >&2
    sleep 3
    "$@"
}
fetch() {
    curl -fLsS --proto '=https' --proto-redir '=https' --connect-timeout 15 \
        --max-time 120 --retry 2 -o "$2" "$1"
}
shortcut() {
    local target="$HOME/llr-start" temp
    if [[ -L $target || ( -e $target && ! -f $target ) ]] ||
       { [[ -f $target ]] && ! grep -qx '# LLR phone launcher v1' "$target"; }; then
        fail "Keep your existing $target. Move it aside before setting up the shortcut."
    fi
    temp=$(mktemp "$HOME/.llr-start.XXXXXX")
    { echo '# LLR phone launcher v1'; cat; } > "$temp"
    mv -f "$temp" "$target"
}
ubuntu_packages() {
    local missing=() admin=() pair
    for pair in git:git curl:curl python3:python3 tar:tar gzip:gzip sha256sum:coreutils useradd:passwd runuser:util-linux; do
        command -v "${pair%%:*}" >/dev/null || missing+=("${pair#*:}")
    done
    [[ -s /etc/ssl/certs/ca-certificates.crt ]] || missing+=(ca-certificates)
    if (( ${#missing[@]} )); then
        if (( EUID != 0 )); then
            command -v sudo >/dev/null || fail 'Exit Ubuntu and run setup from Termux to install missing packages.'
            admin=(sudo)
        fi
        retry "${admin[@]}" apt-get -o Acquire::Retries=2 update ||
            fail 'Check Wi-Fi and the Ubuntu package sources. Run setup again.'
        "${admin[@]}" apt-get -o DPkg::Lock::Timeout=60 install -y --no-install-recommends "${missing[@]}" ||
            fail 'Check free space and apt errors. Do not delete lock files.'
    fi
    if ! command -v bwrap >/dev/null && [[ ${1:-} != client ]]; then
        if (( EUID == 0 )) || { command -v sudo >/dev/null && sudo -n true 2>/dev/null; }; then
            if (( EUID != 0 )); then admin=(sudo); fi
            if ! "${admin[@]}" apt-get -o DPkg::Lock::Timeout=60 install -y --no-install-recommends bubblewrap; then
                "${admin[@]}" apt-get -o Acquire::Retries=2 update &&
                    "${admin[@]}" apt-get install -y --no-install-recommends bubblewrap ||
                    echo 'Bubblewrap unavailable. Use a supported PC for sandboxed commands.'
            fi
        else
            echo 'Bubblewrap missing. Run setup from Termux to install it as Ubuntu root.'
        fi
    fi
}
# Never inherit another profile's tokens, configuration paths or shell startup files.
guest() {
    local account=$1 home=/root
    shift
    [[ $account == root ]] || home="/home/$account"
    local clean=(/usr/bin/env -i "HOME=$home" "USER=$account" "LOGNAME=$account"
        SHELL=/bin/bash "TERM=${TERM:-xterm-256color}" LANG=C.UTF-8
        PATH=/usr/local/bin:/usr/bin:/bin:/usr/local/sbin:/usr/sbin:/sbin)
    if [[ $platform == termux ]]; then
        proot-distro login ubuntu --user "$account" -- "${clean[@]}" "$@"
    elif [[ $account == root ]]; then
        "${clean[@]}" "$@"
    else
        runuser -u "$account" -- "${clean[@]}" "$@"
    fi
}
valid_name() {
    [[ $1 =~ ^[a-z][a-z0-9_]{0,19}$ && $1 != root && $1 != ubuntu && $1 != new ]]
}
account_action() {
    local action=$1 name=$2
    valid_name "$name" || fail 'Use 1–20 lowercase letters, digits or underscores. Start with a letter.'
    guest root /bin/bash -c '
        set -eu
        name=$2
        home=/home/$name
        if [[ $1 == new ]]; then
            if getent passwd "$name" >/dev/null || getent group "$name" >/dev/null ||
               [[ -e $home || -L $home ]]; then
                echo "Name already in use. Choose another." >&2
                exit 17
            fi
            useradd -m -U -s /bin/bash -d "$home" -c LLR-Profile -p "!" "$name"
            chmod 700 "$home"
        fi
        IFS=: read -r login _ uid _ label dir shell < <(getent passwd "$name")
        [[ $login == "$name" && $uid -ge 1000 && $label == LLR-Profile &&
           $dir == "$home" && -d $home && ! -L $home ]] ||
            { echo "This is not an LLR profile." >&2; exit 1; }
    ' llr "$action" "$name"
}
profiles() {
    local mode=new user= reply= rc=0
    if [[ ${1:-} == menu ]]; then
        echo 'Existing profiles:'
        guest root /usr/bin/getent passwd | awk -F: '$5 == "LLR-Profile" {print "  " $1}'
        read -rp 'New profile [Enter] or type a profile name to reopen: ' reply
        if [[ -n $reply ]]; then mode=reopen; user=$reply; fi
    fi
    if [[ $mode == new ]]; then
        guest root /bin/bash -c "$source_text" llr packages
        while :; do
            read -rp 'New Ubuntu username (example: nova): ' user
            if ! valid_name "$user"; then
                echo 'Use 1–20 lowercase letters, digits or underscores. Start with a letter. Avoid root, ubuntu and new.'
                continue
            fi
            if account_action new "$user"; then break; else rc=$?; fi
            [[ $rc == 17 ]] || fail 'Unable to create the Ubuntu profile. Check the error above.'
        done
    else
        account_action reopen "$user" || fail 'Choose a profile created by this installer.'
    fi
    echo "Ubuntu profile: $user"
    guest "$user" /bin/bash -c '
        [[ $(id -u) != 0 && $(id -un) == "$USER" && $HOME == "/home/$USER" && -w $HOME ]]
    ' || fail 'Wrong Ubuntu identity or home permissions. Stopping before sign-in.'
    if [[ $mode == new ]] || ! guest "$user" /bin/bash -c 'test -s "$HOME/llr-start"'; then
        guest "$user" /bin/bash -c "$source_text" llr client
    fi
    if ! guest "$user" /bin/bash -c 'test -s "$HOME/.llr_bridge.json"'; then
        read -rp 'Is the bridge already running? [y/N] ' reply
        if [[ $reply != y && $reply != Y ]]; then
            if [[ $platform == termux ]]; then open_installer "$user"
            else echo 'Open https://ishesensei.github.io/LLR-Bridge/bridge.html on the phone.'; fi
        fi
    fi
    echo 'Use the running bridge token. Keep this terminal open.'
    guest "$user" /bin/bash -c 'cd "$HOME" && exec /bin/bash "$HOME/llr-start"'
}
termux_setup() {
    echo '1/3  Checking Termux and Ubuntu'
    if ! command -v proot-distro >/dev/null; then
        retry pkg update -y && retry pkg install -y proot-distro ||
            fail 'Try termux-change-repo, choose another main mirror and rerun.'
    fi
    local base="$PREFIX/var/lib/proot-distro"
    if ! proot-distro login ubuntu -- /bin/true 2>/dev/null; then
        if [[ -e $base/containers/ubuntu || -e $base/installed-rootfs/ubuntu ]]; then
            fail 'Ubuntu exists but cannot start. Run proot-distro login ubuntu to see why. Nothing was reset.'
        fi
        if [[ -d $base/containers ]] || grep -qiE 'image|docker|oci' <<< "$(proot-distro install --help 2>&1)"; then
            proot-distro install ubuntu:24.04 || fail 'Check free space and internet, then run setup again.'
        else
            proot-distro install ubuntu || fail 'Check storage and run pkg install proot-distro to update.'
        fi
    fi
}
open_installer() {
    local user=$1
    local page=https://ishesensei.github.io/LLR-Bridge/bridge.html html
    echo 'For a new bridge, save the token, then copy the script into LLR and run it.'
    if curl -fsSL --connect-timeout 8 --max-time 20 -o /dev/null "$page"; then
        echo "Phone installer: $page"
        termux-open-url "$page" || echo 'Open the link above on your phone.'
    else
        echo 'Online installer unreachable. Opening your local copy.'
        html=$(mktemp "$HOME/llr-XXXXXXXX.html")
        if guest "$user" /bin/bash -c 'read -r folder < "$HOME/.llr-run/client-name"; cat "$HOME/$folder/bridge.html"' > "$html"; then
            termux-open --content-type text/html "$html" || echo "Open $html in your browser."
        fi
    fi
}
ubuntu_setup() {
    export PATH="$HOME/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
    unset LD_PRELOAD LD_LIBRARY_PATH PYTHONHOME PYTHONPATH
    cd "$HOME"
    if [[ $1 == packages ]]; then ubuntu_packages packages; return; fi
    [[ $EUID != 0 && $HOME == "/home/$(id -un)" ]] || fail 'Create a separate Ubuntu user first.'
    echo '2/3  Checking Codex in Ubuntu'
    work=$(mktemp -d "$HOME/.llr-install.XXXXXX")
    trap 'rm -rf -- "$work"' EXIT
    if ! codex --version 2>/dev/null ||
       ! grep -q -- '--no-daemon' <<< "$(codex remote-control --help 2>/dev/null)"; then
        fetch https://chatgpt.com/codex/install.sh "$work/install.sh" ||
            fail 'Cannot download the official Codex installer. Check your connection.'
        CODEX_NON_INTERACTIVE=1 sh "$work/install.sh" ||
            fail 'Codex installation failed. Check storage and GitHub access, then retry.'
        hash -r
        codex --version || fail 'Codex cannot run on this device. See the error above.'
    fi
    echo '3/3  Checking LLR Bridge'
    local dest url=https://github.com/Ishesensei/LLR-Bridge.git
    local folder remote selected=
    for folder in "$HOME/LLR-Bridge" "$HOME/LLR-Bridge-phone"; do
        if [[ ! -e $folder && ! -L $folder ]]; then
            git -c http.version=HTTP/1.1 clone --depth 1 "$url" "$work/client" ||
                git -c http.version=HTTP/1.1 clone --depth 1 "$url" "$work/retry" ||
                fail 'Cannot reach GitHub. Check Wi-Fi and try again.'
            if [[ -d $work/retry ]]; then mv -T "$work/retry" "$folder"
            else mv -T "$work/client" "$folder"; fi
            selected=$folder
            break
        fi
        if [[ -d $folder/.git && ! -L $folder ]]; then
            remote=$(git -C "$folder" remote get-url origin 2>/dev/null || true)
            if [[ ${remote,,} == ${url,,} && $(git -C "$folder" branch --show-current) == main ]] &&
               git -C "$folder" diff --quiet && git -C "$folder" diff --cached --quiet &&
               [[ -z $(git -C "$folder" status --porcelain) ]]; then
                if git -C "$folder" pull --ff-only origin main || [[ -s $folder/phone_connect.py ]]; then
                    selected=$folder
                    break
                fi
            fi
        fi
        echo "Preserving existing folder: $folder"
    done
    [[ -n $selected ]] || fail 'Both setup folders contain local work. Save your edits before retrying.'
    dest=$selected
    echo "Client folder: $dest"
    cd "$dest"
    [[ -s phone_connect.py && -s AGENTS.md ]] || fail 'This checkout needs a newer client. Keep a backup before replacing it.'
    python3 tools/sync_bridge.py --check
    export XDG_RUNTIME_DIR="$HOME/.llr-run"
    if ! python3 tools/phone_check.py; then
        echo 'Retrying startup once with a fresh process.'
        sleep 2
        python3 tools/phone_check.py || fail 'Codex did not start. Keep your data and check the error above.'
    fi
    if ! command -v bwrap >/dev/null || ! bwrap --unshare-user --ro-bind / / -- /bin/true 2>/dev/null; then
        echo 'Android may block sandboxed commands. Use the PC setup if commands fail.'
    fi
    printf '%s\n' "${dest##*/}" > "$work/client-name"
    mv -T "$work/client-name" "$HOME/.llr-run/client-name"
    shortcut <<'LAUNCH'
set -eu
export PATH="$HOME/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
unset LD_PRELOAD LD_LIBRARY_PATH PYTHONHOME PYTHONPATH
export XDG_RUNTIME_DIR="$HOME/.llr-run" SHELL=/bin/bash
umask 077
read -r folder < "$XDG_RUNTIME_DIR/client-name"
case "$folder" in LLR-Bridge|LLR-Bridge-phone) cd "$HOME/$folder" ;; *) exit 1 ;; esac
python3 tools/phone_check.py
python3 phone_connect.py
mode=${1:-}
if [[ -z $mode ]]; then
    read -rp 'Chat in [1] Termux or [2] browser via remote control? [1] ' choice
    case "$choice" in
        2) mode=remote ;;
        1|"") mode=local ;;
        *) echo 'No session started.'; exit 1 ;;
    esac
fi
if ! codex login status >/dev/null 2>&1; then
    codex login --device-auth || codex login
fi
case "$mode" in
    remote)
        echo 'Keep this window open. Ctrl+C stops remote control.'
        if codex remote-control --no-daemon; then exit 0; fi
        read -rp 'Remote control stopped. Open local Codex instead? [y/N] ' answer
        [[ $answer == y || $answer == Y ]] || exit 1
        exec codex --no-daemon ;;
    local) exec codex --no-daemon ;;
    *) echo 'Use bash ~/llr-start or bash ~/llr-start remote'; exit 1 ;;
esac
LAUNCH
}
main() {
    case "$(uname -m)" in
        aarch64|arm64|x86_64) ;;
        *) fail 'Use a 64-bit ARM or Intel device, or the PC setup.' ;;
    esac
    if [[ ${1:-} == packages || ${1:-} == client ]]; then
        ubuntu_setup "$1"
        return
    fi
    source_text=$(cat "${BASH_SOURCE[0]}")
    if [[ -f /etc/os-release ]] && grep -Eq '^ID="?ubuntu"?$' /etc/os-release; then
        [[ $EUID == 0 && -d /data/data/com.termux/files/usr ]] ||
            fail 'Open a regular Termux tab outside Ubuntu and paste the block there.'
        platform=ubuntu
    elif [[ ${PREFIX:-} == */com.termux/files/usr ]] && command -v pkg >/dev/null; then
        platform=termux
        termux_setup
    else
        fail 'Open Termux and run this setup there.'
    fi
    if [[ ${BASH_SOURCE[0]} -ef "$HOME/llr-start" ]]; then
        profiles menu
    else
        shortcut <<< "$source_text"
        profiles new
    fi
}
main "$@"
