# Multi-Host Refactor & Mikoshi (Mac Mini M5 Pro) Design

**Date:** 2026-12-28
**Hosts:** `Netrunner` (work MacBook Pro), `Mikoshi` (personal Mac Mini M5 Pro remote LLM/dev server), `linux` (Home Manager)

---

## 1. Intent & Why

Add a second Apple Silicon macOS host (`Mikoshi`, Mac Mini M5 Pro) as an always-on personal remote LLM and development server (running `omlx`, LM Studio, `llama.cpp`, Claude Code, Codex, Antigravity CLI, OMP, accessed remotely via Thurm daemon and Rex), while keeping the existing work laptop (`Netrunner`) 100% unchanged in effective configuration, packages, Homebrew apps, and MailerLite workflow.

The current repository hardcodes a single Darwin host (`Netrunner`), mixes MailerLite work inputs (`path:/Users/igor/.config/mailerlite/nix-config` and private `github:mailerlite/scotty`) into the root `flake.nix`, and bundles system defaults, Dock, Homebrew, and ~90 packages into monolithic files. Refactoring to explicit per-host configurations makes each machine easy to read, reason about, and evolve independently.

---

## 2. Goals, Non-Goals, and Anti-Goals

### Goals
- **Zero drift on `Netrunner`:** Effective nix-darwin settings, Dock, Touch ID, 1Password SSH agent/signing, Homebrew taps/brews/casks/MAS apps, Nix packages, and `task company-build` / MailerLite auto-updater remain identical.
- **Clean personal builds on `Mikoshi`:** Building `Mikoshi` from the root flake requires **zero** MailerLite paths, private work repos, or work GitHub tokens.
- **Per-host ownership of system & user config:** Each host owns its own `system.nix` (Dock, macOS defaults, shells, user/remote settings), `homebrew.nix`, `home.nix`, and package selection.
- **Unattended 24/7 operation on `Mikoshi`:** Headless AI agents (`claude-code`, `codex`, `antigravity-cli`, `omp`) can push/sign Git commits and access 1Password-backed CLI secrets at 2 AM with **no 1Password GUI prompts** and **no plaintext private SSH keys on disk**, using `enklava` (Secure Enclave) and `sefko` (in-memory 1Password Service Account agent).

### Non-Goals
- Changing `homeConfigurations.linux` behavior (must continue evaluating identically).
- Migrating `Netrunner` to `enklava` or `sefko` (`Netrunner` keeps its current 1Password SSH agent and `op-ssh-sign`).
- Automating one-time interactive bootstrap steps on `Mikoshi` (registering the Secure Enclave key with GitHub, creating the 1Password Service Account token file, pushing Thurm binaries from `Netrunner`, installing `Rex.app` directly from Superlogical, cloning LazyVim starter config). These are documented as a short bootstrap checklist in `README.md`.

### Anti-Goals
- Leaving `mailerlite` or `scotty` in the root `flake.nix` where Nix input resolution would fail on `Mikoshi`.
- Letting shared `fish` or `git` modules force 1Password desktop socket / GUI signing on `Mikoshi`.
- Breaking `Taskfile.yaml` or `tests/test_company_workflow.py` on `Netrunner`.

---

## 3. Constraints

- **Nix version:** Determinate Nix 3.x (Nix 2.36.1); `nix.enable = false` on Darwin because Determinate Nix owns `/etc/nix/nix.conf` and the daemon.
- **Pure flake evaluation:** Both `Mikoshi` and `Netrunner` must evaluate and build purely without `--impure`.
- **Sub-flake parent reference:** Verified on Determinate Nix 3.26.0 (Nix 2.36.1) that a sub-flake at `hosts/netrunner/flake.nix` inside a Git repo cleanly references the root flake via `base.url = "path:../.."` with no `narHash` feedback loop and pure evaluation.
- **User account:** `igor` (`/Users/igor`) on both Macs.
- **macOS version on `Mikoshi`:** macOS 26+ (required by `enklava` / `sc_auth` Secure Enclave identities; standard on M5 Pro).

---

## 4. Approaches Considered

1. **Single root `flake.nix` with `isRemote` flags** (the `nklmilojevic/nix-config` pattern)
   - *Trade-offs:* Simple for two near-identical personal Macs, but fails here because root `flake.nix` contains local `path:/Users/igor/.config/mailerlite/nix-config` and private `github:mailerlite/scotty` inputs that do not exist on `Mikoshi`. Also keeps Dock, Homebrew casks, and system defaults entangled behind conditionals.
2. **Single root `flake.nix` with `--override-input` in `Taskfile.yaml` on `Mikoshi`**
   - *Trade-offs:* Keeps one `flake.lock`, but breaks raw `nix build .#darwinConfigurations.Mikoshi.system` and `nix flake update` on `Mikoshi`.
3. **Clean root `flake.nix` + thin `hosts/netrunner/flake.nix` work wrapper + per-host directories (Chosen)**
   - *Trade-offs:* Introduces a second small `flake.lock` under `hosts/netrunner/` (tracking only `mailerlite` and `scotty`, following all other pins from `base`). In return, root `flake.nix` has zero work dependencies, `Mikoshi` builds and updates cleanly anywhere, and every host explicitly declares its own system, Homebrew, Home Manager, and package lists.

---

## 5. Architecture & File Layout

```text
flake.nix                                    # Shared/personal flake: Mikoshi, linux, shared overlays & inputs (NO mailerlite/scotty)
flake.lock                                   # Shared/personal lockfile
Taskfile.yaml                                # Auto-selects flake path by HOSTNAME; guards ml-record-applied
README.md                                    # Updated usage + Mikoshi bootstrap checklist

pkgs/
  omlx.nix                                   # omlx release wheel derivation (Apple Silicon)

hosts/
  netrunner/
    flake.nix                                # Thin work wrapper: base = path:../.., mailerlite, scotty -> darwinConfigurations.Netrunner
    flake.lock                               # Locks mailerlite + scotty (follows base inputs)
    default.nix                              # Netrunner entry point
    system.nix                               # Netrunner Dock, macOS defaults, Touch ID, 1Password SSH launchd, shells/user
    homebrew.nix                             # Netrunner nix-homebrew taps, brews, casks, masApps (unchanged)
    home.nix                                 # Netrunner HM config, 1Password SSH/Git, krewfile, full package set
  mikoshi/
    default.nix                              # Mikoshi entry point
    system.nix                               # Mikoshi hostname, remote SSH/Tailscale/Screen Sharing/pmset/NOPASSWD sudo, Dock, macOS defaults, shells/user
    homebrew.nix                             # Mikoshi nix-homebrew taps (incl. katamaran), brews, casks
    home.nix                                 # Mikoshi HM config, enklava, sefko, omlx, rex, krewfile, selected package groups
  linux/
    default.nix                              # Unchanged

modules/
  darwin/
    common.nix                               # Shared Darwin plumbing: nix.enable = false, hostPlatform, stateVersion = 5, docs workaround, nix-maintenance
    mailerlite.nix                           # Work-only module (userConfigPath -> .../hosts/netrunner)
    nix-maintenance.nix                      # Existing launchd optimise + direnv pruning
    programs/
      1password-agent/                       # Netrunner-only: agent.toml + fish SSH_AUTH_SOCK export
      enklava/default.nix                    # Mikoshi: Secure Enclave SSH + Git signing
      sefko/default.nix                      # Mikoshi: in-memory 1Password Service Account secret agent
      omlx/default.nix                       # Mikoshi: uv tool install + launchd daemon (ai.omlx.server)
  shared/
    home-manager.nix                         # Shared HM program imports + catppuccin
    packages/
      default.nix                            # Aggregates all groups (used by Netrunner & Linux)
      core.nix                               # Core shell, editors (neovim/LazyVim deps), git/lazygit, networking, nix tools, 1Password CLI, sops/age
      languages.nix                          # Go, PHP 8.4 + Composer, Python 3.14 + llm pkgs, uv, mise, Bun, Node 22, Rustup, Hugo, LuaRocks
      k8s-cloud.nix                          # kubectl, krew, helm, helmfile, sofka, talosctl, talhelper, fluxcd, skaffold, stern, kubecolor, kubecm, kustomize, kubeconform, opentofu, terraform, awscli2, gcloud, steampipe, docker, lazydocker
      ai-agents.nix                          # claude-code, codex, antigravity-cli
      workstation-extra.nix                  # android-tools, postgresql_16, redis, ngrok, zulu (Netrunner/Linux only)
    programs/
      krewfile.nix                           # Shared krewfile Home Manager config (indexes + all plugins incl. rook-ceph)
      rex/default.nix                        # Fish interactiveShellInit restoring $REX_BIN_DIR first on PATH
      fish/default.nix                       # Shared fish config (SSH_AUTH_SOCK moved to 1password-agent; EDITOR overridable per host)
      git/default.nix                        # Shared git config (signing.key & gpg.ssh.program use lib.mkDefault)
      ... (existing shared program modules unchanged)
```

---

## 6. Component Details

### 6.1 Root `flake.nix` vs `hosts/netrunner/flake.nix`
- **Root `flake.nix`:**
  - Keeps: `nixpkgs`, `nixpkgs-stable`, `flake-utils`, `catppuccin`, `home-manager`, `darwin`, `nix-homebrew`, `homebrew-core`, `homebrew-cask`, `homebrew-bundle`, `sofka`, `ddev`, `hetzner_k3s`, `omp`, `leaf`, `krewfile`, `talhelper`, `talosctl`, `claude-code`.
  - Removes: `mailerlite`, `scotty`.
  - Adds:
    - `flake-parts` (`inputs.nixpkgs-lib.follows = "nixpkgs"`) — shared input for `enklava`.
    - `enklava` (`github:nklmilojevic/enklava`, follows `nixpkgs`, `flake-parts`, `home-manager`).
    - `sefko` (`github:nklmilojevic/sefko`, follows `nixpkgs`, `home-manager`).
    - `homebrew-katamaran` (`github:nklmilojevic/homebrew-katamaran`, `flake = false`).
  - Overlays (`lib.sharedOverlays`): All existing shared overlays (excluding `scotty`) plus `omlx` from `./pkgs/omlx.nix`.
  - Exposes: `devShells`, `lib.sharedOverlays`, `inputs` (or helper/attributes consumed by `hosts/netrunner/flake.nix`), `darwinConfigurations.Mikoshi`, `homeConfigurations.linux`.
- **`hosts/netrunner/flake.nix`:**
  - Inputs:
    - `base.url = "path:../.."`
    - `mailerlite` (`path:/Users/igor/.config/mailerlite/nix-config`, `nixpkgs.follows = "base/nixpkgs"`, `nixpkgs-stable.follows = "base/nixpkgs-stable"`)
    - `scotty.url = "github:mailerlite/scotty"` (no follows, matching current `flake.nix` comment)
  - Builds `darwinConfigurations.Netrunner` using `base`'s inputs & `base.lib.sharedOverlays` plus the `scotty` overlay, passing `specialArgs = { inputs = base.inputs // { inherit mailerlite scotty; }; }` so existing Netrunner modules read `inputs.*` identically.

### 6.2 `Netrunner` Host (`hosts/netrunner/`)
- **`system.nix`:** Exact contents of current `modules/darwin/system.nix` minus the shared plumbing moved to `modules/darwin/common.nix`. Keeps Touch ID + `reattach`, `com.1password.SSH_AUTH_SOCK.plist`, Netrunner's Dock (tilesize 56, all 16 persistent apps), Finder, NSGlobalDomain, Trackpad, Clock, CustomUserPreferences, `users.users.igor`, and Fish shell.
- **`homebrew.nix`:** Exact contents of current `modules/darwin/homebrew/default.nix` (same taps, brews, ~45 casks, 9 MAS apps).
- **`home.nix`:** Imports `../../modules/shared/home-manager.nix`, `../../modules/shared/programs/krewfile.nix`, `../../modules/darwin/programs/1password-agent`. Packages = all groups from `modules/shared/packages` + `[ duti mas stress stable.lsp-ai bundler scotty ]`.
- **`modules/darwin/programs/1password-agent/default.nix`:** Keeps `agent.toml` AND adds `programs.fish.interactiveShellInit = ''set -gx SSH_AUTH_SOCK $HOME/.1password/agent.sock'';` (moved from shared `fish/default.nix`).
- **`modules/darwin/mailerlite.nix`:** Updates `mailerlite.autoUpdate.userConfigPath = "/Users/${user}/Projects/private/nix-config/hosts/netrunner";` and imports Netrunner's package list (instead of the removed `modules/darwin/packages.nix`) when deduplicating `mlPackages`.

### 6.3 `Mikoshi` Host (`hosts/mikoshi/`)
- **`system.nix`:**
  - `networking = { hostName = "Mikoshi"; localHostName = "Mikoshi"; computerName = "Mikoshi"; };`
  - `system.primaryUser = "igor";`
  - `users.users.igor = { home = "/Users/igor"; shell = pkgs.fish; openssh.authorizedKeys.keys = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKhG7HwYMOuzmgHg4IgHNR1B2M07W2hMhA9Kod/3O5vh" ]; };`
  - `environment.shells`, `environment.variables.SHELL = "${pkgs.fish}/bin/fish"`, `programs.fish = { enable = true; useBabelfish = true; }`.
  - `environment.interactiveShellInit`: restores `$REX_BIN_DIR` to the front of `PATH` in bash/zsh (for Rex terminals).
  - Remote services:
    - `services.openssh` enabled with key-only auth (`PasswordAuthentication no`, `KbdInteractiveAuthentication no`, `PubkeyAuthentication yes`, `PermitRootLogin no`, `AllowStreamLocalForwarding yes` for `thurmd`).
    - macOS Screen Sharing LaunchDaemon enabled via `system.activationScripts.launchd.text` (`com.apple.screensharing`).
    - `services.tailscale.enable = true` (boot-time `tailscaled` LaunchDaemon — no GUI `tailscale-app` cask).
    - `power = { restartAfterPowerFailure = true; restartAfterFreeze = true; };` + activation script `pmset -a sleep 0 disksleep 0 womp 1 tcpkeepalive 1`.
    - `security.sudo.extraConfig = "igor ALL=(ALL) NOPASSWD: ALL";` (no Touch ID over SSH).
    - **Scheduled Nix GC (builder call):** Weekly `launchd.daemons.nix-gc` running `/nix/var/nix/profiles/default/bin/nix-collect-garbage --delete-older-than 30d` (Sundays 12:30, before `nix-optimise` at 13:00), because `Mikoshi` does not run `mailerlite.autoUpdate`'s weekly GC. `Netrunner` stays untouched.
  - Mikoshi `system.defaults`: Finder, NSGlobalDomain, loginwindow, CustomUserPreferences, and Dock pinned apps:
    - `/Applications/Brave Browser.app/`
    - `/Applications/Visual Studio Code.app/`
    - `/Applications/Spotify.app/`
    - `/Applications/1Password.app/`
    - `/Applications/TablePro.app/`
    - `/Applications/Thurm.app/`
    - `/Applications/Rex.app/`
- **`homebrew.nix`:**
  - `nix-homebrew`: `enable = true; user = "igor"; mutableTaps = true;` with taps:
    - `"homebrew/homebrew-core" = inputs.homebrew-core;`
    - `"homebrew/homebrew-cask" = inputs.homebrew-cask;`
    - `"can1357/homebrew-tap" = inputs.omp;`
    - `"deepanshumishraa/tap" = inputs.leaf;`
    - `"nklmilojevic/homebrew-katamaran" = inputs.homebrew-katamaran;`
  - `homebrew`: `enable = true; onActivation = { cleanup = "uninstall"; upgrade = true; };` *(builder call: mirrors `Netrunner`; manually installed apps like `Thurm.app` and `Rex.app` are unaffected by Brewfile cleanup)*.
  - `brews`: `atuin`, `llama.cpp`, `can1357/tap/omp`, `deepanshumishraa/tap/leaf`.
  - `casks`: `1password`, `brave-browser`, `cloudflare-warp`, `google-chrome`, `little-snitch`, `lm-studio`, `nklmilojevic/katamaran/katamaran`, `protonvpn`, `spotify`, `tablepro`, `visual-studio-code`, `vorssaint`.
  - `masApps = {};`
- **`home.nix`:**
  - Imports:
    - `../../modules/shared/home-manager.nix`
    - `../../modules/shared/programs/krewfile.nix`
    - `../../modules/shared/programs/rex`
    - `../../modules/darwin/programs/omlx`
    - `../../modules/darwin/programs/enklava`
    - `../../modules/darwin/programs/sefko`
  - Packages: `core` + `languages` + `k8s-cloud` + `ai-agents` + Darwin CLI extras (`duti`, `stress`, `stable.lsp-ai`, `bundler`).
  - **SSH config ownership (builder call):** Enable `programs.ssh.enable = true;` (with `enableDefaultConfig = false` if required by HM) in `hosts/mikoshi/home.nix` so `enklava` automatically adds `Include ~/.ssh/enclave.conf` into `~/.ssh/config` and unattended `git push` works out of the box.
  - **`$EDITOR` override (builder call):** Override `EDITOR` to `nvim` in `hosts/mikoshi/home.nix` (`programs.fish.interactiveShellInit` via `lib.mkAfter`) so remote SSH/Thurm/Rex sessions don't hang waiting on `code -w`, while `Netrunner` and `linux` keep `code -w`.
  - `neovim` + LazyVim CLI dependencies (`ripgrep`, `fd`, `tree-sitter`, `lazygit`, `git`) are provided via `core.nix`; `~/.config/nvim` stays unmanaged for LazyVim.
  - `Thurm` & `Rex`: `Thurm` binaries pushed from `Netrunner` via `thurm remote install`; `Rex.app` installed manually from Superlogical (documented in `README.md` bootstrap checklist).
- **Headless auth & LLM modules on Mikoshi:**
  - **`modules/darwin/programs/enklava/default.nix`:**
    - `programs.enklava.enable = true;`
    - `identities.github = { keyFile = "~/.ssh/id_enclave_github"; label = "github-enclave"; hosts = [ "github.com" ]; };` (default `protection = "none"`, zero prompts at 2 AM).
    - `ssh.configFile = ".ssh/enclave.conf";`
    - `git = { signingIdentity = "github"; principals = [ "igor@hrcek.rs" ]; extraAllowedSigners = [ "igor@hrcek.rs ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKhG7HwYMOuzmgHg4IgHNR1B2M07W2hMhA9Kod/3O5vh" ]; };`
  - **`modules/darwin/programs/sefko/default.nix`:**
    - `programs.sefko.enable = true;`
    - `serviceAccountTokenFile = "${config.home.homeDirectory}/.config/sefko/op-service-account-token";`
    - `secrets.github = { ref = "op://Mikoshi/GitHub Personal Access Token/token"; env = "GH_TOKEN"; validate.url = "https://api.github.com/user"; };`
    - `wrappers.gh = { package = pkgs.gh; secret = "github"; bypassEnv = [ "GITHUB_TOKEN" ]; };`
  - **`modules/darwin/programs/omlx/default.nix` + `pkgs/omlx.nix`:**
    - Packaged `omlx` Apple Silicon wheel installed into `~/.local/share/uv/tools` via `uv tool install --force --managed-python` during Home Manager activation, supervised by `launchd.agents.omlx` (`Label = "ai.omlx.server"`, `omlx serve --host 127.0.0.1`, `RunAtLoad = true`, `KeepAlive = true`).

### 6.4 `Taskfile.yaml` & Tests
- Add `FLAKE_DIR` resolution in `Taskfile.yaml`: `./hosts/netrunner` when `HOSTNAME == "Netrunner"`, otherwise `.`.
- `build`: builds `{{.FLAKE_DIR}}#darwinConfigurations.{{.HOSTNAME}}.system`.
- `switch`: switches to `{{.FLAKE_DIR}}#{{.HOSTNAME}}`, and runs `/run/current-system/sw/bin/ml-record-applied` **only if** that executable exists.
- `darwin-refresh`: switches to `{{.FLAKE_DIR}}#{{.HOSTNAME}}`, guarding `ml-record-applied`.
- `update`: updates root `flake.lock` (and if `HOSTNAME == "Netrunner"`, also updates `hosts/netrunner/flake.lock`).
- `update-mailerlite`: runs `nix flake update mailerlite --flake ./hosts/netrunner`.
- **Host-scoped secret tasks (builder call):** On `Mikoshi`, `all-secrets` / `post-switch` skip `generate-secrets` (which writes `GITHUB_TOKEN` to `secrets.fish` and would bypass `sefko`) and `generate-ssh-config` (which would conflict with HM-managed `~/.ssh/config` + `enklava`), running only `generate-age-key`. `Netrunner` keeps all three (`generate-secrets`, `generate-ssh-config`, `generate-age-key`).
- Update `tests/test_company_workflow.py` to match the updated `Taskfile.yaml` (and add a test verifying `Mikoshi` builds from `.` and skips `ml-record-applied`).

---

## 7. Left to the Builder / Implementation Plan

- Exact pinning hashes in `flake.lock`, `hosts/netrunner/flake.lock`, and `pkgs/omlx.nix` (fetch latest verified release hash or match `0.8.9` from `jundot/omlx`).
- Exact formatting / Nix file style and minor helper factoring inside `modules/shared/packages/`.
- Verification commands:
  - Evaluate and build `darwinConfigurations.Mikoshi.system` from root `.` (proving zero dependency on `mailerlite`/`scotty`).
  - Evaluate and build `darwinConfigurations.Netrunner.system` from `./hosts/netrunner` and compare evaluated `home.packages`, `homebrew.brews`, `homebrew.casks`, `homebrew.masApps`, and `system.defaults` against the pre-refactor baseline to verify zero unintended drift.
  - Evaluate `homeConfigurations.linux.activationPackage`.
  - Run `python3 -m unittest discover -s tests`.
