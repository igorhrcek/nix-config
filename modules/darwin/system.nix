{pkgs, ...}: {
  # Determinate Nix owns the daemon, so nix-darwin does not manage /etc/nix/nix.conf.
  nix.enable = false;

  nixpkgs.hostPlatform = "aarch64-darwin";
  system.stateVersion = 5;
  system.primaryUser = "igor";

  # ponytail: nix-darwin manual build broken by newer nixpkgs (--toc-depth removed);
  # uninstaller embeds a default system that builds the manual too.
  # Drop once nix-darwin master catches up.
  documentation = {
    enable = false;
    doc.enable = false;
    info.enable = false;
    man.enable = false;
  };
  system.tools.darwin-uninstaller.enable = false;

  security.pam.services.sudo_local = {
    touchIdAuth = true;
    reattach = true;
  };

  environment.userLaunchAgents = {
    "com.1password.SSH_AUTH_SOCK.plist" = {
      source = pkgs.writeText "com.1password.SSH_AUTH_SOCK.plist" ''
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
          <key>Label</key>
          <string>com.1password.SSH_AUTH_SOCK</string>
          <key>ProgramArguments</key>
          <array>
            <string>/bin/sh</string>
            <string>-c</string>
            <string>/bin/ln -sf /Users/igor/Library/Group\ Containers/2BUA8C4S2C.com.1password/t/agent.sock $SSH_AUTH_SOCK</string>
          </array>
          <key>RunAtLoad</key>
          <true/>
        </dict>
        </plist>
      '';
    };
  };

  system.defaults = {
    dock = {
      minimize-to-application = true;
      show-process-indicators = true;
      show-recents = false;
      static-only = false;
      showhidden = false;
      tilesize = 56;
      wvous-bl-corner = 1;
      wvous-br-corner = 1;
      wvous-tl-corner = 1;
      wvous-tr-corner = 1;
      persistent-apps = [
        "/System/Applications/Mail.app/"
        "/Applications/Bear.app/"
        "/Applications/Things3.app/"
        "/Applications/Slack.app/"
        "/Applications/Visual Studio Code.app/"
        "/Applications/Thurm.app/"
        "/Applications/Brave Browser.app/"
        "/Applications/Telegram.app/"
        "/Applications/WhatsApp.app/"
        "/Applications/Discord.app/"
        "/Applications/Spotify.app/"
        "/Applications/RapidAPI.app/"
        "/Applications/TablePro.app/"
        "/Applications/BusyCal.app/"
        "/System/Applications/Messages.app/"
        "/Applications/1Password.app/"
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

    menuExtraClock = {
      Show24Hour = false;
    };

    trackpad = {
      Clicking = true;
      Dragging = false;
      TrackpadThreeFingerDrag = false;
    };

    CustomUserPreferences = {
      # Avoid creating .DS_Store files on network or USB volumes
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

  users.users.igor = {
    home = "/Users/igor";
    shell = pkgs.fish;
  };

  programs.fish = {
    enable = true;
    useBabelfish = true;
  };
}
