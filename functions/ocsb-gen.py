#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["typer>=0.12"]
# ///

from __future__ import annotations

from pathlib import Path
from types import SimpleNamespace

import typer

SETS: tuple[str, ...] = ("rust", "c")
FLAKE = Path("flake.nix")

app = typer.Typer(add_completion=False)


class FlakeInput:
    def __init__(self, url: str):
        self.url = url


def to_bool_map(names: list[str]) -> dict[str, bool]:
    selected = set(names)
    unknown = selected.difference(SETS)
    if unknown:
        raise typer.BadParameter(
            f"unknown key(s): {', '.join(sorted(unknown))} (known: {', '.join(SETS)})"
        )
    return {key: key in selected for key in SETS}


def render_flag_set(flags: dict[str, bool]) -> str:
    body = ", ".join(f"{key} = {value}" for key, value in flags.items())
    return "{" + body + "}"


def join_as_indented_lines(list: list[str], indent_level: int):
    return "\n".join("  " * indent_level + x for x in list)


def main(
    keys: list[str] | None = typer.Argument(
        None,
        help="Keys to set to true. Anything else is rejected.",
    ),
) -> None:
    flags = to_bool_map(keys or [])

    if FLAKE.exists():
        typer.echo("did nothing; flake already exists")
        return

    inputs = [
        'nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";',
        'agent-sandbox.url = "github:archie-judd/agent-sandbox.nix";',
    ]
    definitions = []
    overlays = []
    packages = [
        "pkgs.zsh",
        "pkgs.starship",
        "pkgs.eza",
        "pkgs.bat",
        # "pkgs.jujutsu",
    ]
    rw_dirs = []
    rw_files = []
    ro_dirs = []
    ro_files = []
    allowedDomains = [
        '"opencode.ai" = "*"',
        # web search services for opencode
        '"mcp.exa.ai" = [ "GET" "HEAD" "POST" ];',
        '"mcp.firecrawl.dev" = [ "GET" "HEAD" "POST" ];',
        '"search.parallel.ai" = [ "GET" "HEAD" "POST" ];',
        '"agent.tinyfish.ai" = [ "GET" "HEAD" "POST" ];',
        '"api.tavily.com" = [ "GET" "HEAD" "POST" ];',
        # github
        '"raw.githubusercontent.com" = [ "GET" "HEAD" ];',
    ]

    if flags["rust"]:
        inputs.append('rust-overlay.url = "github:oxalica/rust-overlay"')
        definitions.append(
            """rustToolchain = pkgs.rust-bin.stable.latest.default.override {
                extensions = [ "rust-src" "rust-analyzer" ];
            };"""
        )
        overlays.append("(import inputs.rust-overlay)")
        allowedDomains.append('"crates.io" = [ "GET" "HEAD" ];')
    # TODO: generate flake.nix from `flags`.
    # typer.echo(render_flag_set(flags))

    inputs = join_as_indented_lines(inputs, 2)
    definitions = join_as_indented_lines(definitions, 3)
    overlays = join_as_indented_lines(overlays, 7)
    packages = join_as_indented_lines(packages, 7)
    rw_dirs = join_as_indented_lines(rw_dirs, 0)
    rw_files = join_as_indented_lines(rw_files, 0)
    ro_dirs = join_as_indented_lines(ro_dirs, 0)
    ro_files = join_as_indented_lines(ro_files, 0)
    allowedDomains = join_as_indented_lines(allowedDomains, 0)
    output = f"""
{{
  inputs = {{
{inputs}
  }};


  outputs =
    {{ nixpkgs, agent-sandbox, ... }}:
    let
      forAllSystems = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
{definitions}
    in
    {{
      devShells = forAllSystems (
        system:
        let
          pkgs = import nixpkgs {{
            system = system;
            overlays = [
{overlays}
            ]
          }};
          sbx = agent-sandbox.lib.${{system}};
          opencode-sandboxed = sbx.mkSandbox {{
            pkg = pkgs.opencode;
            binName = "opencode";
            outName = "sandboxed-opencode"; # or whatever alias you'd like
            allowedPackages = sbx.commonTools ++ [
            ]
            ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
              # pkgs.clang
              # pkgs.mold
            ];
            # Uncomment to always work in one directory, wherever you launch from:
            # workspaceDir = "$HOME/projects/my-project";
            rwDirs = [
              "$HOME/.config/opencode"
              "$HOME/.local/share/opencode"
              "$HOME/.local/state/opencode"
              "$HOME/.cache/opencode"
              # "$HOME/.cache/cargo" # rust cargo cache and registry
            ];
            rwFiles = [ ];
            roFiles = [
              "$HOME/.cargo/config.toml"
            ];
            roDirs = [ ];
            # For git identity, uncomment to bind your host gitconfig (see README):
            # roFiles = [ "$HOME/.config/git/config" ];
            env = {{
              # Pass secrets as shell variable references (e.g. "$TOKEN"), not
              # via builtins.getEnv, so they expand at runtime and stay out of
              # the /nix/store.
              # ANTHROPIC_API_KEY = "$ANTHROPIC_API_KEY";
              # OPENAI_API_KEY = "$OPENAI_API_KEY";
              # GITHUB_TOKEN = "$GITHUB_TOKEN";
              CARGO_HOME = "$HOME/.cache/cargo";
            }};
            # opencode is multi-provider: keep the domains of the providers you
            # configure, and drop the rest.
            allowedDomains = {{
              "raw.githubusercontent.com" = [
                "GET"
                "HEAD"
              ];
              # "api.github.com" = [ "GET" "HEAD" ];
              # "crates.io" = [ "GET" "HEAD" ];
            }};
          }};
        in
        {{
          default = pkgs.mkShell {{
            packages = [ opencode-sandboxed ] ++ rustTools ++ otherTools;
            shellHook = "exec zsh";
          }};
        }}
      );
    }};
}}
"""
    typer.echo(output)


if __name__ == "__main__":
    typer.run(main)
