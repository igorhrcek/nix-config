{
  config,
  lib,
  pkgs,
  ...
}: let
  nixBin = "/nix/var/nix/profiles/default/bin";
  hostName = "Mikoshi";
  user = "igor";
  homeDir = "/Users/${user}";
  sefkoPkg = config.home-manager.users.${user}.programs.sefko.package;
in {
  networking = {
    inherit hostName;
    localHostName = hostName;
    computerName = hostName;
  };

  system.primaryUser = user;

  users.users.${user} = {
    home = "/Users/${user}";
    shell = pkgs.fish;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKhG7HwYMOuzmgHg4IgHNR1B2M07W2hMhA9Kod/3O5vh"
    ];
  };

  # Remote Login (SSH) for Thurm remote workspaces and headless management.
  # AllowStreamLocalForwarding is required for thurmd sockets.
  services.openssh = {
    enable = true;
    extraConfig = ''
      PasswordAuthentication no
      KbdInteractiveAuthentication no
      PubkeyAuthentication yes
      PermitRootLogin no
      AllowStreamLocalForwarding yes
    '';
  };

  # Native macOS Screen Sharing over LAN/Tailscale.
  system.activationScripts.launchd.text = lib.mkAfter ''
    launchctl enable system/com.apple.screensharing
    launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist 2>/dev/null || true
  '';

  # Boot-time tailscaled daemon so Mikoshi rejoins Tailscale before GUI login.
  services.tailscale.enable = true;

  # Workaround for nix-darwin#1915: Tailscale >= 1.104 opens /etc/resolver/ts.net
  # via Go os.Root (openat), which rejects nix-darwin's symlink into /nix/store
  # ("openat ts.net: path escapes from parent"). Let tailscaled manage it directly.
  environment.etc."resolver/ts.net".enable = lib.mkForce false;

  # Keep the remote server awake and recover cleanly after power loss.
  power = {
    restartAfterPowerFailure = true;
    restartAfterFreeze = true;
  };

  system.activationScripts.power.text = lib.mkAfter ''
    pmset -a sleep 0 disksleep 0 powernap 0 womp 1 tcpkeepalive 1
  '';

  # Raise Apple Silicon Metal wired memory cap (default ~17.8 GB on 24 GB RAM)
  # so oMLX can run larger local models without paging/throttling.
  launchd.daemons.iogpu-wired-limit = {
    command = "/usr/sbin/sysctl -w iogpu.wired_limit_mb=20480";
    serviceConfig = {
      RunAtLoad = true;
    };
  };

  # Boot-time headless daemons (run as igor before any GUI login).
  launchd.daemons.omlx = {
    serviceConfig = {
      Label = "ai.omlx.server";
      UserName = user;
      GroupName = "staff";
      ProgramArguments = [
        "${homeDir}/.local/bin/omlx"
        "serve"
        "--host"
        "127.0.0.1"
      ];
      EnvironmentVariables = {
        HOME = homeDir;
        OMLX_SUPERVISED = "launchd";
        OMLX_NIX_WHEEL = pkgs.omlx.wheel;
        PATH = "${homeDir}/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin";
      };
      ProcessType = "Interactive";
      RunAtLoad = true;
      KeepAlive = true;
      WorkingDirectory = homeDir;
      StandardOutPath = "${homeDir}/Library/Logs/omlx/omlx.log";
      StandardErrorPath = "${homeDir}/Library/Logs/omlx/omlx.log";
      ThrottleInterval = 30;
    };
  };

  launchd.daemons.sefko = {
    script = ''
      mkdir -p ${homeDir}/.local/state/sefko
      chmod 700 ${homeDir}/.local/state/sefko
      exec ${sefkoPkg}/bin/sefko agent \
        --config ${homeDir}/.config/sefko/config.toml \
        --socket ${homeDir}/.local/state/sefko/agent.sock
    '';
    serviceConfig = {
      UserName = user;
      GroupName = "staff";
      EnvironmentVariables = {
        HOME = homeDir;
        NIX_SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
      };
      ProcessType = "Interactive";
      RunAtLoad = true;
      KeepAlive = {
        SuccessfulExit = false;
      };
      WorkingDirectory = homeDir;
      ThrottleInterval = 10;
    };
  };

  launchd.daemons.browse = {
    serviceConfig = {
      Label = "ai.opencode.browse.relay";
      UserName = user;
      GroupName = "staff";
      ProgramArguments = [
        "${pkgs.browse}/bin/browse"
        "serve"
      ];
      EnvironmentVariables = {
        HOME = homeDir;
        OPENCODE_BROWSER_AUTO_UPDATE = "off";
        PATH = "${homeDir}/.nix-profile/bin:/run/current-system/sw/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin";
      };
      ProcessType = "Background";
      RunAtLoad = true;
      KeepAlive = true;
      WorkingDirectory = homeDir;
      StandardOutPath = "${homeDir}/Library/Logs/browse/relay.log";
      StandardErrorPath = "${homeDir}/Library/Logs/browse/relay.log";
      ThrottleInterval = 10;
    };
  };

  # Touch ID does not work over SSH; pubkey SSH + Tailscale ACLs are the perimeter.
  security.sudo.extraConfig = ''
    ${user} ALL=(ALL) NOPASSWD: ALL
  '';

  # Weekly garbage collection (Mikoshi does not run MailerLite's auto-updater GC).
  launchd.daemons.nix-gc = {
    command = "${nixBin}/nix-collect-garbage --delete-older-than 30d";
    serviceConfig = {
      RunAtLoad = false;
      ProcessType = "Background";
      LowPriorityIO = true;
      StartCalendarInterval = [
        {
          Weekday = 0;
          Hour = 12;
          Minute = 30;
        }
      ];
      StandardOutPath = "/var/log/nix-gc.log";
      StandardErrorPath = "/var/log/nix-gc.log";
    };
  };

  # Daily pull-and-rebuild from main (skips if working tree has local changes).
  launchd.user.agents.nix-auto-update = let
    autoUpdateScript = pkgs.writeShellScript "mikoshi-nix-auto-update" ''
      set -euo pipefail
      export PATH="${nixBin}:/run/current-system/sw/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
      repo="/Users/${user}/Projects/private/nix-config"

      echo "=== $(/bin/date '+%F %T') starting nix-auto-update ==="
      if [ ! -d "$repo/.git" ]; then
        echo "Repo not found at $repo; skipping."
        exit 0
      fi

      cd "$repo"
      if ! ${pkgs.git}/bin/git diff --quiet || ! ${pkgs.git}/bin/git diff --cached --quiet; then
        echo "Working tree has uncommitted changes; skipping."
        exit 0
      fi

      ${pkgs.git}/bin/git pull --ff-only
      ${nixBin}/nix build .#darwinConfigurations.Mikoshi.system
      /usr/bin/sudo ./result/sw/bin/darwin-rebuild switch --flake .#Mikoshi
      echo "=== $(/bin/date '+%F %T') nix-auto-update complete ==="
    '';
  in {
    command = "${autoUpdateScript}";
    serviceConfig = {
      RunAtLoad = false;
      ProcessType = "Background";
      LowPriorityIO = true;
      StartCalendarInterval = [
        {
          Hour = 4;
          Minute = 0;
        }
      ];
      StandardOutPath = "/Users/${user}/Library/Logs/nix-auto-update.log";
      StandardErrorPath = "/Users/${user}/Library/Logs/nix-auto-update.log";
    };
  };

  system.defaults = {
    dock = {
      minimize-to-application = true;
      show-process-indicators = true;
      show-recents = false;
      static-only = false;
      showhidden = false;
      tilesize = 48;
      persistent-apps = [
        "/Applications/Brave Browser.app/"
        "/Applications/Visual Studio Code.app/"
        "/Applications/Spotify.app/"
        "/Applications/1Password.app/"
        "/Applications/TablePro.app/"
        "/Applications/Thurm.app/"
        "/Applications/Rex.app/"
      ];
    };

    finder = {
      ShowPathbar = true;
      FXEnableExtensionChangeWarning = false;
      ShowStatusBar = true;
    };

    NSGlobalDomain = {
      AppleKeyboardUIMode = 3;
      AppleMeasurementUnits = "Centimeters";
      InitialKeyRepeat = 30;
      KeyRepeat = 1;
      "com.apple.keyboard.fnState" = true;
      AppleShowScrollBars = "WhenScrolling";
    };

    loginwindow = {
      GuestEnabled = false;
    };

    CustomUserPreferences = {
      "com.apple.desktopservices" = {
        DSDontWriteNetworkStores = true;
        DSDontWriteUSBStores = true;
      };
      "com.apple.frameworks.diskimages" = {
        skip-verify = true;
        skip-verify-locked = true;
        skip-verify-remote = true;
      };
    };
  };

  environment.shells = with pkgs; [
    bashInteractive
    fish
    zsh
  ];

  environment.variables.SHELL = "${pkgs.fish}/bin/fish";

  # Restore REX_BIN_DIR to front of PATH after nix-darwin's PATH reset.
  environment.interactiveShellInit = ''
    if [ -n "$REX_BIN_DIR" ]; then
      export PATH="$REX_BIN_DIR:$PATH"
    fi
  '';

  programs.fish = {
    enable = true;
    useBabelfish = true;
  };
}
