{
  description = "Igor's flake for system configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    flake-utils.url = "github:numtide/flake-utils";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    catppuccin.url = "github:catppuccin/nix";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    darwin = {
      url = "github:lnl7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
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

    homebrew-katamaran = {
      url = "github:nklmilojevic/homebrew-katamaran";
      flake = false;
    };

    sofka = {
      url = "github:nklmilojevic/sofka";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    enklava = {
      url = "github:nklmilojevic/enklava";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      inputs.home-manager.follows = "home-manager";
    };

    sefko = {
      url = "github:nklmilojevic/sefko";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    # Keep thurm's own nixpkgs pin so it matches thurm.cachix.org binary cache.
    thurm.url = "github:nklmilojevic/thurm";

    ddev = {
      url = "github:ddev/ddev";
      flake = false;
    };

    hetzner_k3s = {
      url = "github:vitobotta/homebrew-tap";
      flake = false;
    };

    omp = {
      url = "github:can1357/homebrew-tap";
      flake = false;
    };

    leaf = {
      url = "github:DeepanshuMishraa/homebrew-tap";
      flake = false;
    };

    sap = {
      url = "github:rtzll/homebrew-tap";
      flake = false;
    };

    homebrew-bundle = {
      url = "github:homebrew/homebrew-bundle";
      flake = false;
    };

    krewfile = {
      url = "github:brumhard/krewfile";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    talhelper = {
      url = "github:budimanjojo/talhelper";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    talosctl = {
      url = "github:nklmilojevic/talosctl-flake";
    };

    claude-code = {
      url = "github:sadjow/claude-code-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    flake-utils,
    home-manager,
    darwin,
    nix-homebrew,
    krewfile,
    talhelper,
    catppuccin,
    talosctl,
    claude-code,
    sofka,
    ...
  } @ inputs: let
    sharedOverlays = [
      talosctl.overlays.default
      claude-code.overlays.default
      sofka.overlays.default
      (final: _prev: {
        stable = import inputs.nixpkgs-stable {
          system = final.stdenv.hostPlatform.system;
          config.allowUnfree = true;
        };
      })
      (final: prev: {
        talhelper = talhelper.packages.${prev.stdenv.hostPlatform.system}.default;
      })
      (final: _prev: {
        omlx = final.callPackage ./pkgs/omlx.nix {};
        browse = final.callPackage ./pkgs/browse.nix {};
        caddy-cloudflare = final.callPackage ./pkgs/caddy-cloudflare.nix {};
      })
      (import ./modules/shared/overlays/llm.nix)
      (import ./modules/shared/overlays/hadolint.nix)
    ];
    supportedSystems = ["x86_64-linux" "aarch64-linux" "aarch64-darwin"];
  in
    flake-utils.lib.eachSystem supportedSystems (system: let
      pkgs = import nixpkgs {
        inherit system;
        overlays = sharedOverlays;
        config.allowUnfree = true;
      };
    in {
      devShells.default = pkgs.mkShell {
        packages = with pkgs; [
          nixpkgs-fmt
          nil
          talhelper
        ];
      };
    })
    // {
      lib = {
        inherit sharedOverlays;
      };

      homeConfigurations.linux = home-manager.lib.homeManagerConfiguration {
        pkgs = import nixpkgs {
          system = "x86_64-linux";
          overlays = sharedOverlays;
          config.allowUnfree = true;
        };
        modules = [
          ./hosts/linux
          catppuccin.homeModules.catppuccin
        ];
        extraSpecialArgs = {inherit inputs;};
      };

      darwinConfigurations.Mikoshi = darwin.lib.darwinSystem {
        system = "aarch64-darwin";
        pkgs = import nixpkgs {
          system = "aarch64-darwin";
          overlays = sharedOverlays;
          config.allowUnfree = true;
        };
        modules = [
          home-manager.darwinModules.home-manager
          nix-homebrew.darwinModules.nix-homebrew
          ./hosts/mikoshi
        ];
        specialArgs = {inherit inputs;};
      };
    };
}
