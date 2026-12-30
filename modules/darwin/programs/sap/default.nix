{
  config,
  lib,
  pkgs,
  ...
}: let
  homeDir = config.home.homeDirectory;
  skillSource = ./SKILL.md;

  ruleText = ''
    ## Git Worktrees (`git sap`)

    On macOS, prefer `git sap` over `git worktree add` whenever `git-sap` is available (`command -v git-sap`):
    - Use `git sap new -b <branch> [path]` (or `--from <ref>`, `--print-path`) for clean APFS copy-on-write worktrees.
    - Use `git sap fork -b <branch>` to duplicate uncommitted staged/unstaged work without stashing.
    - Use `--include <dir>` to clone ignored build directories (check for secrets first) and `git sap remove <path>` to remove worktrees.
    - Load the `git-sap` skill for full command options and safety caveats, and fall back to `git worktree` if `git-sap` is unavailable.
  '';

  configureSapRules = pkgs.writeScript "configure-sap-agent-rules" ''
    #!${pkgs.python3}/bin/python3
    import os
    import re
    import tempfile
    from pathlib import Path

    HOME = Path(${builtins.toJSON homeDir})
    START = "<!-- nix-config:git-sap:start -->"
    END = "<!-- nix-config:git-sap:end -->"
    RULE_BODY = ${builtins.toJSON (lib.strings.trim ruleText)}
    BLOCK = f"{START}\n{RULE_BODY}\n{END}\n"
    BLOCK_RE = re.compile(rf"(?ms)^{re.escape(START)}\n.*?^{re.escape(END)}\n?")

    def atomic_write(path: Path, content: str) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        existing_mode = path.stat().st_mode & 0o777 if path.exists() else None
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

    def ensure_marked_block(path: Path) -> None:
        if path.is_symlink():
            return
        raw = path.read_text(encoding="utf-8") if path.exists() else ""
        if BLOCK_RE.search(raw):
            updated = BLOCK_RE.sub(BLOCK, raw, count=1)
        elif not raw.strip():
            updated = BLOCK
        else:
            updated = raw.rstrip("\n") + "\n\n" + BLOCK
        if updated != raw:
            atomic_write(path, updated)

    # Keep global instruction files writable while ensuring the git-sap rule stays up to date.
    for target in [
        HOME / ".gemini" / "config" / "GEMINI.md",
        HOME / ".codex" / "AGENTS.md",
        HOME / ".omp" / "agent" / "AGENTS.md",
    ]:
        ensure_marked_block(target)
  '';
in {
  home.file = {
    ".agents/skills/git-sap/SKILL.md".source = skillSource;
    ".gemini/config/skills/git-sap/SKILL.md".source = skillSource;
    ".claude/skills/git-sap/SKILL.md".source = skillSource;
    ".codex/skills/git-sap/SKILL.md".source = skillSource;
    ".claude/rules/git-sap.md".text = ruleText;
  };

  home.activation.sapAgentRules = lib.hm.dag.entryAfter ["writeBoundary"] ''
    run ${configureSapRules}
  '';
}
