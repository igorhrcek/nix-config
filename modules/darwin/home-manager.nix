{inputs, ...}: let
  user = "igor";
in {
  home-manager = {
    useGlobalPkgs = true;
    backupFileExtension = "backup";

    users.${user} = {pkgs, ...}: {
      imports = [
        inputs.krewfile.homeManagerModules.krewfile
        inputs.catppuccin.homeModules.catppuccin
        ../shared/home-manager.nix
        ./programs/1password-agent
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

      programs.krewfile = {
        enable = true;
        krewPackage = pkgs.krew;
        indexes = {
          default = "https://github.com/kubernetes-sigs/krew-index.git";
          netshoot = "https://github.com/nilic/kubectl-netshoot.git";
        };
        plugins = [
          "netshoot/netshoot"
          "browse-pvc"
          "cnpg"
          "df-pv"
          "ctx"
          "exec-as"
          "ns"
          "klock"
          "kluster-capacity"
          "konfig"
          "krew"
          "neat"
          "node-shell"
          "rook-ceph"
          "pv-migrate"
          "view-secret"
          "view-allocations"
          "view-cert"
          "view-utilization"
          "tree"
        ];
      };
    };
  };
}
