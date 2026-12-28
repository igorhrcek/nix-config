{pkgs}:
(import ./core.nix {inherit pkgs;})
++ (import ./languages.nix {inherit pkgs;})
++ (import ./k8s-cloud.nix {inherit pkgs;})
++ (import ./ai-agents.nix {inherit pkgs;})
++ (import ./workstation-extra.nix {inherit pkgs;})
