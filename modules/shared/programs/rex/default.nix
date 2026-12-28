{lib, ...}: {
  # Rex terminals prepend REX_BIN_DIR to PATH, but nix-darwin's PATH reset and
  # fish_add_path calls push it back; restore it first on interactive shell init.
  programs.fish.interactiveShellInit = lib.mkAfter ''
    if set -q REX_BIN_DIR
      fish_add_path --path --prepend --move $REX_BIN_DIR
    end
  '';
}
