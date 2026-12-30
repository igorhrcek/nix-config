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
      "vitobotta/tap" = inputs.hetzner_k3s;
      "can1357/homebrew-tap" = inputs.omp;
      "deepanshumishraa/tap" = inputs.leaf;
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
      "esphome"
      "yara"
      # Fully-qualified so nix-darwin emits `trusted: true`; cleanup rewrites
      # the trust store from the Brewfile, wiping any manual `brew trust`.
      "ddev/ddev/ddev"
      "mkcert"
      "nss"
      "vitobotta/tap/hetzner_k3s"
      "can1357/tap/omp"
      "deepanshumishraa/tap/leaf"
      "rtzll/tap/git-sap"
    ];

    casks = [
      "1password"
      "affinity-designer"
      "affinity-photo"
      "etcher"
      "boltai"
      "brave-browser"
      "bambu-studio"
      "bettertouchtool"
      "cmux"
      "cleanshot"
      "cloudflare-warp"
      "cryptomator"
      "devutils"
      "discord"
      "busycal"
      "firefox"
      "forklift"
      "gpg-suite"
      "insta360-link-controller"
      "keycastr"
      "little-snitch"
      "lm-studio"
      "mole-app"
      "medis"
      "numi"
      "ollama-app"
      "orbstack"
      "protonvpn"
      "rapidapi"
      "slack"
      "syntax-highlight"
      "spotify"
      "swiftbar"
      "the-unarchiver"
      "tailscale-app"
      "tinycast"
      "viber"
      "vorssaint"
      "visual-studio-code"
      "vlc"
      "whatsapp"
      "yubico-authenticator"
      "zed"
      "zoom"
    ];

    masApps = {
      "1Password for Safari" = 1569813296;
      "Anybox" = 1593408455;
      "Bear" = 1091189122;
      "Keynote" = 361285480;
      "Numbers" = 361304891;
      "Pages" = 361309726;
      "Telegram" = 747648890;
      "Things" = 904280696;
      "TestFlight" = 899247664;
    };
  };
}
