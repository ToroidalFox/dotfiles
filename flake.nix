{
  description = "Personal mono flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    mitos = {
      url = "github:mitos-editor/mitos";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      nix-darwin,
      ...
    }@inputs:
    let
      username = "toroidalfox";
      arches = [
        "x86_64"
        "aarch64"
      ];
      presets = {
        min = {
          development = false;
          desktop = false;
          topbar = false;
        };
        dev = {
          development = true;
          desktop = false;
          topbar = false;
        };
        full = {
          development = true;
          desktop = true;
          topbar = false;
        };
        full-topbar = {
          development = true;
          desktop = true;
          topbar = true;
        };
      };

      mkLinuxHome =
        { system, preset }:
        let
          isLinux = true;
          isDarwin = false;
          topbar = preset.topbar;
        in
        home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
            overlays = [ (import inputs.rust-overlay) ];
          };
          extraSpecialArgs = {
            inherit
              inputs
              username
              isLinux
              isDarwin
              topbar
              ;
          };
          modules = [
            ./modules/common.nix
            ./modules/linux.nix
          ]
          ++ nixpkgs.lib.optionals preset.development [
            ./modules/development.nix
          ]
          ++ nixpkgs.lib.optionals preset.desktop [
            ./modules/desktop.nix
            inputs.nix-flatpak.homeManagerModules.nix-flatpak
            ./modules/desktop-linux.nix
            inputs.plasma-manager.homeModules.plasma-manager
            ./modules/plasma.nix
          ];
        };

      /*
        mkDarwin = { profileName, profile }:
          nix-darwin.lib.darwinSystem {
            system = "aarch64-darwin";
            specialArgs = {
              inherit inputs username profile;
            };
            modules = [
              ./modules/darwin/default.nix
              home-manager.darwinModules.home-manager
              {
                home-manager = {
                  useGlobalPkgs = true;
                  useUserPackages = true;
                  extraSpecialArgs = {
                    inherit inputs username;
                    isLinux = false;
                    isDarwin = true;
                    profiles = profile;
                  };
                  users.${username}.imports = [
                    ./modules/home/common.nix
                    ./modules/home/development.nix
                    ./modules/home/desktop.nix
                    ./modules/home/darwin.nix
                    # add more modules here too
                  ];
                };
              }
            ];
          };
      */
    in
    {
      homeConfigurations = nixpkgs.lib.listToAttrs (
        nixpkgs.lib.concatMap (
          arch:
          nixpkgs.lib.mapAttrsToList (configName: preset: {
            name = "linux-${arch}-${configName}";
            value = mkLinuxHome {
              system = "${arch}-linux";
              inherit preset;
            };
          }) presets
        ) arches
      );
      /*
        darwinConfigurations = {
        };
      */
    };
}
