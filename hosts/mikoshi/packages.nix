{pkgs}:
with pkgs;
  (import ../../modules/shared/packages/core.nix {inherit pkgs;})
  ++ (import ../../modules/shared/packages/languages.nix {inherit pkgs;})
  ++ (import ../../modules/shared/packages/k8s-cloud.nix {inherit pkgs;})
  ++ (import ../../modules/shared/packages/ai-agents.nix {inherit pkgs;})
  ++ [
    duti
    stress
    stable.lsp-ai
    bundler
  ]
