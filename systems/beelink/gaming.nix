# TV console mode: boot straight into Steam Big Picture (GameScope) and expose
# Moonlight as a library entry so everything is reachable with a controller.
{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  # Steam has no controller-friendly way to add a non-Steam game. This little
  # helper is run before Steam starts and makes sure Moonlight is in
  # userdata/<account>/config/shortcuts.vdf.
  moonlightShortcut = pkgs.writers.writePython3Bin "moonlight-steam-shortcut" {
    libraries = [ pkgs.python3Packages.vdf ];
    doCheck = false;
  } (builtins.readFile ./moonlight-shortcut.py);

  # Honor both the generic GameScope knobs and the Steam session-specific ones.
  gamescopeArgs = config.programs.gamescope.args ++ config.programs.steam.gamescopeSession.args;
  gamescopeEnv = config.programs.gamescope.env // config.programs.steam.gamescopeSession.env;

  steamBigPicture = pkgs.writeShellScriptBin "steam-big-picture" ''
    set -eu

    export PATH="/run/current-system/sw/bin:${lib.makeBinPath [ pkgs.xwayland ]}:$PATH"
    export XDG_SESSION_TYPE=wayland
    export XDG_CURRENT_DESKTOP=gamescope
    export XDG_SESSION_DESKTOP=steam
    export XKB_DEFAULT_LAYOUT=${lib.escapeShellArg config.services.xserver.xkb.layout}
    export LIBVA_DRIVER_NAME=iHD
    ${lib.concatStringsSep "\n" (
      lib.mapAttrsToList (name: value: "export ${name}=${lib.escapeShellArg value}") gamescopeEnv
    )}

    # Make Moonlight available in Big Picture even after a fresh Steam install.
    ${moonlightShortcut}/bin/moonlight-steam-shortcut || true

    exec ${lib.getExe config.programs.gamescope.package} --steam \
      ${lib.escapeShellArgs gamescopeArgs} -- \
      ${lib.getExe config.programs.steam.package} \
      ${lib.escapeShellArgs config.programs.steam.gamescopeSession.steamArgs}
  '';
in {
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
    # The greetd session below uses a small wrapper so Moonlight can be seeded
    # before Steam reads its library.
    gamescopeSession = {
      enable = false;
      # 2K/QHD: force the TV output and the game render size to 2560x1440.
      args = [ "-W" "2560" "-H" "1440" "-w" "2560" "-h" "1440" ];
    };
  };

  environment.systemPackages = with pkgs; [
    # GameScope needs Xwayland to host Steam, which is an X11 client.
    xwayland
    moonlight-qt
    steamBigPicture
    moonlightShortcut
  ];

  # Auto-login on tty1 directly into the Steam session. Both sessions point to
  # the same command so a logout/restart always lands back in Big Picture.
  services.greetd = {
    enable = true;
    settings = rec {
      initial_session = {
        command = "${steamBigPicture}/bin/steam-big-picture";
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
