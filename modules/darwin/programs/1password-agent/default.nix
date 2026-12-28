{...}: {
  home.file.".config/1Password/ssh/agent.toml" = {
    source = ./agent.toml;
    recursive = true;
  };

  programs.fish.interactiveShellInit = ''
    set -gx SSH_AUTH_SOCK $HOME/.1password/agent.sock
  '';
}
