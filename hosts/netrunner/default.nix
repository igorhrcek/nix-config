{...}: {
  imports = [
    ../../modules/darwin/common.nix
    ./system.nix
    ./homebrew.nix
    ./home.nix
    ../../modules/darwin/mailerlite.nix
  ];
}
