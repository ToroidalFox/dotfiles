## Bootstrap

Assuems that `nix`, `curl`, `tar` are available.

```sh
curl -Ls https://github.com/ToroidalFox/dotfiles/archive/refs/heads/nix.tar.gz | tar -xz
# start nix-daemon
# cd into the extracted
nix run home-manager/release-26.05 -- switch --flake .#linux-<>-min
just add-gh-key ID
jj git clone ghID:ToroidalFox/dotfiles.git .dotfiles
cd .dotfiles
```

## Note

Requires `qdbus` for `desktop` flag (included in `full` preset) which might need some `PATH` manipulation.
