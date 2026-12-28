{...}: {
  imports = [
    ./nix-maintenance.nix
  ];

  # Determinate Nix owns the daemon, so nix-darwin does not manage /etc/nix/nix.conf.
  nix.enable = false;

  nixpkgs.hostPlatform = "aarch64-darwin";
  system.stateVersion = 5;

  # nix-darwin manual build broken by newer nixpkgs (--toc-depth removed);
  # uninstaller embeds a default system that builds the manual too.
  # Drop once nix-darwin master catches up.
  documentation = {
    enable = false;
    doc.enable = false;
    info.enable = false;
    man.enable = false;
  };
  system.tools.darwin-uninstaller.enable = false;
}
