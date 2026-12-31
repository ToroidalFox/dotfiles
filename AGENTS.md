# Modules

Home Manager flake for Linux (darwin stubbed out). Modules are wired in `flake.nix` by preset (`min`, `dev`, `full`, `full-topbar`).

- `modules/common.nix` — Base packages, shell tools, `~/.justfile` symlink; loaded by all presets.
- `modules/linux.nix` — Linux-only stub (empty for now).
- `modules/development.nix` — Dev toolchain (Rust, C, Python, editors/LSPs); `dev` + `full` + `full-topbar`.
- `modules/desktop.nix` — Desktop apps and Alacritty config (cross-platform); `full` + `full-topbar`.
- `modules/desktop-linux.nix` — Flatpaks, rclone Google Drive mount, Linux desktop tweaks; `full` + `full-topbar`.
- `modules/plasma.nix` — KDE Plasma config, shortcuts, and KWin link-farm; `full` + `full-topbar` (`topbar` docks the panel at the top).
- `link-farm/` — Live-mutable configs symlinked out-of-store (`just-home/.justfile`, `kwin-modules/`, `mitos/`).
- `functions/ocsb-gen.py` — `uv` script that scaffolds an `agent-sandbox` `flake.nix` for a new project.
- `.justfile` — Task runner: `switch`, preset selection, `add-gh-key`/`ghrk` (YubiKey SSH key + GitHub host).
- `extras/`, `PACKAGES.md` — Non-Nix notes and manually managed packages.
