---
name: git-sap
description: >-
  Create, fork, list, remove, and prewarm Git worktrees on macOS using `git sap`
  (APFS copy-on-write). Use whenever creating or managing a Git worktree on macOS
  instead of `git worktree add`, especially for isolated feature/agent worktrees,
  forking uncommitted work, or cloning ignored build directories.
---

# Git Worktrees with Sap (`git sap`)

`git sap` creates standard Git worktrees backed by APFS copy-on-write clones on macOS, sharing disk blocks for unchanged files and cutting checkout time. Every worktree it creates is an ordinary Git worktree compatible with regular `git` commands.

## When to Use

Prefer `git sap` over `git worktree add` on macOS whenever `git-sap` is installed (`command -v git-sap`). Fall back to `git worktree` if `git-sap` is missing, if targeting a different volume, or if `git sap` reports an unsupported repository layout.

## Core Commands

| Task | Command |
| --- | --- |
| New branch worktree (sibling dir `../<repo>-<branch>`) | `git sap new -b <branch>` |
| New branch at an explicit path | `git sap new -b <branch> <path>` |
| Start from another ref (`main`, `origin/main`, commit) | `git sap new -b <branch> --from <ref>` |
| Capture created path (stdout reserved for absolute path) | `dir=$(git sap new -b <branch> --print-path)` |
| Detached worktree without a branch | `git sap new --detach <path>` |
| Fork current `HEAD` + staged & unstaged edits | `git sap fork -b <branch>` |
| Fork including non-ignored untracked files | `git sap fork -b <branch> --untracked` |
| Clone ignored build/dependency dir into new worktree | `git sap new -b <branch> --include <dir>` |
| List worktrees (script-safe) | `git sap list` / `git sap list --porcelain -z` |
| Remove a worktree (keeps branch) | `git sap remove <path>` |
| Verify APFS CoW, Git version, and prewarming | `git sap doctor` |

`git sap add` is an alias for `git sap new`. Repeat `--include <dir>` for multiple ignored directories (e.g., `--include target --include node_modules`).

## Prewarming (Optional, Per-Repo)

Prewarming is off by default and requires Git >= 2.54:

- Enable: `git sap warm main --slots <N>` (keeps `<N>` spare checkouts ready via a local `hook.sap-prewarm` reference-transaction hook).
- Bypass once: `SAP_NO_POOL=1 git sap new ...`.
- Disable / clean up: `git sap cool` (always run before uninstalling `git-sap` or changing the watched branch).

## Safety & Caveats

- **Same APFS volume:** For copy-on-write sharing, place the destination folder on the same APFS volume as the source worktree (sibling directory by default).
- **Pause mutations during `fork`:** Do not edit files, stage changes, or run builds while `git sap fork` is running; wait for it to exit before starting another `fork`.
- **Inspect before `--untracked` / `--include`:** `--include` copies from the current worktree (even with `--from <ref>`); verify neither `--untracked` nor `--include` copies secrets, stale artifacts, or path-hardcoded build outputs.
- **Diagnostics:** Set `SAP_TRACE=1` to see how many files Sap cloned or why it fell back to Git.
