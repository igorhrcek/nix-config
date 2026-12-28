{
  description = "Igor's Netrunner (work MacBook Pro) flake wrapping the shared nix-config";

  inputs = {
    base.url = "path:../..";

    mailerlite = {
      url = "path:/Users/igor/.config/mailerlite/nix-config";
      inputs.nixpkgs.follows = "base/nixpkgs";
      inputs.nixpkgs-stable.follows = "base/nixpkgs-stable";
    };

    # Private repo: fetched with the GitHub token in ~/.config/nix/nix.conf.
    # No nixpkgs follows, so it builds with the Go its own lock was tested with.
    scotty.url = "github:mailerlite/scotty";
  };

  outputs = {
    base,
    mailerlite,
    scotty,
    ...
  }: let
    allInputs = base.inputs // {inherit mailerlite scotty;};
    overlays =
      base.lib.sharedOverlays
      ++ [
        # Replaces nixpkgs' unrelated scotty with the MailerLite SRE tool
        (_final: prev: {
          scotty = scotty.packages.${prev.stdenv.hostPlatform.system}.default;
        })
      ];
  in {
    darwinConfigurations.Netrunner = base.inputs.darwin.lib.darwinSystem {
      system = "aarch64-darwin";
      pkgs = import base.inputs.nixpkgs {
        system = "aarch64-darwin";
        inherit overlays;
        config.allowUnfree = true;
      };
      modules = [
        base.inputs.home-manager.darwinModules.home-manager
        base.inputs.nix-homebrew.darwinModules.nix-homebrew
        ./default.nix
      ];
      specialArgs = {inputs = allInputs;};
    };
  };
}
