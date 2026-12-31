{ config, lib, pkgs, topbar, ... }:

let
  link-farm =
    path:
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/link-farm/${path}";
in
{
  xdg.configFile."plasma-workspace/env/10-plasma-manager-qdbus-hack.sh" = {
    executable = true;
    text = ''
      export PATH="/usr/lib64/qt6/bin:$HOME/.local/bin:$PATH"
    '';
  };
  home.file.".local/share/kwin".source = link-farm "kwin-modules/.local/share/kwin";

  # plasma-manager's autostart script can run before plasmashell exposes
  # evaluateScript, deleting the panel config and leaving the default panel.
  xdg.autostart.entries = lib.mkForce [
    (pkgs.writeText "plasma-manager-autostart.desktop" ''
      [Desktop Entry]
      Type=Application
      Name=Plasma Manager theme application
      Exec=${pkgs.writeShellScript "plasma-manager-autostart" ''
        for _ in $(seq 1 300); do
          if qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "1" >/dev/null 2>&1; then
            exec "$HOME/.local/share/plasma-manager/run_all.sh"
          fi
          sleep 0.2
        done
        echo "plasmashell did not become ready; skipping plasma-manager startup scripts" >&2
      ''}
      X-KDE-autostart-condition=ksmserver
    '')
  ];

  # home.packages = [ pkgs.kdePackages.qttools ];
  programs.plasma = {
    enable = true;

    input.keyboard = {
      repeatDelay = 300;
      repeatRate = 40;
    };

    # reference: ~/.config/kglobalshortcutsrc
    shortcuts = {
      plasmashell = {
        "show-on-mouse-pos" = "Meta+Ctrl+Shift+V";
        "manage activities" = "none";
      };
      ksmserver = {
        "Lock Session" = "none";
      };
      kwin = {
        "view_actual_size" = "Meta+0";
        "view_zoom_in" = [
          "Meta++"
          "Meta+="
        ];
        "view_zoom_out" = "Meta+-";

        "Window Close" = [
          "Alt+F4"
          "Ctrl+Q"
        ];
        "Kill Window" = "Meta+Ctrl+Esc";
        "Overview" = "Meta+Tab";
        "Walk Through Windows" = "Alt+Tab";
        "Switch One Desktop Down" = [
          "Meta+Ctrl+J"
          "Meta+Ctrl+Down"
        ];
        "Switch One Desktop Up" = [
          "Meta+Ctrl+K"
          "Meta+Ctrl+Up"
        ];
        "Activate Window Demanding Attention" = "Meta+Ctrl+A";

        "karousel-window-toggle-floating" = "Meta+Space";
        "karousel-grid-scroll-focused" = "Meta+Z";
        "karousel-cycle-preset-widths" = "Meta+R";
        "karousel-cycle-preset-widths-reverse" = "Meta+Shift+R";
        # karousel focus
        "karousel-focus-left" = [
          "Meta+H"
          "Meta+Left"
        ];
        "karousel-focus-down" = [
          "Meta+J"
          "Meta+Down"
        ];
        "karousel-focus-up" = [
          "Meta+K"
          "Meta+Up"
        ];
        "karousel-focus-right" = [
          "Meta+L"
          "Meta+Right"
        ];
        "karousel-focus-start" = "Meta+Home";
        "karousel-focus-end" = "Meta+End";
        "karousel-focus-1" = "Meta+1";
        "karousel-focus-2" = "Meta+2";
        "karousel-focus-3" = "Meta+3";
        "karousel-focus-4" = "Meta+4";
        "karousel-focus-5" = "Meta+5";
        "karousel-focus-6" = "Meta+6";
        "karousel-focus-7" = "Meta+7";
        "karousel-focus-8" = "Meta+8";
        "karousel-focus-9" = "Meta+9";
        # karousel move
        "karousel-window-move-left" = [
          "Meta+Shift+H"
          "Meta+Shift+Left"
        ];
        "karousel-window-move-down" = [
          "Meta+Shift+J"
          "Meta+Shift+Down"
        ];
        "karousel-window-move-up" = [
          "Meta+Shift+K"
          "Meta+Shift+Up"
        ];
        "karousel-window-move-right" = [
          "Meta+Shift+L"
          "Meta+Shift+Right"
        ];
      };
      mediacontrol = {
        "pausemedia" = "Media Pause";
        "previousmedia" = "Media Previous";
        "nextmedia" = "Media Next";
      };
      kmix = {
        "decrease_volume" = "Volume Down";
        "decrease_volume_small" = "Shift+Volume Down";
        "increase_volume" = "Volume Up";
        "increase_volume_small" = "Shift+Volume Up";
        "mute" = "Volume Mute";
      };
      org_kde_powerdevil = {
        "Decrease Screen Brightness" = "Monitor Brightness Down";
        "Decrease Screen Brightness Small" = "Shift+Monitor Brightness Down";
        "Increase Screen Brightness" = "Monitor Brightness Up";
        "Increase Screen Brightness Small" = "Shift+Monitor Brightness Up";
        "Decrease Keyboard Brightness" = "Keyboard Brightness Down";
        "Increase Keyboard Brightness" = "Keyboard Brightness Up";
        "PowerOff" = "Power Off";
        "Sleep" = "Sleep";
        "powerProfile" = "Battery";
      };
      "services/systemsettings.desktop"._launch = "Tools";
      "services/org.kde.spectacle.desktop".RecordRegion = "none";
      "services/org.mozilla.firefox.desktop"._launch = "Meta+W";
      "services/org.kde.dolphin.desktop"._launch = "Meta+B";
      "services/org.kde.konsole.desktop".launch = "none";
      "services/org.kde.krunner.desktop"._launch = [
        "Search"
        "Alt+F2"
      ];
      "services/org.kde.kscreen.desktop".ShowOSD = "Display";
      "services/org.kde.plasma-systemmonitor.desktop"._launch = "none";
      "services/systemsettings.desktop".launch = [
        "Tools"
        "Meta+Shift+S"
      ];
      "services/Alacritty.desktop"._launch = "Meta+N";
    };

    workspace = {
      wallpaper = null;
      wallpaperPictureOfTheDay.provider = "simonstalenhag";
      wallpaperFillMode = "preserveAspectCrop";
    };

    # kscreenlocker has no fill-mode option in plasma-manager, set it directly.
    # 2 = preserveAspectCrop (Scaled and Cropped)
    configFile.kscreenlockerrc."Greeter/Wallpaper/org.kde.potd/General".FillMode = 2;

    kwin = {
      edgeBarrier = 50;
      cornerBarrier = true;
      effects = {
        translucency.enable = true;
        dimInactive.enable = true;
      };
    };

    configFile."kwinrc" = {
      # 9 = ElectricNone: disable the default top-left hot corner that opens Overview
      "Effect-overview" = {
        BorderActivate = 9;
      };
      "Effect-translucency" = {
        MoveResize = 80;
        Dialogs = 100;
        Inactive = 90;
        ComboboxPopups = 100;
        Menus = 100;
        DropdownMenus = 100;
        PopupMenus = 100;
        TornOffMenus = 100;
      };
      Plugins = {
        karouselEnabled = true;
        kwin4_effect_geometry_changeEnabled = true;
      };
      "Script-karousel" = {
        gapsInnerHorizontal = 4;
        gapsInnerVertical = 4;
        gapsOuterBottom = 4;
        gapsOuterLeft = 4;
        gapsOuterRight = 4;
        gapsOuterTop = 4;
        presetWidths = "60%, 92%, 100%, 46%";
        scrollingGrouped = true;
        scrollingLazy = false;
        windowRules = ''
          [
              {
                  "class": "org\\.mozilla\\.firefox",
                  "caption": "Picture-in-Picture",
                  "tile": false
              },
              {
                  "class": "(org\\.kde\\.)?plasmashell",
                  "tile": false
              },
              {
                  "class": "(org\\.kde\\.)?polkit-kde-authentication-agent-1",
                  "tile": false
              },
              {
                  "class": "(org\\.kde\\.)?kded6",
                  "tile": false
              },
              {
                  "class": "(org\\.kde\\.)?kcalc",
                  "tile": false
              },
              {
                  "class": "(org\\.kde\\.)?kfind",
                  "tile": true
              },
              {
                  "class": "(org\\.kde\\.)?kruler",
                  "tile": false
              },
              {
                  "class": "(org\\.kde\\.)?krunner",
                  "tile": false
              },
              {
                  "class": "(org\\.kde\\.)?yakuake",
                  "tile": false
              },
              {
                  "class": "wl-copy|wl-paste",
                  "caption": "wl-clipboard",
                  "tile": false
              },
              {
                  "class": "steam",
                  "caption": "Steam Big Picture Mode",
                  "tile": false
              },
              {
                  "class": "zoom",
                  "caption": "Zoom Cloud Meetings|zoom|zoom <2>",
                  "tile": false
              },
              {
                  "class": "jetbrains-.*",
                  "caption": "splash",
                  "tile": false
              },
              {
                  "class": "jetbrains-.*",
                  "caption": "Unstash Changes|Paths Affected by stash@.*",
                  "tile": true
              }
          ]
        '';
      };
    };

    kscreenlocker = {
      autoLock = false;
      timeout = 60;
      passwordRequiredDelay = 10;
      appearance = {
        wallpaper = null;
        wallpaperPictureOfTheDay.provider = "bing";
      };
    };

    panels = [
      {
        location = if topbar then "top" else "bottom";
        lengthMode = "fill";
        height = if topbar then 37 else 38;
        floating = false;
        alignment = "center";
        opacity = "translucent";
        hiding = "none";
        # look into /usr/share/plasma/plasmoids for widget names
        # for widget configs, https://github.com/nix-community/plasma-manager/blob/trunk/modules/widgets or ~/.config/plasma-org.kde.plasma.desktop-appletsrc
        widgets =
          [
            {
              kickoff = {

              };
            }
            {
              systemMonitor = {
                displayStyle = "org.kde.ksysguard.barchart";
                sensors = [
                  {
                    name = "cpu/all/usage";
                    color = "191,72,72";
                    label = "CPU";
                  }
                  {
                    name = "memory/physical/usedPercent";
                    color = "72,191,72";
                    label = "RAM";
                  }
                  {
                    name = "gpu/all/usage";
                    color = "72,72,191";
                    label = "GPU";
                  }
                ];
                settings = {
                  Appearance.updateRateLimit = 1000;
                };
              };
            }
          ]
          # topbar keeps the task manager left-aligned right next to the monitor
          ++ (
            if topbar then
              [
                {
                  iconTasks = {
                    behavior = {
                      grouping.method = "none";
                      sortingMethod = "byHorizontalPosition";
                    };
                    launchers = [
                    ];
                  };
                }
                { panelSpacer = { }; }
              ]
            else
              [
                { panelSpacer = { }; }
                {
                  iconTasks = {
                    behavior = {
                      grouping.method = "none";
                      sortingMethod = "byHorizontalPosition";
                    };
                    launchers = [
                    ];
                  };
                }
                { panelSpacer = { }; }
              ]
          )
          ++ [
            {
              systemTray.items = {
                shown = [
                  "org.kde.plasma.volume"
                  "org.kde.plasma.networkmanagement"
                  "org.kde.plasma.bluetooth"
                  "org.kde.plasma.notifications"
                  "org.kde.plasma.keyboardindicator"
                  "org.kde.kdeconnect"

                  # StatusNotifier apps
                  "steam"
                  "KeePassXC"
                  "overgrive"
                ];
                hidden = [
                  "org.kde.plasma.dwellclicker"
                  "org.kde.plasma.vault"
                  "org.kde.plasma.keyboardlayout"
                  "org.kde.plasma.mediacontroller"
                  "org.kde.plasma.manage-inputmethod"
                  "org.kde.plasma.clipboard"

                  # StatusNotifier apps
                  "Sunshine"
                ];
                extra = [
                  # buggy mess workaround for shown&extra
                  "org.kde.plasma.volume"
                  "org.kde.plasma.networkmanagement"
                  "org.kde.plasma.bluetooth"
                  "org.kde.plasma.mediacontroller"
                  "org.kde.plasma.notifications"
                  "org.kde.plasma.manage-inputmethod"
                  "org.kde.plasma.keyboardindicator"
                  "org.kde.kdeconnect"

                  # extra
                  "org.kde.plasma.clipboard"
                  "org.kde.plasma.battery"
                  "org.kde.plasma.cameraindicator"
                  "org.kde.plasma.printmanager"
                  "org.kde.plasma.brightness"
                  "org.kde.plasma.devicenotifier"
                  "org.kde.plasma.kscreen"
                ];
                configs = {
                  battery.showPercentage = true;
                };
              };
            }
            {
              digitalClock = {
                time.format = "24h";
                date.format = "isoDate";
              };
            }
          ];
      }
    ];

    window-rules = [
      {
        description = "Firefox Picture-in-Picture AoT";
        match = {
          window-class = {
            value = "firefox org.mozilla.firefox";
            type = "exact";
            match-whole = true;
          };
          title = {
            value = "Picture-in-Picture";
            type = "exact";
          };
        };
        apply = {
          above = {
            value = true;
            apply = "initially";
          };
        };
      }
    ];

    powerdevil = {
      AC = {
        autoSuspend.action = "nothing";
        whenLaptopLidClosed = "sleep";
        dimDisplay.enable = true;
        dimDisplay.idleTimeout = 1800; # 30min
        turnOffDisplay.idleTimeout = 7200; # 2hr
        inhibitLidActionWhenExternalMonitorConnected = true;
        powerButtonAction = "showLogoutScreen";
      };
      battery = {
        autoSuspend.action = "nothing";
        whenLaptopLidClosed = "sleep";
      };
      lowBattery = {

      };
    };
  };
}
