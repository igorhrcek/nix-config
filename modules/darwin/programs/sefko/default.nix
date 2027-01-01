{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: {
  imports = [inputs.sefko.homeManagerModules.default];

  # In-memory agent for 1Password secrets using a scoped Service Account so
  # headless agents never trigger a 1Password desktop GUI approval prompt.
  programs.sefko = {
    enable = true;
    serviceAccountTokenFile = "${config.home.homeDirectory}/.config/sefko/op-service-account-token";
    secrets.github = {
      ref = "op://Mikoshi/GitHub Personal Access Token/token";
      env = "GH_TOKEN";
      validate.url = "https://api.github.com/user";
    };
    secrets.cloudflare = {
      ref = "op://Mikoshi/Cloudflare DNS Token/token";
      env = "CLOUDFLARE_API_TOKEN";
      validate.url = "https://api.cloudflare.com/client/v4/user/tokens/verify";
    };
    wrappers.gh = {
      package = pkgs.gh;
      secret = "github";
      bypassEnv = ["GITHUB_TOKEN"];
    };
  };

  # Run as a boot-time system LaunchDaemon (hosts/mikoshi/system.nix) so sefko
  # is available over SSH before any GUI login.
  launchd.agents.sefko.enable = lib.mkForce false;
}
