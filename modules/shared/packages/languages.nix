{pkgs}:
with pkgs; [
  bun
  go
  hugo
  lua54Packages.luarocks-nix
  mise
  nodejs_22
  php84
  php84Packages.composer
  (python314.withPackages (ps: [
    ps.llm
    ps.pyyaml
    ps.llm-cmd
    ps.ruff
    ps.pillow
    ps.llm-openrouter
  ]))
  rustup
  uv
]
