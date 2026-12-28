{
  inputs = {
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nix-darwin = {
      url = "github:LnL7/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/master";
    };
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    neovim = {
      url = "github:marimo-KD/neovim-config";
    };
    emacs-overlay = {
      url = "github:nix-community/emacs-overlay";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    quadlet-nix = {
      url = "github:SEIAROTg/quadlet-nix";
    };
    nix-homebrew = {
      url = "github:zhaofengli/nix-homebrew";
    };
    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs-unstable,
      nixpkgs,
      nix-darwin,
      home-manager,
      ...
    }:
    let
      secrets = builtins.fromJSON (builtins.readFile "${self}/secrets/secrets.json");
      localOverlay = final: prev: {
      };
    in
    {
      nixosConfigurations = {
        monix = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = {
            inherit inputs secrets;
          };
          modules = [
            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.users.marimo = import ./home/linux.nix;
              nixpkgs.overlays = [
                inputs.emacs-overlay.overlay
              ];
            }
            ./hosts/monix
          ];
        };
        bmax = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = {
            inherit inputs secrets;
          };
          modules = [
            inputs.sops-nix.nixosModules.sops
            inputs.quadlet-nix.nixosModules.quadlet
            home-manager.nixosModules.home-manager
            { home-manager.extraSpecialArgs = { inherit secrets; }; }
            ./hosts/bmax
          ];
        };
      };
      darwinConfigurations = {
        malus = nix-darwin.lib.darwinSystem rec {
          system = "aarch64-darwin";
          specialArgs = {
            inherit inputs secrets;
          };
          modules = [
            home-manager.darwinModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.extraSpecialArgs = specialArgs;
              home-manager.users.marimo = import ./home/darwin.nix;
              nixpkgs.overlays = [
                inputs.emacs-overlay.overlay
                (final: prev: {
                  ghostscript = inputs.nixpkgs-unstable.legacyPackages.${prev.system}.ghostscript;
                  codex = inputs.nixpkgs-unstable.legacyPackages.${prev.system}.codex;
                  codex-acp = inputs.nixpkgs-unstable.legacyPackages.${prev.system}.codex;
                })
              ];
            }
            ./hosts/malus
          ];
        };
        caramel = nix-darwin.lib.darwinSystem rec {
          system = "aarch64-darwin";
          specialArgs = {
            inherit inputs secrets;
          };
          modules = [
            home-manager.darwinModules.home-manager
            inputs.nix-homebrew.darwinModules.nix-homebrew
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.extraSpecialArgs = specialArgs;
              home-manager.users.marimo = import ./home/darwin.nix;
              nix-homebrew = {
                enable = true;
                user = "marimo";
                taps = {
                  "homebrew/homebrew-core" = inputs.homebrew-core;
                  "homebrew/homebrew-cask" = inputs.homebrew-cask;
                };
                mutableTaps = false;
              };
              nixpkgs.overlays = [
                localOverlay
              ];
            }
            ./hosts/caramel
          ];
        };
      };
    };
}
