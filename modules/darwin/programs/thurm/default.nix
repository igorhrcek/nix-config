{
  inputs,
  pkgs,
  ...
}: {
  imports = [inputs.thurm.homeManagerModules.default];

  # Install thurm, thurmd, and thurm-tailnet declaratively on Mikoshi while
  # leaving ~/.config/thurm/config.toml writable for `thurm set` / remote setup.
  programs.thurm = {
    enable = true;
    package = inputs.thurm.packages.${pkgs.stdenv.hostPlatform.system}.thurm;
  };
}
