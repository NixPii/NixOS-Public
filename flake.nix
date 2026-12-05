{
  description = "NixPii-s NixOS Flake";

  inputs = {
    # Core System packages
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";

    # Stable Packages
    nixpkgs-stable.url = "github:nixos/nixpkgs?ref=nixos-26.11";

    # Older NixPkgs
    nixpkgs-old.url = "github:nixos/nixpkgs?ref=nixos-unstable";

    # User Environment & Dots
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Neovim development & Styling
    nvf = {
      url = "github:notashelf/nvf";
    };

    # Noctalia Shell
    noctalia = {
      url = "github:noctalia-dev/noctalia-shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Spotify Customization
    spicetify-nix = {
      url = "github:Gerg-L/spicetify-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # catppuccin
    catppuccin.url = "github:catppuccin/nix";

    # Steam Customization
    millennium = {
      url = "github:SteamClientHomebrew/Millennium?dir=packages/nix"; # Wiki
    };

    #  Piper-Git and Libratbag-Git (Own repo)
    ratbag-git = {
      url = "git+https://codeberg.org/NixPii/piper-git-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    private = {
      url = "path:./private";
      flake = false;
    };

    modules = {
      url = "path:./modules";
      flake = false;
    };

    extra-usrcfg = {
      url = "path:./extra";
      flake = false;
    };

    # Todo: Redo the whole VR workflow, so the user does not compile the whole VR stack, for no reason
    nixpkgs-xr.url = "github:nix-community/nixpkgs-xr";
  };

  outputs = inputs @ {
    self,
    nixpkgs,
    nixpkgs-stable,
    nixpkgs-old,
    home-manager,
    nvf,
    catppuccin,
    ratbag-git,
    private,
    modules,
    nixpkgs-xr,
    ...
  }: let
    system = "x86_64-linux";
    nixpkgs-stable = inputs.nixpkgs-stable.legacyPackages.${system};
    nixpkgs-old = inputs.nixpkgs-old.legacyPackages.${system};
  in {
    nixosConfigurations.nixie = nixpkgs.lib.nixosSystem {
      #system = "x86_64-linux";
      inherit system;

      specialArgs = {
        inherit inputs;
        inherit nixpkgs-stable;
        inherit nixpkgs-old;
      };

      modules = [
        ./configuration.nix

        catppuccin.nixosModules.catppuccin
        home-manager.nixosModules.home-manager
        nvf.nixosModules.default
        nixpkgs-xr.nixosModules.nixpkgs-xr

        {
          # Inlined home-manager config
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            users.nixpii = {
              imports = [
                ./home.nix
                catppuccin.homeModules.catppuccin
              ];
            };
            extraSpecialArgs = {inherit inputs;};
            backupFileExtension = "bak";
          };
        }
      ];
    };
  };
}
