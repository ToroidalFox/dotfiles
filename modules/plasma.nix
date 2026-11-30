{ pkgs, ... }:

{
  programs.plasma = {
    enable = true;

    input.keyboard = {
      repeatDelay = 200;
      repeatRate = 50;
    };

    shortcuts = {
      
    };

    workspace = {
      
    };

    panels = [
      {
        location = "bottom";
        height = 34;
        floating = false;
        hiding = "none";
        widgets = [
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
        
      };
      battery = {
        
      };
      lowBattery = {
        
      };
    };
  };
}
