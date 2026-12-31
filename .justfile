[private]
default:
    @just --list --unsorted

[private]
edit:
    @$EDITOR .justfile

presets := 'min|dev|full|full-topbar'
preset-file-path := home_dir() + "/.d-tox-preset"
preset-name := if path_exists(preset-file-path) == "true" { trim(read(preset-file-path)) } else { "min" }
flake-target := if os() == "macos" { "darwin" } else { "linux" }

[arg('preset', pattern=presets)]
[doc('Set default preset (' + presets + ')')]
set-preset preset:
    echo {{ preset }} > "{{ preset-file-path }}"

# Print current preset
get-current-preset:
    cat "{{ preset-file-path }}"
alias gcp := get-current-preset

# Switch home-manager config
[arg('preset', pattern=presets)]
switch preset=preset-name:
    home-manager switch --flake .#{{ flake-target }}-{{ arch() }}-{{ preset }} --option warn-dirty false

# Upgrade, switch, and power off
[confirm]
[linux]
switch-shutdown:
    #!/usr/bin/env bash
    set -euo pipefail
    sudo dnf upgrade --refresh
    cd "{{ justfile_directory() }}"
    just switch
    systemctl poweroff

alias ghrk := add-gh-key
# Add YubiKey SSH key for GitHub
[arg('id', pattern='[0-9]+')]
add-gh-key id:
    #!/usr/bin/env bash
    set -eo pipefail
    tmpdir="$(mktemp -d)"
    trap 'rm -rf "$tmpdir"' EXIT

    KEY_NAME="rk{{ id }}-ed25519"
    if [ -n "$SUDO_USER" ]; then
        TARGET_USER="$SUDO_USER"
        USER_HOME=$(getent passwd "$SUDO_USER" | cut -d: -f6)
    else
        TARGET_USER="$(id -un)"
        USER_HOME="$HOME"
    fi
    SSH_DIR="$USER_HOME/.ssh"
    SSH_CONFIG="$SSH_DIR/config"

    if [ -e "$SSH_CONFIG" ] && grep -qxF "Host gh{{ id }}" "$SSH_CONFIG"; then
        echo "Host gh{{ id }} already exists in $SSH_CONFIG" >&2
        exit 1
    fi
    if [ -e "$SSH_DIR/$KEY_NAME" ]; then
        echo "$SSH_DIR/$KEY_NAME already exists" >&2
        exit 1
    fi

    if [ ! -d "$SSH_DIR" ]; then
        mkdir "$SSH_DIR" 
        chown "$TARGET_USER:$(id -gn "$TARGET_USER")" "$SSH_DIR"
    fi
    cd "$tmpdir"
    ssh-keygen -K
    mv "$(find "$tmpdir" -maxdepth 1 -type f ! -name '*.pub' -print -quit)" "$SSH_DIR/$KEY_NAME"
    mv "$(find "$tmpdir" -maxdepth 1 -type f -name '*.pub' -print -quit)" "$SSH_DIR/$KEY_NAME.pub"
    chown "$TARGET_USER:$(id -gn "$TARGET_USER")" "$SSH_DIR/$KEY_NAME"*

    if [ ! -e "$SSH_CONFIG" ]; then
        touch "$SSH_CONFIG"
        chown "$TARGET_USER:$(id -gn "$TARGET_USER")" "$SSH_CONFIG"
    fi
    cat << EOF >> "$SSH_CONFIG"
    Host gh{{ id }}
        User git
        HostName github.com
        IdentityFile ~/.ssh/$KEY_NAME
        IdentitiesOnly yes
        KexAlgorithms mlkem768x25519-sha256

    EOF
