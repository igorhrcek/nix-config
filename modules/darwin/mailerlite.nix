{
  config,
  pkgs,
  inputs,
  ...
}: let
  user = "igor";
in {
  imports = [
    inputs.mailerlite.modules.darwin.defaults
  ];

  mailerlite = {
    team = "sre";
    # The updater defaults to ~/nix-config (the stale install template,
    # host IgorsMacBookPro, no fish) and switches the system to it.
    autoUpdate.userConfigPath = "/Users/${user}/Projects/private/nix-config/hosts/netrunner";
  };

  # Called only after a successful switch, using the activated release.
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "ml-record-applied" ''
      set -euo pipefail
      ML_SHARED_FLAKE_DIR=${inputs.mailerlite.outPath} \
        ${config.home-manager.users.${user}.mailerlite.state.package}/bin/ml-state stamp-applied
      ${config.home-manager.users.${user}.mailerlite.state.package}/bin/ml-state refresh-available
    '')
  ];

  home-manager.users.${user} = {pkgs, ...}: let
    myPackages = pkgs.callPackage ../../hosts/netrunner/packages.nix {};
    myPackageNames = map (p: p.pname or (builtins.parseDrvName p.name).name) myPackages;
    # Filter out mailerlite packages that overlap with ours (different nixpkgs pins
    # cause version conflicts, e.g. k9s) and pre-commit (pulls in dotnet -> swift).
    mlPackages =
      builtins.filter (p: let
        name = p.pname or (builtins.parseDrvName p.name).name;
      in
        name != "pre-commit" && name != "claude" && !builtins.elem name myPackageNames)
      inputs.mailerlite.pkgs.aarch64-darwin.sre;
  in {
    imports = [
      inputs.mailerlite.modules.home-manager.defaults
    ];

    home.packages =
      mlPackages
      ++ [
        (pkgs.writeShellScriptBin "ml-build" ''
          set -euo pipefail
          cd "$HOME/Projects/private/nix-config"
          exec ${pkgs.go-task}/bin/task company-build "$@"
        '')
        (pkgs.writeShellScriptBin "ml-update" ''
          set -euo pipefail
          cd "$HOME/Projects/private/nix-config"
          exec ${pkgs.go-task}/bin/task update "$@"
        '')
      ];

    # Disable mailerlite-managed modules — we manage these ourselves.
    # ml-build hardcodes ~/nix-config but our flake is at ~/Projects/private/nix-config.
    mailerlite = {
      team = "sre";
      ssh.enable = false;
      zsh.enable = false;
      ml-build.enable = false;
      # We install claude-code from sadjow/claude-code-nix; avoid duplicate/clobbered binary.
      claude.enable = false;
      # We install sofka from its own flake overlay; avoid duplicate bin/sofka.
      sofka.enable = false;
    };
  };
}
