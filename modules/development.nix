{
  inputs,
  config,
  pkgs,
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
