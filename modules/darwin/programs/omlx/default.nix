{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (pkgs) omlx;
  homeDir = config.home.homeDirectory;
  toolDir = "${homeDir}/.local/share/uv/tools";
  binDir = "${homeDir}/.local/bin";
  logDir = "${homeDir}/Library/Logs/omlx";
  spec = "omlx[grammar] @ file://${omlx.wheel}";

  installOmlx = pkgs.writeShellScript "install-omlx" ''
    set -euo pipefail
    marker=${lib.escapeShellArg "${toolDir}/omlx/.nix-wheel"}
    if [ -x ${lib.escapeShellArg "${binDir}/omlx"} ] && [ "$(cat "$marker" 2>/dev/null)" = ${lib.escapeShellArg spec} ]; then
      exit 0
    fi
    export PATH=${lib.makeBinPath [pkgs.git]}:$PATH
    export UV_TOOL_DIR=${lib.escapeShellArg toolDir}
    export UV_TOOL_BIN_DIR=${lib.escapeShellArg binDir}
    ${pkgs.uv}/bin/uv tool install --force --managed-python \
      --python ${omlx.pythonVersion} ${lib.escapeShellArg spec}
    printf '%s' ${lib.escapeShellArg spec} > "$marker"
  '';
in {
  home.activation.omlx = lib.hm.dag.entryBetween ["setupLaunchAgents"] ["writeBoundary"] ''
    run mkdir -p ${lib.escapeShellArg logDir}
    run ${installOmlx} || warnEcho "omlx ${omlx.version} install failed; run ${installOmlx} to retry"
  '';
}
