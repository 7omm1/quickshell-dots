#!/usr/bin/env python3
"""Extract unencrypted ZIP files into a new directory and report progress."""
import os
from pathlib import Path, PurePosixPath
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import zipfile


class Progress:
    def __init__(self):
        self.bus = None
        self.last = 0.0
        self.app = self.terminal()
        if not self.app:
            return
        try:
            from gi.repository import Gio, GLib
            self.GLib = GLib
            self.bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        except Exception:
            self.bus = None

    @staticmethod
    def terminal():
        if os.environ.get('KITTY_WINDOW_ID'):
            return 'kitty'
        if os.environ.get('WEZTERM_PANE'):
            return 'org.wezfurlong.wezterm'
        if os.environ.get('ALACRITTY_WINDOW_ID'):
            return 'Alacritty'
        if os.environ.get('GHOSTTY_RESOURCES_DIR'):
            return 'com.mitchellh.ghostty'
        return None

    def update(self, value, visible=True, force=False):
        if self.bus is None:
            return
        now = time.monotonic()
        if not force and now - self.last < 0.15:
            return
        self.last = now
        variant = self.GLib.Variant
        properties = {'progress': variant('d', value), 'progress-visible': variant('b', visible)}
        try:
            self.bus.emit_signal(None, '/org/quickshell/YaziExtract',
                                 'com.canonical.Unity.LauncherEntry', 'Update',
                                 variant('(sa{sv})', (f'application://{self.app}.desktop', properties)))
            self.bus.flush_sync(None)
        except Exception:
            self.bus = None


def choose_destination(parent, name):
    candidate = name or 'archive'
    index = 1
    while True:
        path = parent / (candidate if index == 1 else f'{candidate} ({index})')
        try:
            path.mkdir()
            return path
        except FileExistsError:
            index += 1


def extract(path, progress):
    path = path.resolve(strict=True)
    with zipfile.ZipFile(path) as archive:
        entries = archive.infolist()
        if any(item.flag_bits & 1 for item in entries):
            print(f'{path.name}: encrypted ZIP; using Yazi extractor', file=sys.stderr)
            return False
        seen = set()
        for item in entries:
            name = PurePosixPath(item.filename)
            if name.is_absolute() or '..' in name.parts or '\\' in item.filename or not name.parts:
                raise ValueError(f'Unsafe archive path: {item.filename}')
            if stat.S_ISLNK(item.external_attr >> 16):
                raise ValueError(f'Symbolic links are not supported: {item.filename}')
            if name in seen:
                raise ValueError(f'Duplicate archive entry: {item.filename}')
            seen.add(name)
        total = sum(item.file_size for item in entries)
        done = 0
        progress.update(0 if total else -1, force=True)
        temp = Path(tempfile.mkdtemp(prefix='.yazi-extract-', dir=path.parent))
        destination = None
        try:
            for item in entries:
                target = temp.joinpath(*PurePosixPath(item.filename).parts)
                if item.is_dir():
                    target.mkdir(parents=True, exist_ok=True)
                    continue
                target.parent.mkdir(parents=True, exist_ok=True)
                with archive.open(item) as source, target.open('xb') as output:
                    while True:
                        chunk = source.read(1024 * 1024)
                        if not chunk:
                            break
                        output.write(chunk)
                        done += len(chunk)
                        progress.update(done / total if total else -1)
            destination = choose_destination(path.parent, path.stem)
            # Reserve a unique destination before moving any extracted content.
            for child in temp.iterdir():
                shutil.move(str(child), str(destination / child.name))
            progress.update(1, force=True)
            print(f'Extracted {path.name} to {destination.name}')
            return True
        except BaseException:
            if destination is not None:
                shutil.rmtree(destination, ignore_errors=True)
            raise
        finally:
            shutil.rmtree(temp, ignore_errors=True)


def main(paths):
    progress = Progress()
    failed = False
    try:
        for name in paths:
            try:
                if not extract(Path(name), progress):
                    result = subprocess.run(['ya', 'pub', 'extract', '--list', name], check=False)
                    failed = failed or result.returncode != 0
            except (OSError, ValueError, zipfile.BadZipFile, RuntimeError, NotImplementedError) as error:
                print(f'{name}: {error}', file=sys.stderr)
                failed = True
    finally:
        progress.update(0, visible=False, force=True)
    return int(failed)


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit('No ZIP files selected')
    sys.exit(main(sys.argv[1:]))
