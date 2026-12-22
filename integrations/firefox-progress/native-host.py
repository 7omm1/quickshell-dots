#!/usr/bin/env python3
"""Forward Firefox download progress to the Unity launcher D-Bus signal."""
import json
import math
import struct
import sys

from gi.repository import Gio, GLib


def read_exact(length):
    chunks = bytearray()
    while len(chunks) < length:
        chunk = sys.stdin.buffer.read(length - len(chunks))
        if not chunk:
            return None
        chunks.extend(chunk)
    return bytes(chunks)


def main():
    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    while True:
        header = read_exact(4)
        if header is None:
            break
        length = struct.unpack('=I', header)[0]
        if length > 65536:
            break
        message = read_exact(length)
        if message is None:
            break
        try:
            data = json.loads(message)
            visible = data.get('visible') is True
            value = float(data.get('progress', -1))
            if not math.isfinite(value):
                value = -1
            value = max(-1, min(1, value))
        except (ValueError, TypeError, AttributeError):
            continue
        properties = {'progress-visible': GLib.Variant('b', visible),
                      'progress': GLib.Variant('d', value)}
        bus.emit_signal(None, '/org/quickshell/FirefoxProgress',
                        'com.canonical.Unity.LauncherEntry', 'Update',
                        GLib.Variant('(sa{sv})', ('application://firefox.desktop', properties)))
        bus.flush_sync(None)


if __name__ == '__main__':
    main()
