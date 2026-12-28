{pkgs}:
with pkgs;
  (import ../../modules/shared/packages {inherit pkgs;})
  ++ [
    duti
    mas
    stress
    stable.lsp-ai
    bundler
    scotty
  ]
