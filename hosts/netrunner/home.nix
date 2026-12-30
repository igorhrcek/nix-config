{inputs, ...}: let
  user = "igor";
in {
  home-manager = {
    useGlobalPkgs = true;
    backupFileExtension = "backup";
    extraSpecialArgs = {inherit inputs;};

    users.${user} = {pkgs, ...}: {
      imports = [
        inputs.krewfile.homeManagerModules.krewfile
        inputs.catppuccin.homeModules.catppuccin
        ../../modules/shared/home-manager.nix
        ../../modules/shared/programs/krewfile.nix
        ../../modules/darwin/programs/1password-agent
        ../../modules/darwin/programs/sap
      ];

      home = {
        enableNixpkgsReleaseCheck = false;
        packages = pkgs.callPackage ./packages.nix {};
        stateVersion = "25.05";
      };

      # Marked broken Oct 20, 2022 check later to remove this
      # https://github.com/nix-community/home-manager/issues/3344
      manual.manpages.enable = false;
      programs.man.generateCaches = false;
    };
  };
}
