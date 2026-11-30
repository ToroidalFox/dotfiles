{ pkgs, ... }:

{
  programs.plasma = {
    enable = true;

    input.keyboard = {
      repeatDelay = 300;
      repeatRate = 40;
    };

    shortcuts = {
      kwin = {
        "Overview" = "Meta+Tab";
        "Switch One Desktop Down" = ["Meta+Ctrl+J" "Meta+Ctrl+Down"];
        "Switch One Desktop Up" = ["Meta+Ctrl+K" "Meta+Ctrl+Up"];


        "karousel-window-toggle-floating" = "Meta+Space";
        "karousel-cycle-preset-widths" = "Meta+R";
        "karousel-cycle-preset-widths-reverse" = "Meta+Shift+R";
        # karousel focus
        "karousel-focus-left" = "Meta+H";
        "karousel-focus-down" = "Meta+J";
        "karousel-focus-up" = "Meta+K";
        "karousel-focus-right" = "Meta+L";
        "karousel-focus-start" = "Meta+Home";
        "karousel-focus-End" = "Meta+End";
        "karousel-focus-1" = "Meta+1";
        "karousel-focus-2" = "Meta+2";
        "karousel-focus-3" = "Meta+3";
        "karousel-focus-4" = "Meta+4";
        "karousel-focus-5" = "Meta+5";
        "karousel-focus-6" = "Meta+6";
        "karousel-focus-7" = "Meta+7";
        "karousel-focus-8" = "Meta+8";
        "karousel-focus-9" = "Meta+9";
        "karousel-focus-10" = "Meta+0";
        # karousel move
        "karousel-window-move-left" = "Meta+Shift+H";
        "karousel-window-move-down" = "Meta+Shift+J";
        "karousel-window-move-up" = "Meta+Shift+K";
        "karousel-window-move-right" = "Meta+Shift+L";
      };
      "services/Alacritty.desktop"._launch = "Meta+N";
    };

    workspace = {
      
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
            panelSpacer = {};
          }
          {
            iconTasks= {
              behavior = {
                sortingMethod = "byHorizontalPosition";
              };
              launchers = [
              ];
            };
          }
          {
            panelSpacer = {};
          }
          {
            systemTray.items = {
              shown = [

              ];
              hidden = [
                
              ];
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
