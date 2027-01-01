{
  config,
  inputs,
  ...
}: {
  nix-homebrew = {
    enable = true;
    user = "igor";
    taps = {
      "homebrew/homebrew-core" = inputs.homebrew-core;
      "homebrew/homebrew-cask" = inputs.homebrew-cask;
      "ddev/ddev" = inputs.ddev;
      "can1357/homebrew-tap" = inputs.omp;
      "deepanshumishraa/tap" = inputs.leaf;
      "nklmilojevic/homebrew-katamaran" = inputs.homebrew-katamaran;
      "rtzll/homebrew-tap" = inputs.sap;
    };
    mutableTaps = true;
  };

  homebrew = {
    enable = true;
    onActivation.cleanup = "uninstall";
    onActivation.upgrade = true;

    taps = builtins.attrNames config.nix-homebrew.taps;
    brews = [
      "atuin"
      "llama.cpp"
      # Fully-qualified so nix-darwin emits `trusted: true`; cleanup rewrites
      # the trust store from the Brewfile, wiping any manual `brew trust`.
      "ddev/ddev/ddev"
      "mkcert"
      "nss"
      "can1357/tap/omp"
      "deepanshumishraa/tap/leaf"
      "rtzll/tap/git-sap"
    ];

    casks = [
      "1password"
      "brave-browser"
      "cloudflare-warp"
      "google-chrome"
      "little-snitch"
      "lm-studio"
      "nklmilojevic/katamaran/katamaran"
      "protonvpn"
      "rex-app"
      "spotify"
      "tablepro"
      "visual-studio-code"
      "vorssaint"
    ];

    masApps = {};
  };
}
