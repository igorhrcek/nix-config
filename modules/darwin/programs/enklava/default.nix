{
  inputs,
  lib,
  pkgs,
  ...
}: {
  imports = [inputs.enklava.homeManagerModules.default];

  programs.enklava = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    enable = true;
    identities.github = {
      keyFile = "~/.ssh/id_enclave_github";
      label = "github-enclave";
      hosts = ["github.com"];
    };
    ssh.configFile = ".ssh/enclave.conf";
    git = {
      signingIdentity = "github";
      principals = ["igor@hrcek.rs"];
      # Keep commits signed on Netrunner (1Password SSH key) verifying on Mikoshi.
      extraAllowedSigners = [
        "igor@hrcek.rs ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKhG7HwYMOuzmgHg4IgHNR1B2M07W2hMhA9Kod/3O5vh"
      ];
    };
  };
}
