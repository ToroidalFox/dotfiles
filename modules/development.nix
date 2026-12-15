{ inputs, pkgs, username, isLinux, isDarwin, ... }:

let
  rustToolchain = pkgs.rust-bin.stable.latest.default.override {
    extensions = [ "rust-src" "rust-analyzer" ];
  };
in
{
  home.packages = with pkgs; [
    flake-edit
    tombi
    # opencode
    rtk
    rustToolchain
    clang
    clang-tools
    meson
    ninja
    vscode-langservers-extracted
    uv
    ruff
    ty
  ] ++ pkgs.lib.optionals isLinux (with pkgs; [
    mold
  ]);

  programs.cargo = {
    enable = true;
    package = null;
    settings = {
      # empty
    } // (pkgs.lib.optionalAttrs isLinux {
      target."cfg(target_os = \"linux\")" = {
        linker = "clang";
        rustflags = ["-C" "link-arg=-fuse-ld=mold"];
      };
    });
  };
  home.sessionPath = ["$CARGO_HOME/config.toml"];
  programs.ty = {
    enable = true;
    settings = {
      project-manager.script = "uv";
    };
  };
}
