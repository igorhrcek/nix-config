{
  config,
  inputs,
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
    wrappers.gh = {
      package = pkgs.gh;
      secret = "github";
      bypassEnv = ["GITHUB_TOKEN"];
    };
  };
}
