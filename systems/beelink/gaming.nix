# TV console mode: boot straight into Steam Big Picture (GameScope) and expose
# Moonlight as a library entry so everything is reachable with a controller.
{
  config,
  lib,
  pkgs,
  username,
  ...
}: {
  # Intel iGPU: Mesa for the session and VAAPI for video decode (also Jellyfin).
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      intel-media-driver
      vpl-gpu-rt
    ];
  };
  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "iHD";
    XKB_DEFAULT_LAYOUT = config.services.xserver.xkb.layout;
  };

  # Audio for HDMI/TV output. 32-bit support is required by many Steam games.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;

    # The ALC897 codec comes up on its analog profile by default, which leaves
    # the TV silent. Prefer the card's HDMI profiles; WirePlumber picks the
    # first one reported as available (there are several HDMI/DP PCMs).
    wireplumber.extraConfig."51-hdmi-audio" = {
      "device.profile.priority.rules" = [
        {
          matches = [
            { "device.name" = "alsa_card.pci-0000_00_1f.3"; }
          ];
          actions.update-props.priorities = [
            "output:hdmi-stereo"
            "output:hdmi-stereo-extra1"
            "output:hdmi-stereo-extra2"
            "output:hdmi-stereo-extra3"
          ];
        }
      ];
    };
  };

  # Controllers (PS4/PS5/Xbox) can be paired from a SSH session with bluetoothctl.
  hardware.bluetooth.enable = true;

  # GameScope/Steam
  programs.gamemode.enable = true;
  programs.gamescope = {
    enable = true;
    capSysNice = true;
  };
  programs.steam = {
    enable = true;
    # A few dialogs in Steam expect an icon theme to be present.
    extraPackages = [ pkgs.adwaita-icon-theme ];
    gamescopeSession = {
      enable = true;
      # 2K/QHD: force the TV output and the game render size to 2560x1440.
      args = [ "-W" "2560" "-H" "1440" "-w" "2560" "-h" "1440" ];
      env = {
        XDG_SESSION_TYPE = "wayland";
        XDG_CURRENT_DESKTOP = "gamescope";
        XDG_SESSION_DESKTOP = "steam";
        XKB_DEFAULT_LAYOUT = config.services.xserver.xkb.layout;
        LIBVA_DRIVER_NAME = "iHD";
      };
    };

    # Declaratively keep Moonlight in the Steam library. The patcher service
    # writes shortcuts.vdf at boot, before greetd starts Steam.
    config = {
      enable = true;
      nonSteamApps.Moonlight = {
        target = pkgs.moonlight-qt;
        artwork.icon = "${pkgs.moonlight-qt}/share/icons/hicolor/scalable/apps/moonlight.svg";
      };
    };
  };

  # Make the patcher finish before greetd
  systemd.services."steam-config-patcher@" = {
    before = [ "greetd.service" ];
  };

  environment.systemPackages = with pkgs; [
    # GameScope needs Xwayland to host Steam, which is an X11 client.
    xwayland
    moonlight-qt
  ];

  # Auto-login on tty1 directly into the Steam session. Both sessions point to
  # the same command so a logout/restart always lands back in Big Picture.
  services.greetd = {
    enable = true;
    settings = rec {
      initial_session = {
        command = "/run/current-system/sw/bin/steam-gamescope";
        user = username;
      };
      default_session = initial_session;
    };
  };

  # The active seat normally gets these via logind ACLs, but being explicit
  # avoids surprises with GameScope and controller input.
  users.users.${username}.extraGroups = [ "video" "render" "input" ];
  # Let Jellyfin use the same iGPU for VAAPI transcoding.
  users.users.jellyfin.extraGroups = [ "render" "video" ];
}
