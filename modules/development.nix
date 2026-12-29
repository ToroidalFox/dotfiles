{
  inputs,
  config,
  pkgs,
  lib,
  username,
  isLinux,
  isDarwin,
  ...
}:

let
  rustToolchain = pkgs.rust-bin.stable.latest.default.override {
    extensions = [
      "rust-src"
      "rust-analyzer"
    ];
  };
in
{
  home.packages =
    with pkgs;
    [
      tombi
      opencode
      rtk # rtk init -g --opencode
      android-cli # android init
      (codegraph.override { nodejs-slim = nodejs-slim_24; }) # codegraph install
      rustToolchain
      rust-script
      clang
      clang-tools
      meson
      ninja
      vscode-langservers-extracted
      uv
      ruff
      ty
    ]
    ++ pkgs.lib.optionals isLinux (
      with pkgs;
      [
        mold
      ]
    );

  home.activation.rtkPluginCheck = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    # Warn when an rtk upgrade changes the OpenCode plugin template.
    (
      set +e
      version="$(${pkgs.rtk}/bin/rtk --version 2>/dev/null)"
      [ -n "$version" ] || exit 0
      state_file="''${XDG_STATE_HOME:-$HOME/.local/state}/rtk/opencode-plugin-version"
      previous="$(cat "$state_file" 2>/dev/null)"
      [ "$version" != "$previous" ] || exit 0
      plugin_file="''${XDG_CONFIG_HOME:-$HOME/.config}/opencode/plugins/rtk.ts"
      if ${pkgs.rtk}/bin/rtk init -g --opencode --dry-run 2>/dev/null | grep -qi plugin; then
        warnEcho "rtk: OpenCode plugin at $plugin_file differs from the $version template"
        warnEcho "rtk: run 'rtk init -g --opencode' to refresh it"
      fi
      if [ -z "''${DRY_RUN:-}" ]; then
        mkdir -p "$(dirname "$state_file")"
        printf '%s\n' "$version" > "$state_file"
      fi
    ) || true
  '';

  home.activation.androidCliInit = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    # Run android init when the CLI version changes.
    (
      set +e
      android="${pkgs.android-cli}/bin/android"
      version="$($android --version 2>/dev/null)"
      [ -n "$version" ] || exit 0
      state_file="''${XDG_STATE_HOME:-$HOME/.local/state}/android-cli/init-version"
      previous="$(cat "$state_file" 2>/dev/null)"
      [ "$version" != "$previous" ] || exit 0
      if [ -z "''${DRY_RUN:-}" ]; then
        if output="$($android init 2>&1)"; then
          mkdir -p "$(dirname "$state_file")"
          printf '%s\n' "$version" > "$state_file"
          noteEcho "android-cli: initialized $version"
        else
          warnEcho "android-cli: init failed for $version"
          printf '%s\n' "$output" >&2
        fi
      fi
    ) || true
  '';

  programs.cargo = {
    enable = true;
    package = null;
    settings = {
      # empty
    }
    // (pkgs.lib.optionalAttrs isLinux {
      target."cfg(target_os = \"linux\")" = {
        linker = "clang";
        rustflags = [
          "-C"
          "link-arg=-fuse-ld=mold"
        ];
      };
    });
  };
  home.sessionPath = [ "$CARGO_HOME/config.toml" ];
  programs.ty = {
    enable = true;
    settings = {
      project-manager.script = "uv";
    };
  };

  systemd.user.services.opencode = pkgs.lib.mkIf isLinux {
    Unit = {
      Description = "OpenCode background service";
    };
    Service = {
      Type = "exec";
      WorkingDirectory = config.home.homeDirectory;
      ExecStart = "${pkgs.opencode}/bin/opencode service start";
      Environment = [
        "OPENCODE_PRINT_LOGS=1"
        "OPENCODE_LOG_LEVEL=INFO"
      ];
      RemainAfterExit = "yes";
    };
    Install.WantedBy = [ "default.target" ];
  };

  launchd.agents.opencode = pkgs.lib.mkIf isDarwin {
    enable = true;
    config = {
      ProgramArguments = [
        "${pkgs.opencode}/bin/opencode"
        "service"
        "start"
      ];
      WorkingDirectory = config.home.homeDirectory;
      EnvironmentVariables = {
        OPENCODE_PRINT_LOGS = "1";
        OPENCODE_LOG_LEVEL = "INFO";
      };
      RunAtLoad = true;
      AbandonProcessGroup = true;
      ProcessType = "Background";
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/opencode.out.log";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/opencode.err.log";
    };
  };
}
