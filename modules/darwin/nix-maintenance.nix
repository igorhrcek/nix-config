{
  config,
  pkgs,
  ...
}: let
  # Determinate Nix owns the daemon (nix.enable = false), so nix-darwin's
  # nix.gc / nix.optimise / nix.settings are unavailable; these are plain
  # launchd jobs instead. Generations and the store GC itself are already
  # handled weekly by mailerlite.autoUpdate (gcKeepGenerations).
  nixBin = "/nix/var/nix/profiles/default/bin";
  user = config.system.primaryUser;

  # Days without a rebuild or any git activity before a dev shell is dropped.
  direnvMaxAgeDays = 30;

  # nix-direnv registers every dev shell as a GC root and never expires it, so
  # each project keeps its own nixpkgs toolchain alive forever. Drop the roots
  # of dormant projects; the next weekly GC reclaims the space and the shell
  # rebuilds on the next `cd`. Only nix-direnv's own files are removed, so
  # anything else kept in .direnv (python layouts etc.) survives.
  pruneDirenv = pkgs.writeShellScript "prune-stale-direnv" ''
    set -uo pipefail
    shopt -s nullglob

    cutoff=$(( $(/bin/date +%s) - ${toString direnvMaxAgeDays} * 86400 ))
    declare -A seen

    # Nix keeps a symlink to every indirect root here, which saves scanning $HOME.
    for link in /nix/var/nix/gcroots/auto/*; do
      target=$(/usr/bin/readlink "$link") || continue
      case "$target" in
        "$HOME"/*/.direnv/flake-profile-*) ;;
        *) continue ;;
      esac

      dir="''${target%/flake-profile-*}"
      [ -z "''${seen[$dir]:-}" ] || continue
      seen[$dir]=1
      [ -d "$dir" ] && [ ! -L "$dir" ] || continue

      # The profile's mtime is the last rebuild, not the last use, so git
      # activity in the project counts as use too.
      project="''${dir%/.direnv}"
      newest=0
      for f in "$dir"/flake-profile-* "$project/.git/index" "$project/.git/FETCH_HEAD"; do
        m=$(/usr/bin/stat -f %m "$f" 2>/dev/null || echo 0)
        if [ "$m" -gt "$newest" ]; then newest=$m; fi
      done
      [ "$newest" -lt "$cutoff" ] || continue

      /bin/rm -rf -- "$dir"/flake-profile-* "$dir/flake-inputs" "$dir/bin/nix-direnv-reload"
      /bin/rmdir "$dir/bin" "$dir" 2>/dev/null || true
      echo "$(/bin/date '+%F %T') pruned $dir"
    done
  '';
in {
  # auto-optimise-store has a history of corrupting the store on macOS, so
  # dedupe on a schedule like nix-darwin's own nix.optimise does.
  launchd.daemons.nix-optimise = {
    command = "${nixBin}/nix-store --optimise";
    serviceConfig = {
      RunAtLoad = false;
      ProcessType = "Background";
      LowPriorityIO = true;
      StartCalendarInterval = [
        {
          Weekday = 0;
          Hour = 13;
          Minute = 0;
        }
      ];
      StandardOutPath = "/var/log/nix-optimise.log";
      StandardErrorPath = "/var/log/nix-optimise.log";
    };
  };

  launchd.user.agents.prune-stale-direnv = {
    command = "${pruneDirenv}";
    serviceConfig = {
      RunAtLoad = false;
      ProcessType = "Background";
      StartCalendarInterval = [
        {
          Hour = 12;
          Minute = 30;
        }
      ];
      StandardOutPath = "/Users/${user}/Library/Logs/prune-stale-direnv.log";
      StandardErrorPath = "/Users/${user}/Library/Logs/prune-stale-direnv.log";
    };
  };
}
