{
  config,
  pkgs,
  username,
  ...
}:

{
  imports = [
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
    # TV console mode: Steam Big Picture in GameScope + Moonlight.
    ./gaming.nix
  ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  fileSystems."/mnt/passdrive" = {
    device = "/dev/disk/by-uuid/ddb9e481-e4a5-4e43-b17b-2c0f853e73c5";
    fsType = "ext4";
    options = [
      "nofail"
      "x-systemd.device-timeout=5s"
    ];
  };

  networking.hostName = "mini-server";
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Enable networking
  networking.networkmanager.enable = true;

  # Set your time zone.
  time.timeZone = "Europe/Rome";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "it_IT.UTF-8";
    LC_IDENTIFICATION = "it_IT.UTF-8";
    LC_MEASUREMENT = "it_IT.UTF-8";
    LC_MONETARY = "it_IT.UTF-8";
    LC_NAME = "it_IT.UTF-8";
    LC_NUMERIC = "it_IT.UTF-8";
    LC_PAPER = "it_IT.UTF-8";
    LC_TELEPHONE = "it_IT.UTF-8";
    LC_TIME = "it_IT.UTF-8";
  };

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Define groups
  # media group is for all media stuff such as jellyfin and qbittorrent
  users.groups.media = { };
  users.users.jellyfin.extraGroups = [ "media" ];
  users.users.qbittorrent.extraGroups = [ "media" ];
  users.users.navidrome.extraGroups = [ "media" ];
  users.users.sonarr.extraGroups = [ "media" ];
  users.users.radarr.extraGroups = [ "media" ];
  users.users.lidarr.extraGroups = [ "media" ];

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.${username} = {
    isNormalUser = true;
    description = "Tangtang Zhou";
    extraGroups = [
      "networkmanager"
      "wheel"
      "media"
    ];
    packages = with pkgs; [ ];
  };
  home-manager = {
    users.${username}.imports = [
      ../../home/stylix.nix
      ./home.nix
    ];
    extraSpecialArgs = {
      inherit pkgs;
      username = "${username}";
    };
  };

  # List packages installed in system profile.
  environment.systemPackages = with pkgs; [
    vim
    wget
  ];

  programs = {
    nixvim.enable = true;
  };

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List of services
  services = {
    openssh.enable = true;
    # Publish mini-server.local on the LAN via mDNS so the hostname works
    # from other devices (macOS/Windows/Linux clients).
    avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
      settings.publish = {
        "disable-publishing" = false;
        "publish-addresses" = true;
        "publish-domain" = true;
        "publish-workstation" = true;
      };
    };
    # Home dashboard linking all services so their ports don't need to be remembered
    homepage-dashboard = {
      enable = true;
      listenPort = 8082;
      # Only reached through the Caddy reverse proxy on port 80.
      allowedHosts = "*";
      widgets = [
        {
          resources = {
            label = "mini-server";
            cpu = true;
            memory = true;
            disk = [
              "/"
              "/mnt/passdrive"
            ];
            cputemp = true;
            uptime = true;
            network = true;
            units = "metric";
          };
        }
      ];
      services = [
        {
          Media = [
            {
              Jellyfin = {
                href = "http://mini-server.local:8096";
                description = "Media server";
              };
            }
            {
              Navidrome = {
                href = "http://mini-server.local:4533";
                description = "Music streaming";
              };
            }
          ];
        }
        {
          "Media Automation" = [
            {
              qBittorrent = {
                href = "http://mini-server.local:8111";
                description = "Torrent client";
              };
            }
            {
              Prowlarr = {
                href = "http://mini-server.local:9696";
                description = "Indexer manager";
              };
            }
            {
              Sonarr = {
                href = "http://mini-server.local:8989";
                description = "TV series manager";
              };
            }
            {
              Radarr = {
                href = "http://mini-server.local:7878";
                description = "Movie manager";
              };
            }
            {
              Lidarr = {
                href = "http://mini-server.local:8686";
                description = "Music manager";
              };
            }
          ];
        }
      ];
    };
    # Serve the homepage dashboard on plain HTTP port 80 (no port in URL)
    caddy = {
      enable = true;
      httpPort = 80;
      httpsPort = null;
      openFirewall = true;
      extraConfig = ''
        :80 {
          reverse_proxy 127.0.0.1:8082
        }
      '';
    };
    # media server
    jellyfin = {
      # http port: 8096
      enable = true;
      openFirewall = true;
    };
    # torrent ui client
    qbittorrent = {
      enable = true;
      webuiPort = 8111;
      openFirewall = true;
    };
    navidrome = {
      enable = true;
      openFirewall = true;
      settings = {
        # default port: 4533
        Address = "0.0.0.0";
        MusicFolder = "/mnt/passdrive/audio";
        PlaylistsPath = "music/playlists";
      };
    };
    # Indexer
    prowlarr = {
      enable = true;
      openFirewall = true;
    };
    # For TV series
    sonarr = {
      enable = true;
      openFirewall = true;
    };
    # For film
    radarr = {
      enable = true;
      openFirewall = true;
    };
    # For music
    lidarr = {
      enable = true;
      openFirewall = true;
    };
  };

  stylix = {
    enable = true;
    base16Scheme = "${pkgs.base16-schemes}/share/themes/gruvbox-dark.yaml";
    targets = {
      grub.enable = false;
    };
  };

  # Nix settings
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "26.11"; # Did you read the comment?

}
