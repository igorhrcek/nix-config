{pkgs}:
with pkgs; let
  shared-packages = import ../shared/packages {inherit pkgs;};
in
  shared-packages
  ++ [
    duti
    mas
    stress
    stable.lsp-ai
    bundler
    scotty
  ]
