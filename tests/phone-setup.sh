#!/usr/bin/env bash
# Offline Termux branch checks. No package installation or access to phone files.
set -euo pipefail
cd "$(dirname "$0")/.."
sandbox=$(mktemp -d)
trap 'rm -rf -- "$sandbox"' EXIT
export HOME=$sandbox PREFIX=$sandbox/com.termux/files/usr
source_text=$(cat docs/setup.sh)
source <(sed '/^main "\$@"$/,$d' docs/setup.sh)
function proot-distro {
    echo "$1 $2" >> "$sandbox/events"
    case "$1 $2" in
        'install --help') echo 'Install an OCI image' ;;
        'install ubuntu:24.04') touch "$sandbox/installed" ;;
        'login ubuntu')
            [[ -f $sandbox/installed ]] || return 1
            case "${!#}" in
                'test -s '*) return 1 ;;
                'read -r folder '*) echo '<html></html>' ;;
            esac ;;
        *) return 1 ;;
    esac
}
curl() { return 22; }
function termux-open { grep -q '<html>' "${!#}"; }
termux_setup
platform=termux
open_installer nova
shortcut <<< "$source_text"
bash -n "$HOME/llr-start"
termux_setup
[[ $(grep -c '^install ubuntu:24.04' "$sandbox/events") == 1 ]]
mkdir -p "$PREFIX/var/lib/proot-distro/containers/ubuntu"
rm "$sandbox/installed"
if (termux_setup); then echo 'Broken Ubuntu should not be reset'; exit 1; fi
[[ $(grep -c '^install ubuntu:24.04' "$sandbox/events") == 1 ]]
echo 'Termux setup checks passed'

# Model PRoot command dispatch without modifying real user accounts.
for bad in root ubuntu new 'BadName' '../user' '-o' 'name;id' 'user space' '9name'; do
    if valid_name "$bad"; then exit 1; fi
done
valid_name nova
export sandbox
function guest {
    local account=$1
    shift
    if [[ $1 == /usr/bin/getent ]]; then cat "$sandbox/passwd"; return; fi
    case "${!#}" in
        packages) [[ $account == root ]]; return ;;
        client) [[ $account != root ]]; touch "$sandbox/$account/llr-start"; return ;;
        *'id -u'*) [[ $account != root && -d $sandbox/$account ]]; return ;;
        'test -s '*llr-start*) test -f "$sandbox/$account/llr-start"; return ;;
        'test -s '*) return 1 ;;
        'cd "$HOME"'*) echo "$account" >> "$sandbox/launched"; return ;;
    esac
    [[ $account == root && $1 == /bin/bash && $2 == -c && $3 == *'useradd -m'* ]] || return 1
    # Run the actual account policy against an unprivileged fake passwd database.
    local code=${3//\/home\//$sandbox/}
    /bin/bash -c '
        getent() { [[ $1 == passwd ]] && grep "^$2:" "$sandbox/passwd"; }
        useradd() {
            [[ $* == *" -p ! "* ]] || exit 1
            mkdir "$sandbox/${!#}"
            echo "${!#}:x:1010:1010:LLR-Profile:$sandbox/${!#}:/bin/bash" >> "$sandbox/passwd"
        }
    '"$code" llr "$5" "$6"
}
touch "$sandbox/passwd"
profiles new <<< $'root\nnova\ny'
profiles menu <<< $'\nnova\npixel\ny'
profiles menu <<< $'nova\ny'
[[ $(cat "$sandbox/launched") == $'nova\npixel\nnova' ]]
[[ $(wc -l < "$sandbox/passwd") == 2 ]]
[[ $(stat -c %a "$sandbox/nova") == 700 ]]
echo 'New profile, collision and reopen checks passed'
