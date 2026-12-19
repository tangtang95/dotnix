{
  pkgs,
  ...
}: let
  # 2560x1440@120 HDR10 EDID (BT.2020 + PQ, 600 MHz TMDS character rate).
  edid = pkgs.runCommand "hdmi-virtual-edid-2560x1440-120-hdr" {
    nativeBuildInputs = [pkgs.python3];
  } ''
    python3 ${./gen-edid.py} "$out"
  '';

  # The kernel only reprobes modes when the connector status changes, so the
  # EDID override must be followed by forcing HDMI-A-1 on. This runs before
  # greetd starts Sway, so Sway sees a connected HDR-capable display.
  setup = pkgs.writeShellScript "sunshine-virtual-hdmi-setup" ''
    set -eu

    edid_override=""
    status=""
    n=0
    while [ "$n" -lt 150 ]; do
      n=$((n + 1))

      for candidate in /sys/kernel/debug/dri/*/HDMI-A-1/edid_override; do
        if [ -e "$candidate" ]; then
          edid_override="$candidate"
          break
        fi
      done

      for candidate in /sys/class/drm/card*-HDMI-A-1/status; do
        if [ -e "$candidate" ]; then
          status="$candidate"
          break
        fi
      done

      if [ -n "$edid_override" ] && [ -n "$status" ]; then
        break
      fi

      edid_override=""
      status=""
      ${pkgs.coreutils}/bin/sleep 0.2
    done

    if [ -z "$edid_override" ] || [ -z "$status" ]; then
      echo "sunshine-virtual-display: HDMI-A-1 DRM debugfs/sysfs nodes not found" >&2
      exit 1
    fi

    ${pkgs.coreutils}/bin/dd if=${edid} of="$edid_override" bs=256 count=1 status=none
    # Reset first so forcing on always triggers a fresh modes probe, even
    # when this service is restarted while HDMI-A-1 is already forced on.
    printf 'detect\n' > "$status"
    printf 'on\n' > "$status"

    echo "sunshine-virtual-display: HDMI-A-1 enabled with 2560x1440@120 HDR EDID"
  '';
in {
  systemd.services.sunshine-virtual-display = {
    description = "Attach virtual HDR 2560x1440@120 EDID to disconnected HDMI-A-1";
    wantedBy = ["multi-user.target"];
    before = ["greetd.service"];
    wants = ["systemd-udev-settle.service"];
    requires = ["sys-kernel-debug.mount"];
    after = [
      "sys-kernel-debug.mount"
      "systemd-udev-settle.service"
      "systemd-udev-trigger.service"
      "systemd-modules-load.service"
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = setup;
    };
  };
}
