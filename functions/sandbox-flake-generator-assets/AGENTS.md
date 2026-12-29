# Agent notes

This project is set up to run inside an `agent-sandbox` sandbox.

- Do not assume NixOS just because packages are managed by Nix. The host may be another Linux distribution or macOS; avoid NixOS-specific assumptions and paths such as `/run/current-system` or `nixos-rebuild`.
- If a binary or file is missing, do not search the whole filesystem or assume the environment is broken. It is probably not out of place, just inaccessible: only the workspace and paths declared in `flake.nix` are exposed, and only packages in `allowedPackages` are on `PATH`.
- If a needed path, package, or domain is blocked, check `flake.nix` (`rwDirs`, `rwFiles`, `roDirs`, `roFiles`, `allowedPackages`, `allowedDomains`) and just ask the user to add it to the sandbox. Asking is the expected path; do not hack around the sandbox or settle for a suboptimal workaround.
- Network access is restricted to `allowedDomains`; blocked requests are expected when a domain is not listed.
- `sudo` and host services are unavailable; keep persistent work inside the workspace or declared writable paths.
