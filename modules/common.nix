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
  link-farm =
    path:
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/link-farm/${path}";
  currentPlatform = pkgs.stdenv.hostPlatform.system;
in
{
  targets.genericLinux.enable = true;
  home.stateVersion = "26.11";
  home.username = username;
  home.homeDirectory = if isDarwin then "/Users/${username}" else "/home/${username}";
  programs.home-manager.enable = true;

  nix.package = pkgs.lib.mkDefault pkgs.nix;
  nix.settings = {
    warn-dirty = false;
  };

  home.packages =
    with pkgs;
    [
      zsh
      starship
      ripgrep
      fd
      bat
      git
      jujutsu
      jjui
      delta
      less
      just
      just-lsp
      zellij
      fastfetch
      yubikey-manager
      tombi
      nixd
      nil
      nixfmt
      btop
      eza
      trash-cli
      mosh
    ]
    ++ [
      inputs.mitos.packages.${currentPlatform}.default
    ];

  home.sessionPath = [ "~/.local/bin" ];
  home.file.".justfile".source = link-farm "just-home/.justfile";
  home.file.".config/mitos".source = link-farm "mitos/.config/mitos";
  home.sessionVariables = {
    EDITOR = "ms";
  };
  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    autosuggestion.strategy = [
      "completion"
      "history"
    ];
    syntaxHighlighting.enable = true;

    history = {
      size = 10000;
      save = 1000000;
      ignoreDups = true;
      ignoreSpace = true;
    };

    shellAliases = {
      sudo = "sudo env PATH=$PATH";
      rm = "rm -i";
      la = "ls -a";
      ll = "ls -l";
      lla = "ls -la";
      es = "eza";
      ea = "eza -a";
      el = "eza -l";
      ela = "eza -la";
      zj = "zellij";
      ji = "jjui";
      ff = "fastfetch";
      agent-sandbox-flake-gen = "rust-script ${config.home.homeDirectory}/.dotfiles/functions/sandbox-flake-generator.rs";
      utctime = "date -u +%Y-%m-%dT%H:%M:%SZ";
    };

    siteFunctions = {
      zja = ''
        zellij attach --create "''${1:-main}"
      '';
      ocp = ''
        "$@" | tee >(${if isDarwin then "pbcopy" else "wl-copy"})
        return ''${pipestatus[1]}
      '';
      justemplate = ''
        if [ ! -f .justfile ]; then cat << EOF > .justfile
        [private]
        default:
            @just --list --unsorted

        [private]
        edit:
            @\$EDITOR .justfile
        EOF
        fi
      '';
      simp = ''
        opencode run -m opencode-go/deepseek-v4.1-flash#low -- "$*"
      '';
      jjco = ''
        local function_name="jjco"
        local old_host=''${1:?usage: $function_name OLD_HOST NEW_HOST [REMOTE]}
        local new_host=''${2:?usage: $function_name OLD_HOST NEW_HOST [REMOTE]}
        local remote=''${3:-origin}
        local url host

        url=$(jj git remote list | awk -v r="$remote" '$1 == r { sub(/^[^ \t]+[ \t]+/, ""); print; exit }')
        [[ -n $url ]] || { echo "$function_name: no remote '$remote'" >&2; return 1; }

        if [[ $url == *://* ]]; then host=$\{url#*://\}; else host=$url; fi
        host=''${host%%[/:]*}   # strip path and port
        host=''${host##*@}      # strip user@

        if [[ $host != "$old_host" ]]; then
          echo "$function_name: '$remote' host is '$host', not '$old_host'" >&2
          return 1
        fi

        jj git remote set-url "$remote" "''${url/"$host"/"$new_host"}"
      '';
    };

    defaultKeymap = "emacs";
    initContent = ''
      bindkey '^[[1;5D' backward-word
      bindkey '^[[H'    beginning-of-line
      bindkey '^[[1;5C' forward-word
      bindkey '^[[F'    end-of-line

      zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
      zmodload zsh/zpty

      if command -v systemd-detect-virt >/dev/null 2>&1 &&
        [ "$(systemd-detect-virt)" = "wsl" ]; then
        # git config --global core.sshCommand /mnt/c/Windows/System32/OpenSSH/ssh.exe
        # export SSH_SK_HELPER="/mnt/c/Windows/System32/OpenSSH/ssh-sk-helper.exe"
        export BROWSER="explorer.exe"
      fi
    '';
  };
  programs.yazi = {
    enable = true;
    enableZshIntegration = true;
    plugins."jump-to-char" = pkgs.yaziPlugins.jump-to-char.overrideAttrs (old: {
      postPatch = ''
        substituteInPlace jump-to-char.yazi/main.lua \
          --replace-fail '{ "^" .. kw }' '{ "^" .. kw, insensitive = true }'
      '';
    });
    keymap.mgr.prepend_keymap = [
      {
        on = ";";
        run = "plugin jump-to-char";
        desc = "Jump to char";
      }
    ];
  };
  programs.starship = {
    enable = true;
    enableZshIntegration = true;
    presets = [ "plain-text-symbols" ];
    settings = {
      format = "$username$hostname$localip$shlvl$singularity$kubernetes$nats$directory$vcsh$vcs$docker_context$package$bun$c$cmake$cobol$cpp$daml$dart$deno$dotnet$elixir$elm$erlang$fennel$fortran$gleam$golang$gradle$haskell$haxe$helm$java$julia$kotlin$lua$maven$mojo$nim$nodejs$ocaml$odin$opa$perl$php$pulumi$purescript$python$quarto$raku$rlang$red$ruby$rust$scala$solidity$swift$terraform$typst$vlang$vagrant$xmake$zig$buf$guix_shell$nix_shell$conda$pixi$meson$spack$memory_usage$aws$gcloud$openstack$azure$direnv$env_var$mise$crystal$custom$sudo$cmd_duration$line_break$jobs$battery$time$status$container$netns$os$shell$character";
      vcs.order = [
        "jj"
        "git"
        "hg"
        "pijul"
        "fossil"
      ];
    };
  };

  programs.git = {
    enable = true;
    settings = {
      user.name = "ToroidalFox";
      user.email = "toroidalfox@gmail.com";
    };
  };
  programs.jujutsu = {
    enable = true;
    settings = {
      user.name = "ToroidalFox";
      user.email = "toroidalfox@gmail.com";

      revsets.log = "ancestors(@, 8) | ancestors(visible_heads(), 8) | ancestors(bookmarks(), 8) | ancestors(remote_bookmarks(), 8) | divergent()";

      "--scope" = [
        {
          "--when" = {
            commands = [ "diff" ];
          };
          ui = {
            diff-formatter = ":git";
            pager = "delta --side-by-side";
          };
        }
      ];
    };
  };
  programs.zellij = {
    enable = true;
    settings = {
      pane_frames = false;
      default_shell = "zsh";
      copy_on_select = false;
      plugins = {
        "tab-bar"._props.location = "zellij:tab-bar";
        "status-bar"._props.location = "zellij:status-bar";
        "strider"._props.location = "zellij:strider";
        "compact-bar"._props.location = "zellij:compact-bar";
        "session-manager"._props.location = "zellij:session-manager";
        "welcome-screen" = {
          _props.location = "zellij:session-manager";
          welcome_screen = true;
        };
        "file-picker" = {
          _props.location = "zellij:strider";
          cwd = "/";
        };
      };
      keybinds._props.clear-defaults = true;
      keybinds._children = [
        {
          shared_except = {
            _args = [ "locked" ];
            _children = [
              {
                bind = {
                  _args = [ "Ctrl L" ];
                  SwitchToMode = "Locked";
                };
              }
              {
                bind = {
                  _args = [ "Ctrl Q" ];
                  Quit = { };
                };
              }
              {
                bind = {
                  _args = [
                    "Ctrl Tab"
                    "Alt l"
                  ];
                  GoToNextTab = { };
                };
              }
              {
                bind = {
                  _args = [
                    "Ctrl Shift Tab"
                    "Alt h"
                  ];
                  GoToPreviousTab = { };
                };
              }
              {
                bind = {
                  _args = [
                    "Alt h"
                    "Alt Left"
                  ];
                  MoveFocusOrTab = "Left";
                };
              }
              {
                bind = {
                  _args = [
                    "Alt l"
                    "Alt Right"
                  ];
                  MoveFocusOrTab = "Right";
                };
              }
              {
                bind = {
                  _args = [
                    "Alt j"
                    "Alt Down"
                  ];
                  MoveFocus = "Down";
                };
              }
              {
                bind = {
                  _args = [
                    "Alt k"
                    "Alt Up"
                  ];
                  MoveFocus = "Up";
                };
              }
              {
                bind = {
                  _args = [ "Alt 1" ];
                  GoToTab = 1;
                };
              }
              {
                bind = {
                  _args = [ "Alt 2" ];
                  GoToTab = 2;
                };
              }
              {
                bind = {
                  _args = [ "Alt 3" ];
                  GoToTab = 3;
                };
              }
              {
                bind = {
                  _args = [ "Alt 4" ];
                  GoToTab = 4;
                };
              }
              {
                bind = {
                  _args = [ "Alt 5" ];
                  GoToTab = 5;
                };
              }
              {
                bind = {
                  _args = [ "Alt 6" ];
                  GoToTab = 6;
                };
              }
              {
                bind = {
                  _args = [ "Alt 7" ];
                  GoToTab = 7;
                };
              }
              {
                bind = {
                  _args = [ "Alt 8" ];
                  GoToTab = 8;
                };
              }
              {
                bind = {
                  _args = [ "Alt 9" ];
                  GoToTab = 9;
                };
              }
              {
                bind = {
                  _args = [ "Alt 0" ];
                  GoToTab = 10;
                };
              }
            ];
          };
        }
        {
          shared_except = {
            _args = [
              "normal"
              "locked"
            ];
            _children = [
              {
                bind = {
                  _args = [ "Esc" ];
                  SwitchToMode = "Normal";
                };
              }
            ];
          };
        }

        # locked mode
        {
          locked._children = [
            {
              bind = {
                _args = [ "Ctrl L" ];
                SwitchToMode = "Normal";
              };
            }
          ];
        }

        # resize mode
        {
          shared_except = {
            _args = [
              "resize"
              "locked"
            ];
            _children = [
              {
                bind = {
                  _args = [ "Ctrl R" ];
                  SwitchToMode = "Resize";
                };
              }
            ];
          };
        }
        {
          resize._children = [
            {
              bind = {
                _args = [ "Ctrl R" ];
                SwitchToMode = "Normal";
              };
            }
            {
              bind = {
                _args = [
                  "h"
                  "Left"
                ];
                Resize = "Increase Left";
              };
            }
            {
              bind = {
                _args = [
                  "l"
                  "Right"
                ];
                Resize = "Increase Right";
              };
            }
            {
              bind = {
                _args = [
                  "j"
                  "Down"
                ];
                Resize = "Increase Down";
              };
            }
            {
              bind = {
                _args = [
                  "k"
                  "Up"
                ];
                Resize = "Increase Up";
              };
            }
          ];
        }

        # pane mode (not done)
        {
          shared_except = {
            _args = [
              "pane"
              "locked"
            ];
            _children = [
              {
                bind = {
                  _args = [ "Ctrl P" ];
                  SwitchToMode = "Pane";
                };
              }
            ];
          };
        }
        {
          pane._children = [
            {
              bind = {
                _args = [ "Ctrl P" ];
                SwitchToMode = "Normal";
              };
            }
            {
              bind = {
                _args = [
                  "h"
                  "Left"
                ];
                MoveFocus = "Left";
              };
            }
            {
              bind = {
                _args = [
                  "l"
                  "Right"
                ];
                MoveFocus = "Right";
              };
            }
            {
              bind = {
                _args = [
                  "j"
                  "Down"
                ];
                MoveFocus = "Down";
              };
            }
            {
              bind = {
                _args = [
                  "k"
                  "Up"
                ];
                MoveFocus = "Up";
              };
            }
            {
              bind = {
                _args = [ "p" ];
                SwitchFocus = { };
              };
            }
            {
              bind = {
                _args = [ "p" ];
                _children = [
                  { NewPane = { }; }
                  { SwitchToMode = "Normal"; }
                ];
              };
            }
            {
              bind = {
                _args = [ "f" ];
                _children = [
                  { ToggleFocusFullscreen = { }; }
                  { SwitchToMode = "Normal"; }
                ];
              };
            }
          ];
        }

        # tab mode
        {
          shared_except = {
            _args = [
              "tab"
              "locked"
            ];
            _children = [
              {
                bind = {
                  _args = [ "Ctrl T" ];
                  SwitchToMode = "Tab";
                };
              }
            ];
          };
        }
        {
          tab._children = [
            {
              bind = {
                _args = [ "r" ];
                _children = [
                  { SwitchToMode = "RenameTab"; }
                  { TabNameInput = { }; }
                ];
              };
            }
            {
              bind = {
                _args = [ "Shift h" ];
                MoveTab = "Left";
              };
            }
            {
              bind = {
                _args = [ "Shift l" ];
                MoveTab = "Right";
              };
            }
            {
              bind = {
                _args = [ "Ctrl T" ];
                SwitchToMode = "Normal";
              };
            }
            {
              bind = {
                _args = [ "n" ];
                _children = [
                  { NewTab = { }; }
                  { SwitchToMode = "Normal"; }
                ];
              };
            }
            {
              bind = {
                _args = [ "x" ];
                _children = [
                  { CloseTab = { }; }
                  { SwitchToMode = "Normal"; }
                ];
              };
            }
            {
              bind = {
                _args = [ "Tab" ];
                ToggleTab = { };
              };
            }
          ];
        }
        {
          renametab._children = [
            {
              bind = {
                _args = [
                  "Enter"
                  "Esc"
                ];
                SwitchToMode = "Normal";
              };
            }
            {
              bind = {
                _args = [ "Ctrl z" ];
                _children = [
                  { UndoRenameTab = { }; }
                  { SwitchToMode = "Normal"; }
                ];
              };
            }
          ];
        }

        # scroll mode (includes search)
        {
          shared_except = {
            _args = [
              "scroll"
              "locked"
            ];
            _children = [
              {
                bind = {
                  _args = [ "Ctrl S" ];
                  SwitchToMode = "Scroll";
                };
              }
            ];
          };
        }
        {
          scroll._children = [
            {
              bind = {
                _args = [ "Ctrl S" ];
                SwitchToMode = "Normal";
              };
            }
            {
              bind = {
                _args = [ "e" ];
                _children = [
                  { ScrollToBottom = { }; }
                  { SwitchToMode = "Normal"; }
                ];
              };
            }
            {
              bind = {
                _args = [ "s" ];
                _children = [
                  { SwitchToMode = "EnterSearch"; }
                  { SearchInput = 0; }
                ];
              };
            }
            {
              bind = {
                _args = [ "Ctrl c" ];
                _children = [
                  { ScrollToBottom = { }; }
                  { SwitchToMode = "Normal"; }
                ];
              };
            }
            {
              bind = {
                _args = [
                  "j"
                  "Down"
                ];
                ScrollDown = { };
              };
            }
            {
              bind = {
                _args = [
                  "k"
                  "Up"
                ];
                ScrollUp = { };
              };
            }
            {
              bind = {
                _args = [
                  "Ctrl f"
                  "PageDown"
                  "Right"
                  "l"
                ];
                PageScrollDown = { };
              };
            }
            {
              bind = {
                _args = [
                  "Ctrl b"
                  "PageUp"
                  "Left"
                  "h"
                ];
                PageScrollUp = { };
              };
            }
            {
              bind = {
                _args = [ "d" ];
                HalfPageScrollDown = { };
              };
            }
            {
              bind = {
                _args = [ "u" ];
                HalfPageScrollUp = { };
              };
            }
          ];
        }
        # uncomment this and adjust key if using copy_on_select=false
        # {bind = {_args = ["Alt c"]; Copy = {};};}
        {
          search._children = [
            {
              bind = {
                _args = [ "Ctrl s" ];
                SwitchToMode = "Normal";
              };
            }
            {
              bind = {
                _args = [ "Ctrl c" ];
                _children = [
                  { ScrollToBottom = { }; }
                  { SwitchToMode = "Normal"; }
                ];
              };
            }
            {
              bind = {
                _args = [
                  "j"
                  "Down"
                ];
                ScrollDown = { };
              };
            }
            {
              bind = {
                _args = [
                  "k"
                  "Up"
                ];
                ScrollUp = { };
              };
            }
            {
              bind = {
                _args = [
                  "Ctrl f"
                  "PageDown"
                  "Right"
                  "l"
                ];
                PageScrollDown = { };
              };
            }
            {
              bind = {
                _args = [
                  "Ctrl b"
                  "PageUp"
                  "Left"
                  "h"
                ];
                PageScrollUp = { };
              };
            }
            {
              bind = {
                _args = [ "d" ];
                HalfPageScrollDown = { };
              };
            }
            {
              bind = {
                _args = [ "u" ];
                HalfPageScrollUp = { };
              };
            }
            {
              bind = {
                _args = [ "n" ];
                Search = "down";
              };
            }
            {
              bind = {
                _args = [ "p" ];
                Search = "up";
              };
            }
            {
              bind = {
                _args = [ "c" ];
                SearchToggleOption = "CaseSensitivity";
              };
            }
            {
              bind = {
                _args = [ "w" ];
                SearchToggleOption = "Wrap";
              };
            }
            {
              bind = {
                _args = [ "o" ];
                SearchToggleOption = "WholeWord";
              };
            }
          ];
        }
        {
          entersearch._children = [
            {
              bind = {
                _args = [
                  "Ctrl c"
                  "Esc"
                ];
                SwitchToMode = "Scroll";
              };
            }
            {
              bind = {
                _args = [ "Enter" ];
                SwitchToMode = "Search";
              };
            }
          ];
        }

        # session
        {
          shared_except = {
            _args = [
              "session"
              "locked"
            ];
            _children = [
              {
                bind = {
                  _args = [ "Ctrl Y" ];
                  SwitchToMode = "Session";
                };
              }
            ];
          };
        }
        {
          session = {
            _children = [
              {
                bind = {
                  _args = [ "Ctrl Y" ];
                  SwitchToMode = "Normal";
                };
              }
              {
                bind = {
                  _args = [ "Ctrl s" ];
                  SwitchToMode = "Scroll";
                };
              }
              {
                bind = {
                  _args = [ "d" ];
                  Detach = { };
                };
              }
              {
                bind = {
                  _args = [ "m" ];
                  _children = [
                    {
                      LaunchOrFocusPlugin = {
                        _args = [ "session-manager" ];
                        _children = [
                          { floating = true; }
                          { move_to_focused_tab = true; }
                        ];
                      };
                    }
                    { SwitchToMode = "Normal"; }
                  ];
                };
              }
            ];
          };
        }

      ];
    };
  };
}
