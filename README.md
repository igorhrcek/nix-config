# Nix Configuration Repository

Multi-host Nix configuration managing macOS (`nix-darwin` + Home Manager + Homebrew) and Linux (Home Manager) machines.

---

## Hosts & Flake Layout

| Host | Flake | Role |
|------|-------|------|
| `Netrunner` | `./hosts/netrunner` (`hosts/netrunner/flake.nix`) | Work MacBook Pro (wraps shared root flake + MailerLite & Scotty) |
| `Mikoshi` | `.` (root `flake.nix`) | Personal Mac Mini M5 Pro remote LLM & dev server (zero work dependencies) |
| `linux` | `.` (root `flake.nix`) | Linux Home Manager configuration |

Each macOS host directory (`hosts/netrunner/`, `hosts/mikoshi/`) owns its own `system.nix` (Dock, macOS defaults, shells, remote/workstation settings), `homebrew.nix`, `home.nix`, and `packages.nix`. Shared packages live in `modules/shared/packages/` and shared Darwin plumbing in `modules/darwin/common.nix`.

---

## Daily Usage

`Taskfile.yaml` automatically selects the right flake (`./hosts/netrunner` on `Netrunner`, `.` on `Mikoshi`) from `scutil --get ComputerName`:

- **`task universal-build`**: Build and switch the current machine.
- **`task company-build`** *(Netrunner)*: Sync `base` with root `flake.lock`, update the `mailerlite` input, build, switch, and record the applied release.
- **`task build`** / **`task switch`**: Build or apply separately.
- **`task update`**: Update root `flake.lock` (and `hosts/netrunner/flake.lock` on `Netrunner`). Because Nix flattens `base` (`path:../..`) into `hosts/netrunner/flake.lock`, run `task company-build` or `nix flake update base --flake ./hosts/netrunner` after pulling root `flake.lock` updates onto `Netrunner`.
- **`task clean`**: Remove `./result`.

---

## Mikoshi One-Time Bootstrap Checklist

1. **Install Determinate Nix & clone this repo** (on `Mikoshi`, no MailerLite repo or work GitHub token required):
   ```sh
   git clone https://github.com/igorhrcek/nix-config ~/Projects/private/nix-config
   cd ~/Projects/private/nix-config
   ```
   Install Determinate Nix if not yet installed:
   ```sh
   curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install --no-confirm
   ```
2. **Initial build & switch** (sets macOS hostname/ComputerName to `Mikoshi` and enables SSH, Tailscale daemon, Screen Sharing, `omlx`, `enklava`, and `sefko`):
   ```sh
   nix build .#darwinConfigurations.Mikoshi.system
   sudo ./result/sw/bin/darwin-rebuild switch --flake .#Mikoshi
   ```
   Subsequent updates can use `task universal-build`.
3. **Register Mikoshi's Secure Enclave SSH & Git signing key with GitHub** (zero private key on disk, zero GUI prompts):
   ```sh
   enklava github add --key-file ~/.ssh/id_enclave_github
   ```
4. **Configure `sefko` for headless 1Password secrets**:
   - Create a dedicated `Mikoshi` vault in 1Password containing `GitHub Personal Access Token` (field: `token`).
   - Create a 1Password Service Account scoped **only** to the `Mikoshi` vault.
   - Save the Service Account token on `Mikoshi`:
     ```sh
     mkdir -p ~/.config/sefko
     printf '%s' '<YOUR_OP_SERVICE_ACCOUNT_TOKEN>' > ~/.config/sefko/op-service-account-token
     chmod 600 ~/.config/sefko/op-service-account-token
     ```
5. **Install terminal apps**:
   - From `Netrunner`, push Thurm binaries to `Mikoshi`: `thurm remote install`
   - Install **Rex.app** from Superlogical into `/Applications/Rex.app`.
6. **LazyVim**:
   - Clone the LazyVim starter into `~/.config/nvim` if not already present (`neovim` and all LazyVim CLI dependencies are installed declaratively).

---

## Testing

```sh
python3 -m unittest discover -s tests -v
```
