# Multi-Host Refactor & Mikoshi Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Refactor this Nix configuration into clean per-host macOS setups (`Netrunner` and `Mikoshi`) with zero drift on `Netrunner` and zero MailerLite/work dependencies in the shared root flake so `Mikoshi` builds and operates headlessly 24/7.

**Architecture:** The root `flake.nix` owns all personal/shared inputs, overlays, `homeConfigurations.linux`, and `darwinConfigurations.Mikoshi`. A thin work sub-flake at `hosts/netrunner/flake.nix` references the root flake via `base.url = "path:../.."`, adds `mailerlite` and `scotty`, and builds `darwinConfigurations.Netrunner`. Each macOS host directory owns its own `system.nix`, `homebrew.nix`, `home.nix`, and `packages.nix`, composing shared Darwin plumbing (`modules/darwin/common.nix`) and modular package/program sets (`modules/shared/`).

**Tech Stack:** Nix Flakes (Determinate Nix 3.x / Nix 2.36.1), nix-darwin, Home Manager, nix-homebrew, `enklava`, `sefko`, `omlx` (Python wheel via `uv` + `launchd`), Taskfile (`go-task`), Python `unittest`.

**Spec:** [docs/superpowers/specs/2026-12-28-multi-host-mikoshi-design.md](../specs/2026-12-28-multi-host-mikoshi-design.md)

## Global Constraints

- **Nix version:** Determinate Nix 3.x (Nix 2.36.1); `nix.enable = false` on Darwin.
- **Pure flake evaluation:** Both `Mikoshi` and `Netrunner` evaluate and build purely without `--impure`.
- **Sub-flake parent reference:** `hosts/netrunner/flake.nix` references root via `base.url = "path:../.."` (git-root relative, no `narHash` feedback loop).
- **Zero drift on `Netrunner`:** Effective system settings, Dock, Touch ID, 1Password SSH agent/signing, Homebrew taps/brews/casks/MAS apps, Nix packages, and MailerLite workflow remain identical.
- **Zero work dependencies in root flake:** `mailerlite` and `scotty` must not appear in root `flake.nix` or root `flake.lock`.
- **User account:** `igor` (`/Users/igor`) on both Macs.
- **Headless 24/7 auth on `Mikoshi`:** `enklava` (Secure Enclave SSH + Git signing, `protection = "none"`, no plaintext private key on disk) and `sefko` (scoped `Mikoshi` 1Password Service Account token at `~/.config/sefko/op-service-account-token`, no GUI prompts).

## Review Focus

1. **Silent `Netrunner` configuration drift during refactor:** Moving files and splitting packages could accidentally drop a package, cask, MAS app, or Dock item on `Netrunner`. Pinned by Task 1 (baseline capture) and Task 4 (exact JSON diff against pre-refactor baseline).
2. **Work inputs leaking into root `flake.lock`:** Any stray reference to `mailerlite` or `scotty` in root `flake.nix` breaks evaluation on a personal Mac Mini. Pinned by Task 4 asserting neither key exists in root `flake.lock` and evaluating `.#darwinConfigurations.Mikoshi.system.drvPath`.
3. **1Password GUI or `$EDITOR` hanging unattended agents on `Mikoshi`:** Shared `fish` exporting 1Password's `SSH_AUTH_SOCK` or `EDITOR=code -w`, or shared `git` overriding `enklava-sign`, would block 2 AM headless agents. Pinned by Task 4 `nix eval` assertions on `Mikoshi`'s evaluated Fish, Git, and SSH configs.
4. **`Taskfile.yaml` failing or clobbering auth on `Mikoshi`:** Calling missing `/run/current-system/sw/bin/ml-record-applied` on `switch`, or running `generate-secrets` (`GITHUB_TOKEN` bypassing `sefko`) / `generate-ssh-config` (overwriting HM `~/.ssh/config`) on `all-secrets`, breaks `Mikoshi`. Pinned by Task 5 unit tests in `tests/test_company_workflow.py`.
5. **Linux `homeConfigurations.linux` regression:** Splitting `modules/shared/packages.nix` into a directory could break `modules/linux/packages.nix`. Pinned by Task 1 and Task 4 evaluating `.#homeConfigurations.linux.activationPackage.drvPath`.

---

### Task 1: Capture Netrunner Baseline & Modularize `modules/shared/`

**Files:**
- Create: `modules/shared/packages/default.nix`
- Create: `modules/shared/packages/core.nix`
- Create: `modules/shared/packages/languages.nix`
- Create: `modules/shared/packages/k8s-cloud.nix`
- Create: `modules/shared/packages/ai-agents.nix`
- Create: `modules/shared/packages/workstation-extra.nix`
- Create: `modules/shared/programs/krewfile.nix`
- Create: `modules/shared/programs/rex/default.nix`
- Modify: `modules/darwin/packages.nix` (temporary import path update until Task 3)
- Modify: `modules/linux/packages.nix`
- Modify: `modules/shared/programs/fish/default.nix`
- Modify: `modules/shared/programs/git/default.nix`
- Modify: `modules/darwin/programs/1password-agent/default.nix`
- Delete: `modules/shared/packages.nix`

**Interfaces:**
- Produces:
  - `modules/shared/packages/{core,languages,k8s-cloud,ai-agents,workstation-extra}.nix`: each has signature `{ pkgs }: [ ... ]`.
  - `modules/shared/packages/default.nix`: `{ pkgs }: [ ... ]` aggregating all five groups (exact same set as old `modules/shared/packages.nix`).
  - `modules/shared/programs/krewfile.nix`: Home Manager module configuring `programs.krewfile` (same indexes & plugins previously in `modules/darwin/home-manager.nix`).
  - `modules/shared/programs/rex/default.nix`: Home Manager module appending `$REX_BIN_DIR` restoration (`lib.mkAfter`) to `programs.fish.interactiveShellInit`.
  - `modules/shared/programs/git/default.nix`: sets `signing.key` and `settings.gpg.ssh.program` via `lib.mkDefault` so `enklava` overrides them cleanly.
  - `modules/darwin/programs/1password-agent/default.nix`: adds `SSH_AUTH_SOCK` export to `programs.fish.interactiveShellInit` alongside `agent.toml`.

- [ ] **Step 1: Capture Netrunner pre-refactor baseline snapshot**

Run `nix eval --json` against `.#darwinConfigurations.Netrunner.config` and save sorted package names, `homebrew.brews`, `homebrew.casks`, `homebrew.masApps`, `system.defaults.dock.persistent-apps`, and `home-manager.users.igor.programs.git.settings` to `/tmp/netrunner-baseline.json`. Also verify `.#homeConfigurations.linux.activationPackage.drvPath` evaluates cleanly.

Expected: `/tmp/netrunner-baseline.json` created and non-empty; `linux` drvPath printed.

- [ ] **Step 2: Split `modules/shared/packages.nix` into `modules/shared/packages/`**

Create `core.nix`, `languages.nix`, `k8s-cloud.nix`, `ai-agents.nix`, `workstation-extra.nix`, and `default.nix` (concatenating all five) so every single package from old `modules/shared/packages.nix` appears in exactly one group:
- `ai-agents.nix`: `claude-code`, `codex`, `antigravity-cli`.
- `languages.nix`: `go`, `php84`, `php84Packages.composer`, `python314` (with `llm`, `pyyaml`, `llm-cmd`, `ruff`, `pillow`, `llm-openrouter`), `uv`, `mise`, `bun`, `nodejs_22`, `rustup`, `hugo`, `lua54Packages.luarocks-nix`.
- `k8s-cloud.nix`: `kubectl`, `krew`, `kubernetes-helm`, `helmfile`, `sofka`, `talosctl`, `talhelper`, `fluxcd`, `fluxcd-operator`, `skaffold`, `kubecolor`, `kubecm`, `kubeconform`, `kustomize`, `stern`, `opentofu`, `terraform`, `awscli2`, `google-cloud-sdk` (with `gke-gcloud-auth-plugin`), `steampipe`, `docker`, `lazydocker`.
- `workstation-extra.nix`: `android-tools`, `postgresql_16`, `redis`, `ngrok`, `zulu`.
- `core.nix`: all remaining packages from `modules/shared/packages.nix`.

Delete `modules/shared/packages.nix`, and update `modules/linux/packages.nix` and `modules/darwin/packages.nix` to `import ../shared/packages { inherit pkgs; }`.

- [ ] **Step 3: Extract `krewfile.nix`, add `rex/default.nix`, and decouple 1Password from shared `fish`/`git`**

- Create `modules/shared/programs/krewfile.nix` with the exact `programs.krewfile` block from `modules/darwin/home-manager.nix`.
- Create `modules/shared/programs/rex/default.nix` restoring `$REX_BIN_DIR` via `programs.fish.interactiveShellInit = lib.mkAfter ''if set -q REX_BIN_DIR; fish_add_path --path --prepend --move $REX_BIN_DIR; end'';`.
- In `modules/shared/programs/fish/default.nix`, remove `set -gx SSH_AUTH_SOCK $HOME/.1password/agent.sock`.
- In `modules/darwin/programs/1password-agent/default.nix`, add `programs.fish.interactiveShellInit = ''set -gx SSH_AUTH_SOCK $HOME/.1password/agent.sock'';`.
- In `modules/shared/programs/git/default.nix`, wrap `signing.key` and `settings.gpg.ssh.program` in `lib.mkDefault`.

- [ ] **Step 4: Verify zero drift on `Netrunner` and `linux`**

Run `nix eval` comparing current `.#darwinConfigurations.Netrunner` against `/tmp/netrunner-baseline.json` (and confirming `home-manager.users.igor.programs.fish.interactiveShellInit` still contains `.1password/agent.sock` on Netrunner) and evaluate `.#homeConfigurations.linux.activationPackage.drvPath`.

Expected: Exact match on all Netrunner fields; `linux` drvPath evaluates cleanly.

- [ ] **Step 5: Commit**

```bash
git add modules/
git commit -m "refactor: modularize shared packages and decouple host-specific fish/git defaults"
```

---

### Task 2: Add `pkgs/omlx.nix` and Darwin Shared / Mikoshi Program Modules

**Files:**
- Create: `pkgs/omlx.nix`
- Create: `modules/darwin/common.nix`
- Create: `modules/darwin/programs/omlx/default.nix`
- Create: `modules/darwin/programs/enklava/default.nix`
- Create: `modules/darwin/programs/sefko/default.nix`

**Interfaces:**
- Consumes:
  - `pkgs.omlx` (provided by overlay in Task 4 from `pkgs/omlx.nix`, exposing `.wheel`, `.pythonVersion`, `.version`).
  - `inputs.enklava.homeManagerModules.default` and `inputs.sefko.homeManagerModules.default` (added in Task 4).
- Produces:
  - `pkgs/omlx.nix`: `{ lib, stdenvNoCC, fetchurl }:` derivation fetching `jundot/omlx` v0.8.9 Apple Silicon wheel with `passthru = { wheel; pythonVersion = "3.13"; }`.
  - `modules/darwin/common.nix`: nix-darwin module setting `nix.enable = false`, `nixpkgs.hostPlatform = "aarch64-darwin"`, `system.stateVersion = 5`, `documentation` / `darwin-uninstaller` workaround, and importing `./nix-maintenance.nix`.
  - `modules/darwin/programs/omlx/default.nix`: HM module installing `omlx[grammar]` via `uv tool install --force --managed-python` and managing `launchd.agents.omlx` (`Label = "ai.omlx.server"`, `omlx serve --host 127.0.0.1`, `RunAtLoad = true`, `KeepAlive = true`).
  - `modules/darwin/programs/enklava/default.nix`: HM module enabling `programs.enklava` (`identities.github` at `~/.ssh/id_enclave_github`, `label = "github-enclave"`, `hosts = [ "github.com" ]`, `ssh.configFile = ".ssh/enclave.conf"`, `git = { signingIdentity = "github"; principals = [ "igor@hrcek.rs" ]; extraAllowedSigners = [ "igor@hrcek.rs ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKhG7HwYMOuzmgHg4IgHNR1B2M07W2hMhA9Kod/3O5vh" ]; }`).
  - `modules/darwin/programs/sefko/default.nix`: HM module enabling `programs.sefko` (`serviceAccountTokenFile = "${config.home.homeDirectory}/.config/sefko/op-service-account-token"`, `secrets.github = { ref = "op://Mikoshi/GitHub Personal Access Token/token"; env = "GH_TOKEN"; validate.url = "https://api.github.com/user"; }`, `wrappers.gh = { package = pkgs.gh; secret = "github"; bypassEnv = [ "GITHUB_TOKEN" ]; }`).

- [ ] **Step 1: Create `pkgs/omlx.nix` and verify it parses and builds/fetches cleanly**

Create `pkgs/omlx.nix` matching the verified `jundot/omlx` v0.8.9 Apple Silicon wheel (`cp313-cp313-macosx_15_0_universal2`, hash `sha256-Ba5ehxusz2hZfybKB9RbmL5qjipF8oT9W2Kq2Pf8Gkc=`).
Run `nix-instantiate --parse pkgs/omlx.nix` to confirm valid Nix syntax.

Expected: Exit code 0.

- [ ] **Step 2: Create `modules/darwin/common.nix` and `modules/darwin/programs/{omlx,enklava,sefko}/default.nix`**

Create all four files per the Interfaces above and Spec Section 6.3.

- [ ] **Step 3: Syntax-check all new Nix files**

Run `nix-instantiate --parse` on `pkgs/omlx.nix`, `modules/darwin/common.nix`, and `modules/darwin/programs/{omlx,enklava,sefko}/default.nix`.

Expected: Exit code 0 for every file.

- [ ] **Step 4: Commit**

```bash
git add pkgs/omlx.nix modules/darwin/common.nix modules/darwin/programs/omlx modules/darwin/programs/enklava modules/darwin/programs/sefko
git commit -m "feat: add omlx package and Darwin common, enklava, sefko, and omlx modules"
```

---

### Task 3: Create Per-Host `hosts/netrunner/` and `hosts/mikoshi/` Directories

**Files:**
- Create: `hosts/netrunner/default.nix`
- Create: `hosts/netrunner/system.nix`
- Create: `hosts/netrunner/homebrew.nix`
- Create: `hosts/netrunner/home.nix`
- Create: `hosts/netrunner/packages.nix`
- Create: `hosts/mikoshi/default.nix`
- Create: `hosts/mikoshi/system.nix`
- Create: `hosts/mikoshi/homebrew.nix`
- Create: `hosts/mikoshi/home.nix`
- Create: `hosts/mikoshi/packages.nix`
- Modify: `modules/darwin/mailerlite.nix`
- Delete: `hosts/darwin/default.nix`
- Delete: `modules/darwin/home-manager.nix`
- Delete: `modules/darwin/homebrew/default.nix`
- Delete: `modules/darwin/packages.nix`
- Delete: `modules/darwin/system.nix`

**Interfaces:**
- Consumes:
  - `modules/darwin/common.nix`, `modules/darwin/mailerlite.nix`, `modules/darwin/programs/{1password-agent,omlx,enklava,sefko}`, `modules/shared/home-manager.nix`, `modules/shared/programs/{krewfile.nix,rex}`, `modules/shared/packages/`.
- Produces:
  - `hosts/netrunner/default.nix`: complete nix-darwin module for `Netrunner` (imported by `hosts/netrunner/flake.nix` in Task 4).
  - `hosts/mikoshi/default.nix`: complete nix-darwin module for `Mikoshi` (imported by root `flake.nix` in Task 4).

- [ ] **Step 1: Create `hosts/netrunner/{default,system,homebrew,home,packages}.nix`**

Move Netrunner's exact current Darwin config into `hosts/netrunner/`:
- `default.nix`: imports `../../modules/darwin/common.nix`, `./system.nix`, `./homebrew.nix`, `./home.nix`, `../../modules/darwin/mailerlite.nix`.
- `system.nix`: exact current `modules/darwin/system.nix` minus the plumbing moved to `common.nix`.
- `homebrew.nix`: exact current `modules/darwin/homebrew/default.nix`.
- `packages.nix`: `{ pkgs }: (import ../../modules/shared/packages { inherit pkgs; }) ++ (with pkgs; [ duti mas stress stable.lsp-ai bundler scotty ]);`.
- `home.nix`: `home-manager` config importing `../../modules/shared/home-manager.nix`, `../../modules/shared/programs/krewfile.nix`, `../../modules/darwin/programs/1password-agent`, and `inputs.krewfile.homeManagerModules.krewfile`, `inputs.catppuccin.homeModules.catppuccin`, with `home.packages = pkgs.callPackage ./packages.nix {};`.
- Update `modules/darwin/mailerlite.nix` to set `autoUpdate.userConfigPath = "/Users/${user}/Projects/private/nix-config/hosts/netrunner";` and `myPackages = pkgs.callPackage ../../hosts/netrunner/packages.nix {};`.

- [ ] **Step 2: Create `hosts/mikoshi/{default,system,homebrew,home,packages}.nix`**

Implement `Mikoshi` per Spec Section 6.3:
- `default.nix`: imports `../../modules/darwin/common.nix`, `./system.nix`, `./homebrew.nix`, `./home.nix`.
- `system.nix`:
  - `networking = { hostName = "Mikoshi"; localHostName = "Mikoshi"; computerName = "Mikoshi"; };`
  - `system.primaryUser = "igor";` and `users.users.igor` with `home = "/Users/igor"`, `shell = pkgs.fish`, and `openssh.authorizedKeys.keys = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKhG7HwYMOuzmgHg4IgHNR1B2M07W2hMhA9Kod/3O5vh" ];`.
  - `environment.shells`, `environment.variables.SHELL = "${pkgs.fish}/bin/fish"`, `programs.fish = { enable = true; useBabelfish = true; }`, and `environment.interactiveShellInit` restoring `$REX_BIN_DIR` on `PATH`.
  - `services.openssh` (key-only + `AllowStreamLocalForwarding yes`), Screen Sharing LaunchDaemon activation script, `services.tailscale.enable = true`, `power = { restartAfterPowerFailure = true; restartAfterFreeze = true; }`, `pmset -a sleep 0 disksleep 0 womp 1 tcpkeepalive 1`, `security.sudo.extraConfig = "igor ALL=(ALL) NOPASSWD: ALL";`.
  - Weekly `launchd.daemons.nix-gc` running `/nix/var/nix/profiles/default/bin/nix-collect-garbage --delete-older-than 30d` (Sunday 12:30, `ProcessType = "Background"`, `LowPriorityIO = true`, logs to `/var/log/nix-gc.log`).
  - `system.defaults`: Finder, NSGlobalDomain, loginwindow, CustomUserPreferences, and Dock pinned apps: `/Applications/Brave Browser.app/`, `/Applications/Visual Studio Code.app/`, `/Applications/Spotify.app/`, `/Applications/1Password.app/`, `/Applications/TablePro.app/`, `/Applications/Thurm.app/`, `/Applications/Rex.app/`.
- `homebrew.nix`:
  - `nix-homebrew` taps: `homebrew-core`, `homebrew-cask`, `can1357/homebrew-tap` (`omp`), `deepanshumishraa/tap` (`leaf`), `nklmilojevic/homebrew-katamaran` (`katamaran`).
  - `homebrew`: `enable = true`, `onActivation = { cleanup = "uninstall"; upgrade = true; }`, `taps = builtins.attrNames config.nix-homebrew.taps`, `brews = [ "atuin" "llama.cpp" "can1357/tap/omp" "deepanshumishraa/tap/leaf" ]`, `casks = [ "1password" "brave-browser" "cloudflare-warp" "google-chrome" "little-snitch" "lm-studio" "nklmilojevic/katamaran/katamaran" "protonvpn" "spotify" "tablepro" "visual-studio-code" "vorssaint" ]`, `masApps = {}`.
- `packages.nix`: `{ pkgs }: (import ../../modules/shared/packages/core.nix { inherit pkgs; }) ++ (import ../../modules/shared/packages/languages.nix { inherit pkgs; }) ++ (import ../../modules/shared/packages/k8s-cloud.nix { inherit pkgs; }) ++ (import ../../modules/shared/packages/ai-agents.nix { inherit pkgs; }) ++ (with pkgs; [ duti stress stable.lsp-ai bundler ]);`.
- `home.nix`: `home-manager` config (`useGlobalPkgs = true`, `backupFileExtension = "backup"`, `extraSpecialArgs = { inherit inputs; }`), importing `inputs.krewfile.homeManagerModules.krewfile`, `inputs.catppuccin.homeModules.catppuccin`, `../../modules/shared/home-manager.nix`, `../../modules/shared/programs/krewfile.nix`, `../../modules/shared/programs/rex`, `../../modules/darwin/programs/omlx`, `../../modules/darwin/programs/enklava`, `../../modules/darwin/programs/sefko`; setting `programs.ssh = { enable = true; enableDefaultConfig = false; };` (verify HM option name during Task 4 eval), `programs.fish.interactiveShellInit = lib.mkAfter ''set -gx EDITOR nvim'';`, `home.packages = pkgs.callPackage ./packages.nix {};`, `home.stateVersion = "25.05"`, `manual.manpages.enable = false`, `programs.man.generateCaches = false`.

- [ ] **Step 3: Remove superseded monolithic Darwin files & syntax-check all host files**

Delete `hosts/darwin/default.nix`, `modules/darwin/home-manager.nix`, `modules/darwin/homebrew/default.nix`, `modules/darwin/packages.nix`, and `modules/darwin/system.nix`.
Run `nix-instantiate --parse` on every `.nix` file under `hosts/netrunner/` and `hosts/mikoshi/` and `modules/darwin/mailerlite.nix`.

Expected: Exit code 0 for every file.

- [ ] **Step 4: Commit**

```bash
git add hosts/ modules/darwin/
git commit -m "feat: add per-host Netrunner and Mikoshi configurations"
```

---

### Task 4: Split Root `flake.nix` and `hosts/netrunner/flake.nix`, Lock, and Verify Both Hosts + Linux

**Files:**
- Modify: `flake.nix`
- Modify: `flake.lock`
- Create: `hosts/netrunner/flake.nix`
- Create: `hosts/netrunner/flake.lock`

**Interfaces:**
- Consumes: `hosts/mikoshi/default.nix`, `hosts/netrunner/default.nix`, `hosts/linux/default.nix`, `pkgs/omlx.nix`.
- Produces:
  - Root `flake.nix` outputs: `devShells`, `lib.sharedOverlays`, `inputs` (re-exported for sub-flake), `darwinConfigurations.Mikoshi`, `homeConfigurations.linux`.
  - `hosts/netrunner/flake.nix` outputs: `darwinConfigurations.Netrunner`.

- [ ] **Step 1: Update root `flake.nix`**

- Remove `mailerlite` and `scotty` from `inputs` and `overlays`.
- Add `flake-parts`, `enklava`, `sefko`, and `homebrew-katamaran` inputs (per Spec Section 6.1).
- Add `omlx` to `sharedOverlays`: `(final: _prev: { omlx = final.callPackage ./pkgs/omlx.nix {}; })`.
- Export `lib.sharedOverlays` and `inherit inputs;` in top-level outputs so `hosts/netrunner/flake.nix` reuses the exact pinned inputs and shared overlays.
- Replace `darwinConfigurations.Netrunner` with `darwinConfigurations.Mikoshi` importing `home-manager.darwinModules.home-manager`, `nix-homebrew.darwinModules.nix-homebrew`, and `./hosts/mikoshi`.
- Keep `homeConfigurations.linux` and `devShells.default` unchanged.

- [ ] **Step 2: Create `hosts/netrunner/flake.nix`**

Define inputs `base.url = "path:../.."`, `mailerlite` (`path:/Users/igor/.config/mailerlite/nix-config` following `base/nixpkgs` and `base/nixpkgs-stable`), and `scotty` (`github:mailerlite/scotty`).
Build `darwinConfigurations.Netrunner` using `base.inputs.darwin.lib.darwinSystem`, `pkgs = import base.inputs.nixpkgs { system = "aarch64-darwin"; overlays = base.lib.sharedOverlays ++ [ scottyOverlay ]; config.allowUnfree = true; }`, `modules = [ base.inputs.home-manager.darwinModules.home-manager base.inputs.nix-homebrew.darwinModules.nix-homebrew ./default.nix ];`, and `specialArgs = { inputs = base.inputs // { inherit mailerlite scotty; }; };`.

- [ ] **Step 3: Lock both flakes**

Stage new files with `git add -N` (so Nix git tree sees `hosts/netrunner/flake.nix` and `pkgs/omlx.nix`), then run:
- `nix flake lock` (updates root `flake.lock`, dropping `mailerlite` and `scotty` and adding `flake-parts`, `enklava`, `sefko`, `homebrew-katamaran`).
- `nix flake lock ./hosts/netrunner` (creates `hosts/netrunner/flake.lock`).

Expected: Both commands exit 0 cleanly in pure mode.

- [ ] **Step 4: Run full evaluation & drift verification checks (Review Focus 1, 2, 3, 5)**

Run verification checks via Python + `nix eval`:
1. **Review Focus 2 (No work inputs in root):** Assert `"mailerlite"` and `"scotty"` are NOT present in `flake.lock` nodes.
2. **Review Focus 3 (Mikoshi headless & config assertions):** Evaluate `.#darwinConfigurations.Mikoshi`:
   - `.system.drvPath` succeeds.
   - `config.networking.hostName == "Mikoshi"`.
   - `config.services.openssh.enable == true` and `config.services.tailscale.enable == true`.
   - `config.launchd.daemons.nix-gc` exists.
   - `config.system.defaults.dock.persistent-apps` equals the exact 7 specified apps.
   - `config.homebrew.casks` contains all 12 specified casks (`1password`, `brave-browser`, `cloudflare-warp`, `google-chrome`, `little-snitch`, `lm-studio`, `nklmilojevic/katamaran/katamaran`, `protonvpn`, `spotify`, `tablepro`, `visual-studio-code`, `vorssaint`) and `brews` contains `atuin`, `llama.cpp`, `can1357/tap/omp`, `deepanshumishraa/tap/leaf`.
   - `home-manager.users.igor.programs.fish.interactiveShellInit` does NOT contain `.1password/agent.sock` and DOES contain `EDITOR nvim` and `REX_BIN_DIR`.
   - `home-manager.users.igor.programs.git.settings.gpg.ssh.program` ends with `enklava-sign` (NOT `op-ssh-sign`).
   - `home-manager.users.igor.programs.ssh.includes` contains `.ssh/enclave.conf`.
   - `home-manager.users.igor.launchd.agents.omlx.enable == true` and `programs.sefko.enable == true`.
3. **Review Focus 1 (Zero drift on Netrunner):** Evaluate `./hosts/netrunner#darwinConfigurations.Netrunner`:
   - `.system.drvPath` succeeds.
   - Diff sorted `home.packages` names, `homebrew.brews`, `homebrew.casks`, `homebrew.masApps`, `system.defaults.dock.persistent-apps`, and `programs.git.settings` against `/tmp/netrunner-baseline.json` -> exact 0-diff match.
   - Confirm `mailerlite.autoUpdate.userConfigPath == "/Users/igor/Projects/private/nix-config/hosts/netrunner"`.
4. **Review Focus 5 (Linux unchanged):** Evaluate `.#homeConfigurations.linux.activationPackage.drvPath` -> succeeds.

If any HM/enklava/sefko option warning or error appears (e.g. `programs.ssh.enableDefaultConfig`), fix it and re-run all 4 checks until 100% green.

- [ ] **Step 5: Commit**

```bash
git add flake.nix flake.lock hosts/netrunner/flake.nix hosts/netrunner/flake.lock
git commit -m "feat: split personal root flake from Netrunner work wrapper and enable Mikoshi"
```

---

### Task 5: Update `Taskfile.yaml`, Unit Tests, and `README.md`

**Files:**
- Modify: `tests/test_company_workflow.py`
- Modify: `Taskfile.yaml`
- Modify: `README.md`

**Interfaces:**
- Consumes: root `.` (`Mikoshi`) and `./hosts/netrunner` (`Netrunner`) flake outputs from Task 4.
- Produces:
  - `Taskfile.yaml` with `FLAKE_DIR` resolved from `HOSTNAME` (`Netrunner` -> `./hosts/netrunner`, else `.`), guarded `ml-record-applied`, host-scoped `all-secrets`, and updated `update` / `update-mailerlite` / `darwin-refresh`.
  - Passing `tests/test_company_workflow.py` + `tests/test_age_key.py`.
  - Updated `README.md` documenting multi-host usage and Mikoshi one-time bootstrap steps.

- [ ] **Step 1: Write failing tests in `tests/test_company_workflow.py` (Review Focus 4)**

Update and expand `tests/test_company_workflow.py` with tests covering:
- `test_netrunner_company_build_success`: `HOSTNAME=Netrunner` runs `nix flake update mailerlite --flake ./hosts/netrunner`, `nix build ./hosts/netrunner#darwinConfigurations.Netrunner.system`, `sudo ./result/sw/bin/darwin-rebuild switch --flake ./hosts/netrunner#Netrunner`, and `ml-record-applied` (in order).
- `test_netrunner_failure_stops_workflow`: failure at each stage stops subsequent stages.
- `test_mikoshi_universal_build_skips_ml_record`: `HOSTNAME=Mikoshi` builds `.#darwinConfigurations.Mikoshi.system`, switches `.#Mikoshi`, and succeeds cleanly when `ml-record-applied` does not exist.
- `test_all_secrets_host_scoping`: `HOSTNAME=Mikoshi` runs `generate-age-key` and skips `generate-secrets` & `generate-ssh-config`; `HOSTNAME=Netrunner` runs all three.
- `test_update_does_not_report_activation`: `task update` never calls `ml-record-applied`.

- [ ] **Step 2: Run tests to verify they fail**

Run: `python3 -m unittest discover -s tests -v`
Expected: New tests in `test_company_workflow.py` FAIL against old `Taskfile.yaml`.

- [ ] **Step 3: Implement `Taskfile.yaml` updates**

- Add `FLAKE_DIR` variable (or inline shell check from `{{.HOSTNAME}}`) selecting `./hosts/netrunner` for `Netrunner` and `.` otherwise.
- Update `build`, `switch`, `darwin-refresh` to use the resolved flake path and guard `[ -x /run/current-system/sw/bin/ml-record-applied ] && /run/current-system/sw/bin/ml-record-applied || true`.
- Update `update-mailerlite` to run `nix flake update mailerlite --flake ./hosts/netrunner`.
- Update `update` to update root `flake.lock` and, when `HOSTNAME=Netrunner`, also run `nix flake update --flake ./hosts/netrunner`.
- Scope `all-secrets` so `Mikoshi` runs `generate-age-key` only while `Netrunner` runs `generate-secrets`, `generate-ssh-config`, and `generate-age-key`.

- [ ] **Step 4: Run all tests to verify they pass**

Run: `python3 -m unittest discover -s tests -v`
Expected: All tests in `test_company_workflow.py` and `test_age_key.py` PASS.

- [ ] **Step 5: Update `README.md` with multi-host docs and Mikoshi bootstrap checklist**

Document:
- Per-host layout (`Netrunner` via `./hosts/netrunner`, `Mikoshi` via `.`, `linux` via `.`).
- Mikoshi one-time bootstrap checklist:
  1. Set macOS ComputerName to `Mikoshi` (or run first `nix build .#darwinConfigurations.Mikoshi.system && sudo ./result/sw/bin/darwin-rebuild switch --flake .#Mikoshi`).
  2. Register Secure Enclave SSH/signing key with GitHub: `enklava github add --key-file ~/.ssh/id_enclave_github`.
  3. Create dedicated `Mikoshi` vault + 1Password Service Account token and save it (`chmod 600`) to `~/.config/sefko/op-service-account-token`.
  4. Push Thurm binaries from Netrunner (`thurm remote install`) and install `Rex.app` from Superlogical.
  5. Install LazyVim starter into `~/.config/nvim` if not already present.

- [ ] **Step 6: Commit**

```bash
git add Taskfile.yaml tests/test_company_workflow.py README.md
git commit -m "feat: support multi-host Taskfile workflow and document Mikoshi bootstrap"
```
