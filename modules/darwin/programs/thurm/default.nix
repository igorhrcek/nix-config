{
  inputs,
  ...
}: {
  imports = [inputs.thurm.homeManagerModules.default];

  # Leave binaries unmanaged (package = null on macOS) so Thurm.app installed
  # via DMG owns and auto-updates `thurm`, `thurmd`, and `thurm-tailnet`.
  programs.thurm = {
    enable = true;

    settings = {
      tailscale = {
        enabled = true;
        hostname = "mikoshi-thurm";
      };
    };
  };
}
