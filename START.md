# Machine Setup Guide

Host-specific bootstrap and day-to-day setup instructions for the work laptop (**Netrunner**) and remote server (**Mikoshi**).

---

## 1. Work Machine (`Netrunner`)

`Netrunner` uses the work wrapper flake at `hosts/netrunner/flake.nix`, which combines the shared root flake (`path:../..`) with the local company flake (`/Users/igor/.config/mailerlite/nix-config`) and private `scotty` input.

### Prerequisites

1. **Xcode Command Line Tools:**
   ```sh
   xcode-select --install
   ```
2. **Determinate Nix:**
   ```sh
   curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install --no-confirm
   ```
3. **GitHub access token for private work inputs (`scotty`):**
   Ensure `~/.config/nix/nix.conf` includes your GitHub token (`access-tokens = github.com=<TOKEN>`).
4. **Company Nix repo:**
   Ensure `/Users/igor/.config/mailerlite/nix-config` is present on disk (installed via company onboarding).
5. **Clone this repository & install Taskfile (if not yet installed):**
   ```sh
   git clone https://github.com/igorhrcek/nix-config ~/Projects/private/nix-config
   cd ~/Projects/private/nix-config
   sh -c "$(curl --location https://taskfile.dev/install.sh)" -- -d -b ~/.local/bin
   export PATH="$HOME/.local/bin:$PATH"
   ```
6. **Verify macOS ComputerName is `Netrunner`:**
   ```sh
   scutil --get ComputerName
   # If needed:
   sudo scutil --set ComputerName Netrunner
   sudo scutil --set LocalHostName Netrunner
   sudo scutil --set HostName Netrunner
   ```

### Initial Build & Switch

```sh
cd ~/Projects/private/nix-config
task company-build
```

`Taskfile.yaml` detects `HOSTNAME=Netrunner` and automatically:
1. Syncs `base` and updates `mailerlite` in `hosts/netrunner/flake.lock`.
2. Builds `./hosts/netrunner#darwinConfigurations.Netrunner.system`.
3. Switches via `darwin-rebuild switch --flake ./hosts/netrunner#Netrunner`.
4. Records the applied company release with `/run/current-system/sw/bin/ml-record-applied`.

### Post-Switch Setup (1Password, Secrets, Fonts, Atuin)

1. Sign in to 1Password desktop app and enable CLI + SSH Agent integration.
2. Generate secrets (`~/.config/fish/secrets.fish`, `~/.ssh/config`, `~/.config/sops/age/keys.txt`):
   ```sh
   task post-switch
   ```
3. Install private fonts from 1Password:
   ```sh
   task install-fonts
   ```
4. Set up Atuin sync:
   ```sh
   task generate-atuin-key
   ```

### Day-to-Day Commands (`Netrunner`)

- **`task company-build`** (or `ml-build`): Sync `base` + update `mailerlite`, build, switch, and record applied release.
- **`task universal-build`**: Build and switch without updating flake inputs.
- **`task update`** (or `ml-update`): Update both root `flake.lock` and `hosts/netrunner/flake.lock`.
- *Note:* Because Nix flattens `base` (`path:../..`) into `hosts/netrunner/flake.lock`, always run `task company-build` or `nix flake update base --flake ./hosts/netrunner` after pulling root `flake.lock` updates onto `Netrunner`.

---

## 2. Remote Machine (`Mikoshi`)

`Mikoshi` builds directly from the root `flake.nix` with **zero** MailerLite/work inputs or tokens required. It is configured for unattended 24/7 operation (headless SSH, Tailscale boot daemon, Screen Sharing, no sleep, `omlx` launchd server, `enklava` Secure Enclave SSH/Git signing, and `sefko` in-memory 1Password secrets).

### Prerequisites

1. **Xcode Command Line Tools (headless over SSH, no GUI dialog):**
   ```sh
   touch /tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress
   CLT_LABEL=$(softwareupdate -l | sed -n 's/^.*\* Label: \(Command Line Tools.*\)$/\1/p' | sort -V | tail -n 1)
   echo "Installing: $CLT_LABEL"
   sudo softwareupdate -i "$CLT_LABEL" --verbose
   rm -f /tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress
   ```
2. **Determinate Nix:**
   ```sh
   curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install --no-confirm
   ```
3. **Clone this repository:**
   ```sh
   git clone https://github.com/igorhrcek/nix-config ~/Projects/private/nix-config
   cd ~/Projects/private/nix-config
   ```

### Initial Build & Switch

```sh
cd ~/Projects/private/nix-config
nix build .#darwinConfigurations.Mikoshi.system
sudo ./result/sw/bin/darwin-rebuild switch --flake .#Mikoshi
```

This sets macOS `ComputerName`/`LocalHostName`/`HostName` to `Mikoshi`, installs all packages/casks/brews, enables key-only SSH, Screen Sharing, boot-time `tailscaled`, weekly `nix-gc`, `omlx`, `enklava`, and `sefko`. Subsequent updates can use `task universal-build`.

### Post-Switch Bootstrap

1. **Verify SSH hardening (important because `NOPASSWD` sudo relies on key-only SSH):**
   ```sh
   sudo sshd -T | grep -E 'passwordauthentication|kbdinteractiveauthentication|permitrootlogin|allowstreamlocalforwarding|authorizedkeys'
   ```
2. **Bring up Tailscale:**
   ```sh
   sudo tailscale up
   ```
3. **Register Mikoshi's Secure Enclave SSH & Git signing key with GitHub** (zero private keys on disk, zero GUI prompts):
   ```sh
   enklava github add --key-file ~/.ssh/id_enclave_github
   ```
4. **Configure `sefko` with a scoped 1Password Service Account** (avoids 1Password GUI prompts for unattended agents):
   - In 1Password.com, create a dedicated **`Mikoshi`** vault containing:
     - `GitHub Personal Access Token` (field: `token`)
     - `Cloudflare DNS Token` (field: `token`, scoped to `Zone:DNS:Edit` on `igor.fail`)
   - Create a 1Password Service Account scoped **only** to the `Mikoshi` vault.
   - Save the token without putting it in shell history:
     ```sh
     mkdir -p ~/.config/sefko
     (umask 077; read -rs -p "OP Service Account Token: " tok; printf '%s' "$tok" > ~/.config/sefko/op-service-account-token; echo)
     ```
5. **Terminal apps (`Rex.app` & `Thurm.app`):**
   - `rex-app` (Homebrew cask) is installed automatically during switch.
   - Install `Thurm.app` manually from [Thurm.dmg](https://github.com/nklmilojevic/thurm/releases/latest/download/Thurm.dmg) (or [Thurm-tip.dmg](https://github.com/nklmilojevic/thurm/releases/download/tip/Thurm-tip.dmg)), then run **Thurm > Integrations > Install Command-Line Tool**. `programs.thurm` keeps `package = null` so the app owns `thurm`/`thurmd` while declaratively persisting `[tailscale]` in `~/.config/thurm/config.toml`.
6. **Browser automation (`anomalyco/browse`):**
   - Nix installs `browse`, runs the relay daemon via `launchd` (`ai.opencode.browse.relay`, listening on `0.0.0.0:19988` for local and Tailscale browsers while keeping the HTTP API on `127.0.0.1`), and wires the `browse` MCP server into Antigravity CLI, Claude Code, Codex, VS Code, LM Studio, and OMP.
   - Install the **OpenCode Browse** extension in your Chromium browser (on Mikoshi and/or Netrunner), then pair it by running:
     ```sh
     browse pair
     ```
     (For a remote browser on Netrunner over Tailscale, enter Mikoshi's Tailscale address / MagicDNS name and the one-time pairing code under **Connect an agent on another computer** in the extension. Avoid running `browse install`—it would copy a self-updating binary into `~/.local/bin/browse`.)
7. **HTTPS reverse proxy (`*.igor.fail`) & DDEV over Tailscale:**
   - In Cloudflare DNS for `igor.fail`, create a wildcard `A` record `*` → Mikoshi's Tailscale IP (`tailscale ip -4`) with **Proxy status: DNS only (grey cloud)**.
   - Ensure `Cloudflare DNS Token` (field: `token`) is in your 1Password **`Mikoshi`** vault; `org.nixos.caddy` fetches `CLOUDFLARE_API_TOKEN` in memory from `sefko` at startup (no plaintext token on disk).
   - Initialize `mkcert`'s local CA and DDEV globals once (DDEV stays on `127.0.0.1:80/443`, while Caddy binds Mikoshi's Tailscale IP on `:80/:443/:8026`; macOS Keychain trust in `mkcert -install` can be ignored headless since Caddy serves Let's Encrypt TLS):
     ```sh
     mkcert -install || true
     ddev config global --project-tld=igor.fail --router-bind-all-interfaces=false
     ```
   - Expose plain `docker compose` apps with `caddy-route add <subdomain> <port>` (e.g. `caddy-route add myapp 3000` → `https://myapp.igor.fail`). `https://omlx.igor.fail` is pre-wired to oMLX (`127.0.0.1:8000`), and all unmatched `*.igor.fail` hosts automatically route to DDEV.
8. **LazyVim & optional secrets:**
   - Clone the LazyVim starter into `~/.config/nvim` if not already present (`neovim` and all LazyVim CLI dependencies are installed declaratively).
   - Optionally fetch Age key (`task all-secrets` on `Mikoshi` runs only `generate-age-key` and skips `secrets.fish` / `~/.ssh/config`), install private fonts (`task install-fonts`), and log in to Atuin (`task generate-atuin-key`).

### Day-to-Day Commands (`Mikoshi`)

- **`task universal-build`**: Build `.#darwinConfigurations.Mikoshi.system` and switch.
- **`task update`**: Update root `flake.lock`.
