{ pkgs, ... }:

{
  home.sessionPath = ["/usr/lib64/qt6/bin"];
  # xdg.configFile."plasma-workspace/env/10-plasma-manager-qdbus-hack.sh" = {
  #   executable = true;
  #   text = ''
  #     export PATH="/usr/lib64/qt6/bin:$HOME/.local/bin:$PATH"
  #   '';
  # };
  home.packages = [ pkgs.kdePackages.qttools ];
  programs.plasma = {
    enable = true;

    input.keyboard = {
      repeatDelay = 300;
      repeatRate = 40;
    };

    shortcuts = {
      plasmashell = {
        "show-on-mouse-pos" = "Meta+Ctrl+Shift+V";
      };
      kwin = {
        "view_actual_size" = "Meta+0";
        "view_zoom_in" = ["Meta++" "Meta+="];
        "view_zoom_out" = "Meta+-";
        
        "Window Close" = "Alt+F4";
        "Kill Window" = "Meta+Ctrl+Esc";
        "Overview" = "Meta+Tab";
        "Switch One Desktop Down" = ["Meta+Ctrl+J" "Meta+Ctrl+Down"];
        "Switch One Desktop Up" = ["Meta+Ctrl+K" "Meta+Ctrl+Up"];
        "Activate Window Demanding Attention" = "Meta+Ctrl+A";

        "karousel-window-toggle-floating" = "Meta+Space";
        "karousel-cycle-preset-widths" = "Meta+R";
        "karousel-cycle-preset-widths-reverse" = "Meta+Shift+R";
        # karousel focus
        "karousel-focus-left" = ["Meta+H" "Meta+Left"];
        "karousel-focus-down" = ["Meta+J" "Meta+Down"];
        "karousel-focus-up" = ["Meta+K" "Meta+Up"];
        "karousel-focus-right" = ["Meta+L" "Meta+Right"];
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
        "karousel-window-move-left" = ["Meta+Shift+H" "Meta+Shift+Left"];
        "karousel-window-move-down" = ["Meta+Shift+J" "Meta+Shift+Down"];
        "karousel-window-move-up" = ["Meta+Shift+K" "Meta+Shift+Up"];
        "karousel-window-move-right" = ["Meta+Shift+L" "Meta+Shift+Right"];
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
      };
      "services/Alacritty.desktop"._launch = "Meta+N";
    };

    workspace = {
      
    };

    kwin = {
      edgeBarrier = 50;
      cornerBarrier = true;
    };

    kscreenlocker = {
      autoLock = false;
      timeout = 60;
      passwordRequiredDelay = 10;
      appearance = {
        wallpaper = null;
        wallpaperPictureOfTheDay.provider = "apod";
      };
    };

    panels = [
      {
        location = "bottom";
        lengthMode = "fill";
        height = 38;
        floating = false;
        alignment = "center";
        opacity = "translucent";
        hiding = "none";
        widgets = [
          {
            kickoff = {
              
            };
          }
          {
            systemMonitor = {
              displayStyle = "org.kde.ksysguard.barchart";
              sensors = [
                { name = "cpu/all/usage"; color = "255,255,255"; label = "CPU"; }
                { name = "memory/physical/usedPercent"; color = "255,255,255"; label = "RAM"; }
                { name = "gpu/all/usage"; color = "255,255,255"; label = "GPU"; }
              ];
            };
          }
          { panelSpacer = {}; }
          {
            iconTasks= {
              behavior = {
                sortingMethod = "byHorizontalPosition";
              };
              launchers = [
              ];
            };
          }
          { panelSpacer = {}; }
          {
            systemTray.items = {
              shown = null;
              # shown = [

              # ];
              hidden = null;
              # hidden = [
                
              # ];
            };
          }
          {
            digitalClock = {
              time.format = "24h";
            };
          }
        ];
      }
    ];

    window-rules = [
      
    ];

    powerdevil = {
      AC = {
        dimDisplay.enable = true;
        dimDisplay.idleTimeout = 3600; # 1hr
        turnOffDisplay.idleTimeout = "never";
        inhibitLidActionWhenExternalMonitorConnected = true;
        powerButtonAction = "showLogoutScreen";
      };
      battery = {
        
      };
      lowBattery = {
        
      };
    };
  };
}
