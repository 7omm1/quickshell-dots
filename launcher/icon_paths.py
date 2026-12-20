#!/usr/bin/env python3
"""Find installed application icons when Qt has no working icon theme."""
import json
import os
import sys


def resolve_icons(names):
    home = os.path.expanduser("~")
    roots = [os.environ.get("XDG_DATA_HOME") or os.path.join(home, ".local/share"),
             os.path.join(home, ".local/share/flatpak/exports/share"),
             "/var/lib/flatpak/exports/share"]
    roots += (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    roots = list(dict.fromkeys(root for root in roots if os.path.isabs(root)))
    locations = [
        ("icons/hicolor/scalable/apps", ".svg"),
        *((f"icons/hicolor/{size}x{size}/apps", ".png") for size in (48, 64, 128, 256, 32, 24, 16)),
        ("icons/Papirus-Dark/48x48/apps", ".svg"),
        ("icons/Papirus/48x48/apps", ".svg"),
        *(("pixmaps", ext) for ext in (".png", ".svg", ".xpm")),
    ]
    result = {}
    for name in names:
        if not isinstance(name, str) or not name:
            continue
        if os.path.isabs(name):
            if os.path.isfile(name):
                result[name] = name
            continue
        if "/" in name or name in (".", ".."):
            continue
        for root in roots:
            for directory, extension in locations:
                path = os.path.join(root, directory, name + extension)
                if os.path.isfile(path):
                    result[name] = path
                    break
            if name in result:
                break
    return result


if __name__ == "__main__":
    print(json.dumps(resolve_icons(json.loads(sys.argv[1])), ensure_ascii=False))
