{
  lib,
  pkgs,
  ...
}: let
  nixBin = "/nix/var/nix/profiles/default/bin";
  hostName = "Mikoshi";
  user = "igor";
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

  # Keep the remote server awake and recover cleanly after power loss.
  power = {
    restartAfterPowerFailure = true;
    restartAfterFreeze = true;
  };

  system.activationScripts.power.text = lib.mkAfter ''
    pmset -a sleep 0 disksleep 0 womp 1 tcpkeepalive 1
  '';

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
