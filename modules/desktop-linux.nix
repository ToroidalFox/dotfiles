{ pkgs, ... }:

{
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
}
