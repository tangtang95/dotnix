#!/usr/bin/env python3
"""Add a Moonlight entry to Steam's Big Picture library.

Steam stores non-Steam shortcuts in
``~/.local/share/Steam/userdata/<account>/config/shortcuts.vdf``.
Adding one from Big Picture with a controller is awkward, so this runs just
before Steam starts and makes sure a Moonlight shortcut exists.

The file is only rewritten when the entry is missing, and a timestamped backup
is kept next to the original.
"""

from __future__ import annotations

import os
import shutil
import sys
import time
import zlib
from pathlib import Path

import vdf

NAME = "Moonlight"
EXE = '"/run/current-system/sw/bin/moonlight"'
START_DIR = '"/run/current-system/sw/bin"'
ICON = "/run/current-system/sw/share/icons/hicolor/256x256/apps/moonlight.png"


def steam_roots() -> list[Path]:
    """Return the de-duplicated Steam install roots for the current user."""
    home = os.environ.get("HOME")
    if not home:
        return []

    candidates = [
        Path(home) / ".local/share/Steam",
        Path(home) / ".steam/steam",
        Path(home) / ".steam/root",
    ]

    roots: list[Path] = []
    seen: set[Path] = set()
    for candidate in candidates:
        try:
            resolved = candidate.resolve()
        except OSError:
            resolved = candidate
        if resolved in seen:
            continue
        seen.add(resolved)
        roots.append(resolved)
    return roots


def shortcut_appid(exe: str, name: str) -> int:
    """Reproduce Steam's app id, stored as a signed little-endian int32."""
    value = zlib.crc32((exe + name).encode("utf-8")) & 0xFFFFFFFF
    value |= 0x80000000
    if value >= 0x80000000:
        value -= 0x100000000
    return value


def entry_name(entry: dict) -> str:
    return str(entry.get("AppName") or entry.get("appname") or "")


def make_entry() -> dict:
    return {
        "appid": shortcut_appid(EXE, NAME),
        "AppName": NAME,
        "Exe": EXE,
        "StartDir": START_DIR,
        "icon": ICON if os.path.exists(ICON) else "",
        "ShortcutPath": "",
        "LaunchOptions": "",
        "IsHidden": 0,
        "AllowDesktopConfig": 1,
        "AllowOverlay": 1,
        "OpenVR": 0,
        "Devkit": 0,
        "DevkitGameID": "",
        "DevkitOverrideAppID": 0,
        "LastPlayTime": 0,
        "FlatpakAppID": "",
        "sortas": "",
        "tags": {},
    }


def add_to_file(path: Path) -> bool:
    """Ensure ``shortcuts.vdf`` contains the Moonlight entry."""
    data = path.read_bytes() if path.exists() else b""
    root = vdf.binary_loads(data) if data.strip() else {}

    shortcuts = root.get("shortcuts")
    if not isinstance(shortcuts, dict):
        shortcuts = {}
        root["shortcuts"] = shortcuts

    if any(isinstance(e, dict) and entry_name(e) == NAME for e in shortcuts.values()):
        return False

    indexes = [int(k) for k in shortcuts if str(k).isdigit()]
    next_index = max(indexes) + 1 if indexes else 0
    shortcuts[str(next_index)] = make_entry()

    if path.exists():
        backup = path.with_name(f"{path.name}.bak.{int(time.time())}")
        shutil.copy2(path, backup)

    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(f".{path.name}.tmp")
    tmp.write_bytes(vdf.binary_dumps(root))
    if path.exists():
        shutil.copymode(path, tmp)
    os.replace(tmp, path)
    return True


def main() -> int:
    for root in steam_roots():
        userdata = root / "userdata"
        if not userdata.is_dir():
            continue

        try:
            accounts = list(userdata.iterdir())
        except OSError:
            continue

        for account in accounts:
            config = account / "config"
            if not config.is_dir():
                continue

            path = config / "shortcuts.vdf"
            try:
                if add_to_file(path):
                    print(f"Added Moonlight shortcut to {path}", file=sys.stderr)
            except Exception as exc:  # noqa: BLE001 - never block Steam startup
                print(f"Could not update {path}: {exc}", file=sys.stderr)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
