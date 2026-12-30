{
  config,
  lib,
  pkgs,
  ...
}: let
  homeDir = config.home.homeDirectory;
  browseBin = "${config.home.profileDirectory}/bin/browse";
  logDir = "${homeDir}/Library/Logs/browse";

  configureBrowse = pkgs.writeScript "configure-browse" ''
    #!${pkgs.python3}/bin/python3
    import json
    import os
    import re
    import sys
    import tempfile
    import tomllib
    from pathlib import Path

    HOME = Path(${builtins.toJSON homeDir})
    BROWSE_BIN = ${builtins.toJSON browseBin}

    def atomic_write(path: Path, content: str, mode: int | None = None, dir_mode: int | None = None) -> None:
        if not path.parent.exists():
            path.parent.mkdir(parents=True, exist_ok=True)
            if dir_mode is not None:
                os.chmod(path.parent, dir_mode)
        existing_mode = path.stat().st_mode & 0o777 if path.exists() else mode
        fd, tmp = tempfile.mkstemp(dir=path.parent, prefix=f".{path.name}.", suffix=".tmp")
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                f.write(content)
            if existing_mode is not None:
                os.chmod(tmp, existing_mode)
            os.replace(tmp, path)
        except Exception:
            if os.path.exists(tmp):
                os.unlink(tmp)
            raise

    def ensure_json_key(path: Path, keys: list[str], value, mode: int | None = None, dir_mode: int | None = None) -> None:
        if path.exists():
            raw = path.read_text(encoding="utf-8")
            if raw.strip():
                try:
                    data = json.loads(raw)
                except json.JSONDecodeError as exc:
                    print(f"warning: skipping {path} (invalid JSON: {exc})", file=sys.stderr)
                    return
                if not isinstance(data, dict):
                    print(f"warning: skipping {path} (top-level JSON is not an object)", file=sys.stderr)
                    return
            else:
                data = {}
        else:
            data = {}

        cur = data
        for key in keys[:-1]:
            nxt = cur.get(key)
            if nxt is None:
                nxt = {}
                cur[key] = nxt
            elif not isinstance(nxt, dict):
                print(f"warning: skipping {path} ({key} is not a JSON object)", file=sys.stderr)
                return
            cur = nxt

        leaf = keys[-1]
        if cur.get(leaf) == value:
            return
        cur[leaf] = value
        atomic_write(path, json.dumps(data, indent=2) + "\n", mode=mode, dir_mode=dir_mode)

    def ensure_codex_toml(path: Path) -> None:
        desired_block = (
            "[mcp_servers.browse]\n"
            f"command = {json.dumps(BROWSE_BIN)}\n"
            'args = ["mcp"]\n'
        )
        if path.exists():
            raw = path.read_text(encoding="utf-8")
            if raw.strip():
                try:
                    parsed = tomllib.loads(raw)
                except tomllib.TOMLDecodeError as exc:
                    print(f"warning: skipping {path} (invalid TOML: {exc})", file=sys.stderr)
                    return
                existing = parsed.get("mcp_servers", {}).get("browse")
                if isinstance(existing, dict) and existing.get("command") == BROWSE_BIN and existing.get("args") == ["mcp"]:
                    return
        else:
            raw = ""

        section_re = re.compile(
            r"(?ms)^\[mcp_servers\.browse\]\s*\n.*?(?=^\[|\Z)"
        )
        if section_re.search(raw):
            updated = section_re.sub(desired_block, raw, count=1)
        else:
            sep = "" if (not raw or raw.endswith("\n\n")) else ("\n" if raw.endswith("\n") else "\n\n")
            updated = raw + sep + desired_block
        atomic_write(path, updated)

    # Relay config: listen on all interfaces for remote Tailscale browsers as well as localhost.
    # (browse keeps its HTTP control API bound to 127.0.0.1 only.)
    xdg_config = Path(os.environ.get("XDG_CONFIG_HOME") or (HOME / ".config"))
    ensure_json_key(
        xdg_config / "browse" / "config.json",
        ["hostname"],
        "0.0.0.0",
        mode=0o600,
        dir_mode=0o700,
    )

    stdio_entry = {"type": "stdio", "command": BROWSE_BIN, "args": ["mcp"]}
    plain_entry = {"command": BROWSE_BIN, "args": ["mcp"]}

    # Antigravity CLI
    ensure_json_key(HOME / ".gemini" / "config" / "mcp_config.json", ["mcpServers", "browse"], plain_entry)
    # Claude Code
    ensure_json_key(HOME / ".claude.json", ["mcpServers", "browse"], stdio_entry)
    # Codex
    ensure_codex_toml(HOME / ".codex" / "config.toml")
    # VS Code
    ensure_json_key(HOME / "Library" / "Application Support" / "Code" / "User" / "mcp.json", ["servers", "browse"], stdio_entry)
    # LM Studio
    ensure_json_key(HOME / ".lmstudio" / "mcp.json", ["mcpServers", "browse"], plain_entry)
    # OMP (Oh My Pi)
    ensure_json_key(HOME / ".omp" / "agent" / "mcp.json", ["mcpServers", "browse"], stdio_entry)
  '';
in {
  home.packages = [pkgs.browse];

  home.activation.browse = lib.hm.dag.entryBetween ["setupLaunchAgents"] ["writeBoundary"] ''
    run mkdir -p ${lib.escapeShellArg logDir}
    run ${configureBrowse}
  '';

  launchd.agents.browse = {
    enable = true;
    config = {
      Label = "ai.opencode.browse.relay";
      ProgramArguments = [
        "${pkgs.browse}/bin/browse"
        "serve"
      ];
      EnvironmentVariables = {
        HOME = homeDir;
        OPENCODE_BROWSER_AUTO_UPDATE = "off";
        PATH = "${config.home.profileDirectory}/bin:/run/current-system/sw/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin";
      };
      ProcessType = "Background";
      RunAtLoad = true;
      KeepAlive = true;
      WorkingDirectory = homeDir;
      StandardOutPath = "${logDir}/relay.log";
      StandardErrorPath = "${logDir}/relay.log";
      ThrottleInterval = 10;
    };
  };
}
