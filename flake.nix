{
  description = "Igor's flake for system configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixpkgs-25.05-darwin";
    flake-utils.url = "github:numtide/flake-utils";
    catppuccin.url = "github:catppuccin/nix";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    darwin = {
      url = "github:lnl7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    mailerlite = {
      url = "path:/Users/igor/.config/mailerlite/nix-config";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nixpkgs-stable.follows = "nixpkgs-stable";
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

    sofka = {
      url = "github:nklmilojevic/sofka";
      inputs.nixpkgs.follows = "nixpkgs";
    };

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

    # Private repo: fetched with the GitHub token in ~/.config/nix/nix.conf.
    # No nixpkgs follows, so it builds with the Go its own lock was tested with.
    scotty.url = "github:mailerlite/scotty";
  };

  outputs = {
    self,
    nixpkgs,
    flake-utils,
    mailerlite,
    home-manager,
    darwin,
    nix-homebrew,
    krewfile,
    talhelper,
    catppuccin,
    talosctl,
    claude-code,
    sofka,
    scotty,
    ...
  } @ inputs: let
    overlays = [
      talosctl.overlays.default
      claude-code.overlays.default
      sofka.overlays.default
      # mailerlite modules (e.g. helm) expect pkgs.stable; mirror their overlay
      (final: _prev: {
        stable = import inputs.nixpkgs-stable {
          system = final.stdenv.hostPlatform.system;
          config.allowUnfree = true;
        };
      })
      (final: prev: {
        talhelper = talhelper.packages.${prev.stdenv.hostPlatform.system}.default;
      })
      # Replaces nixpkgs' unrelated scotty with the MailerLite SRE tool
      (final: prev: {
        scotty = scotty.packages.${prev.stdenv.hostPlatform.system}.default;
      })
      (import ./modules/shared/overlays/llm.nix)
      (import ./modules/shared/overlays/hadolint.nix)
    ];
    supportedSystems = ["x86_64-linux" "aarch64-linux" "aarch64-darwin"];
  in
    flake-utils.lib.eachSystem supportedSystems (system: let
      pkgs = import nixpkgs {
        inherit system overlays;
        config.allowUnfree = true;
      };
    in {
      packages = {
        inherit (pkgs);
      };

      devShells.default = pkgs.mkShell {
        packages = with pkgs; [
          nixpkgs-fmt
          nil
          talhelper
        ];
      };

      packages.homeConfigurations.linux = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [
          ./hosts/linux
          catppuccin.homeModules.catppuccin
        ];
        extraSpecialArgs = {inherit inputs;};
      };
    })
    // {
      darwinConfigurations.Netrunner = darwin.lib.darwinSystem {
        system = "aarch64-darwin";
        pkgs = import nixpkgs{
          system = "aarch64-darwin";
          inherit overlays;
          config.allowUnfree = true;
        };
        modules = [
          mailerlite.modules.darwin.defaults
          home-manager.darwinModules.home-manager
          ./hosts/darwin
          nix-homebrew.darwinModules.nix-homebrew
          {
	    nix.enable = false;
            mailerlite.team = "sre";
            # The updater defaults to ~/nix-config (the stale install template,
            # host IgorsMacBookPro, no fish) and switches the system to it.
            mailerlite.autoUpdate.userConfigPath = "/Users/igor/Projects/private/nix-config";
            nix-homebrew = {
              enable = true;
              user = "igor";
              taps = {
                "homebrew/homebrew-core" = inputs.homebrew-core;
                "homebrew/homebrew-cask" = inputs.homebrew-cask;
                "ddev/ddev" = inputs.ddev;
                "vitobotta/tap" = inputs.hetzner_k3s;
                "can1357/homebrew-tap" = inputs.omp;
                "deepanshumishraa/tap" = inputs.leaf;
              };
              mutableTaps = true;
            };
          }
        ];
        specialArgs = {inherit inputs;};
      };
    };
}
