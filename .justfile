[private]
default:
    @just --list --unsorted

[private]
edit:
    @$EDITOR .justfile

[arg('preset', pattern='min|dev|full')]
set-preset preset:
    echo {{ preset }} > {{ home_dir() }}/.d-tox-preset
get-current-preset:
    cat "{{ home_dir() }}/.d-tox-preset"
alias gcp := get-current-preset

preset-file-path := home_dir() + "/.d-tox-preset"
preset-name := if path_exists(preset-file-path) == "true" { trim(read(home_dir() + "/.d-tox-preset")) } else { "min" }
[arg('preset', pattern='min|dev|full')]
[linux]
switch preset=preset-name:
    home-manager switch --flake .#linux-{{ arch() }}-{{ preset }} --option warn-dirty false

[arg('preset', pattern='min|dev|full')]
[macos]
switch preset=preset-name:
    home-manager switch --flake .#darwin-{{ arch() }}-{{ preset }} --option warn-dirty false

[confirm]
switch-shutdown:
    #!/usr/bin/env bash
    set -euo pipefail
    sudo dnf upgrade --refresh
    cd "$HOME/.dotfiles"
    just switch
    systemctl poweroff

[linux]
set-shell shell:
    #!/usr/bin/env bash
    set -euo pipefail

    SHELL_PATH="${HOME}/.nix-profile/bin/{{ shell }}"

    if [[ ! -x "$SHELL_PATH" ]]; then
      echo "Error: $SHELL_PATH does not exist or is not executable" >&2
      exit 1
    fi

    # Add to /etc/shells only if not already present
    if ! grep -qxF "$SHELL_PATH" /etc/shells; then
      echo "Adding $SHELL_PATH to /etc/shells"
      echo "$SHELL_PATH" | sudo tee -a /etc/shells > /dev/null
    else
      echo "$SHELL_PATH is already in /etc/shells"
    fi

    # Change the login shell
    echo "Setting default shell to $SHELL_PATH"
    sudo chsh -s "$SHELL_PATH"

    echo "Done. Log out and back in (or start a new login shell) for the change to take effect."

ghrk id:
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

    if [ ! -d "$SSH_DIR" ]; then
        mkdir "$SSH_DIR" 
        chown "$TARGET_USER:$(id -gn "$TARGET_USER")" $SSH_DIR
    fi
    cd "$tmpdir"
    ssh-keygen -K
    mv "$(find "$tmpdir" -maxdepth 1 -type f ! -name '*.pub' -print -quit)" "$SSH_DIR/$KEY_NAME"
    mv "$(find "$tmpdir" -maxdepth 1 -type f -name '*.pub' -print -quit)" "$SSH_DIR/$KEY_NAME.pub"
    chown "$TARGET_USER:$(id -gn "$TARGET_USER")" "$SSH_DIR/$KEY_NAME"*

    if [ ! -d "$SSH_DIR/config" ]; then
        touch "$SSH_DIR/config"
        chown "$TARGET_USER:$(id -gn "$TARGET_USER")" "$SSH_DIR/config"
    fi
    cat << EOF >> $SSH_DIR/config
    Host gh{{ id }}
        User git
        HostName github.com
        IdentityFile ~/.ssh/$KEY_NAME
        IdentitiesOnly yes
        KexAlgorithms mlkem768x25519-sha256

    EOF
