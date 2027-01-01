{
  inputs,
  lib,
  ...
}: let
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
        ../../modules/shared/programs/rex
        ../../modules/darwin/programs/browse
        ../../modules/darwin/programs/caddy
        ../../modules/darwin/programs/omlx
        ../../modules/darwin/programs/enklava
        ../../modules/darwin/programs/sap
        ../../modules/darwin/programs/sefko
        ../../modules/darwin/programs/thurm
      ];

      home = {
        enableNixpkgsReleaseCheck = false;
        packages = pkgs.callPackage ./packages.nix {};
        stateVersion = "25.05";
      };

      # Manage ~/.ssh/config so enklava automatically adds Include ~/.ssh/enclave.conf.
      programs.ssh = {
        enable = true;
        enableDefaultConfig = false;
      };

      # Headless/SSH sessions shouldn't block on `code -w`.
      programs.fish.interactiveShellInit = lib.mkAfter ''
        set -gx EDITOR nvim
      '';

      # Marked broken Oct 20, 2022 check later to remove this
      # https://github.com/nix-community/home-manager/issues/3344
      manual.manpages.enable = false;
      programs.man.generateCaches = false;
    };
  };
}
