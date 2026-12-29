# Nix Configuration Repository

A multi-host Nix configuration for managing macOS (`nix-darwin` + Home Manager + Homebrew) and Linux (Home Manager) systems using Nix flakes, Taskfile, and 1Password.

---

## Structure

- **`flake.nix`**: Shared flake inputs, overlays, package sets, and system/Home Manager outputs.
- **`hosts/`**: Per-host configuration directories (each macOS host owns its own system defaults, Dock, Homebrew packages, Home Manager config, and package selection).
- **`modules/`**: Shared Darwin plumbing, program configurations, and composable package groups (`core`, `languages`, `k8s-cloud`, `ai-agents`, `workstation-extra`).
- **`pkgs/`**: Local package derivations.
- **`Taskfile.yaml`**: Convenience wrapper for building, switching, updating locks, and secret bootstrapping.

---

## Requirements

- **Nix Package Manager** (Determinate Nix recommended)
- **Taskfile** (`go-task`)
- **1Password CLI** (`op`)

### Install Taskfile
```sh
sh -c "$(curl --location https://taskfile.dev/install.sh)" -- -d -b ~/.local/bin
export PATH="$HOME/.local/bin:$PATH"
```

---

## Quick Start

1. Clone the repository:
   ```sh
   git clone https://github.com/igorhrcek/nix-config
   cd nix-config
   ```
2. Install Nix (if not already installed):
   ```sh
   task setup-nix
   ```
3. Build and apply the configuration for the current host:
   ```sh
   task universal-build
   ```

For detailed machine-specific bootstrap procedures, see [START.md](START.md).

---

## Available Tasks

### Basic Tasks
- **`task build`**: Build the configuration for the current host.
- **`task switch`**: Apply the built configuration.
- **`task universal-build`**: Build and apply the configuration in one step.
- **`task update`**: Update flake lockfile(s).
- **`task clean`**: Remove `./result` build artifacts.
- **`task edit`**: Open `flake.nix` in `$EDITOR`.
- **`task status`**: Show current `nix-darwin` status (`--dry-run`).

### Secret & Bootstrap Tasks
- **`task post-switch`**: Verify 1Password CLI login and generate host-appropriate secrets.
- **`task check-op-signin`**: Verify 1Password CLI authentication.
- **`task all-secrets`**: Generate secret files for the current host.
- **`task generate-secrets`**: Generate shell environment secrets.
- **`task generate-ssh-config`**: Generate `~/.ssh/config` from 1Password.
- **`task generate-atuin-key`**: Log in to Atuin sync interactively.
- **`task generate-age-key`**: Fetch the Age encryption key from 1Password.
- **`task install-fonts`**: Install private fonts from 1Password (macOS only).

---

## System-Specific Configurations

### macOS (Darwin)
- Uses **nix-darwin** for declarative system preferences, services, and `launchd` agents/daemons.
- Uses **Home Manager** for user packages and dotfiles.
- Uses **nix-homebrew** for declarative Homebrew taps, formulae, casks, and Mac App Store apps.

### Linux
- Uses **Home Manager** for user packages and dotfiles.

---

## Testing

```sh
python3 -m unittest discover -s tests -v
```

---

## License

MIT License

```
Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
```

---

## Acknowledgments

This configuration is inspired by various Nix community members and configurations.
