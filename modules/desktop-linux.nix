{ config, pkgs, ... }:

let
  rcloneRemote = "gdrive";
  rcloneConfig = "${config.xdg.configHome}/rclone/rclone.conf";
  rcloneMountDir = "${config.home.homeDirectory}/GoogleDrive";
in
{
  home.packages = [
    pkgs.rclone
    pkgs.pumpkin
  ];

  services.flatpak = {
    enable = true;

    packages = [
      "md.obsidian.Obsidian"
      "com.vysp3r.ProtonPlus"
      "com.protonvpn.www"
      # "org.tenacityaudio.Tenacity"
      "org.prismlauncher.PrismLauncher"
    ];
  };

  programs.alacritty.settings.font.size = 11.0;

  systemd.user.services.rclone-gdrive-mount = {
    Unit = {
      Description = "Mount Google Drive at ~/GoogleDrive";
    };
    Service = {
      Type = "notify";
      ExecStartPre = "/usr/bin/mkdir -p ${rcloneMountDir}";
      ExecStart = ''
        ${pkgs.rclone}/bin/rclone --config ${rcloneConfig} mount ${rcloneRemote}: ${rcloneMountDir} \
          --vfs-cache-mode full \
          --vfs-cache-max-size 10G \
          --vfs-cache-max-age 24h \
          --dir-cache-time 72h \
          --vfs-read-chunk-size 32M \
          --vfs-read-chunk-size-limit 1G \
          --buffer-size 32M
      '';
      Environment = [
        "PATH=/usr/bin:/bin"
      ];
      TimeoutStopSec = 30;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
