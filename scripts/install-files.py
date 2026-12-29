"""Stage user files and restore only backups made for this clone and destination."""
import fcntl
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import time

REPO = Path(__file__).resolve().parents[1]
HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
STATE = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "quickshell-dots"
MANIFEST = STATE / "install.json"
SHELL = CONFIG / "quickshell"
HYPR = CONFIG / "hypr/hyprland.lua"
ENTRIES = "shell.qml bar clipboard launcher notifications osd services sidebar wallpapers scripts integrations assets/weather LICENSE"


def exists(path):
    return os.path.lexists(path)


def identity(path):
    stat = path.lstat()
    return [stat.st_dev, stat.st_ino]


def managed(dest, record):
    if not record or record["repo"] != str(REPO) or not exists(dest):
        return False
    if record["mode"] == "link":
        return dest.is_symlink() and os.readlink(dest) == record["target"]
    return not dest.is_symlink() and identity(dest) == record["identity"]


def load():
    if MANIFEST.is_symlink() or (exists(MANIFEST) and not MANIFEST.is_file()):
        raise ValueError(f"Unsafe manifest: {MANIFEST}")
    records = json.loads(MANIFEST.read_text()) if MANIFEST.exists() else {}
    if not isinstance(records, dict):
        raise ValueError(f"Invalid manifest: {MANIFEST}")
    for dest, entry in records.items():
        if (not isinstance(entry, dict) or entry.get("mode") not in ("link", "copy")
                or not isinstance(entry.get("identity"), list)
                or not all(isinstance(entry.get(k), str) for k in ("target", "repo", "backup"))
                or not all(Path(k).is_absolute() for k in (dest, entry["target"], entry["repo"]))):
            raise ValueError(f"Invalid manifest entry: {dest}")
    return records


def save(records):
    with tempfile.NamedTemporaryFile(mode="w", dir=STATE, delete=False) as output:
        json.dump(records, output, indent=2)
        output.flush()
        os.fsync(output.fileno())
    os.replace(output.name, MANIFEST)


def archive(dest):
    prefix = dest.name + time.strftime(".backup.%Y%m%d_%H%M%S.")
    backup = Path(tempfile.mkdtemp(dir=dest.parent, prefix=prefix)) / "original"
    print(f"Backup: {backup}", flush=True)
    dest.rename(backup)
    return backup


def stage(path, dest, source, mode):
    if mode == "link":
        path.symlink_to(source)
    elif dest == SHELL:
        path.mkdir()
        for name in ENTRIES.split():
            src = source / name
            if name == "wallpapers" and not src.exists():
                continue
            if src.is_dir():
                shutil.copytree(src, path / name, symlinks=True,
                                ignore=shutil.ignore_patterns("__pycache__"))
            else:
                shutil.copy2(src, path / name)
    else:
        shutil.copy2(source, path)


def install(records, dest, source, mode, update):
    old = records.get(str(dest))
    ours = managed(dest, old)
    missing = not exists(dest)
    if update and not ours:
        raise ValueError(f"Unmanaged or replaced installation: {dest}. Run install.sh first.")
    if ours and update:
        mode = old["mode"]
    if ours and mode == "link" and old["mode"] == "link" and old["target"] == str(source):
        return
    if not old and mode == "link" and dest.is_symlink() and os.readlink(dest) == str(source):
        records[str(dest)] = dict(repo=str(REPO), mode=mode, target=str(source),
                                  identity=identity(dest), backup="")
        save(records)
        return
    dest.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=dest.parent) as temp:
        new = Path(temp) / "new"
        stage(new, dest, source, mode)
        previous = archive(dest) if exists(dest) else None
        # Reinstalling must not turn an intermediate copy into the original backup.
        backup = old["backup"] if old and (ours or missing) else str(previous or "")
        try:
            new.rename(dest)
            records[str(dest)] = dict(repo=str(REPO), mode=mode, target=str(source),
                                      identity=identity(dest), backup=backup)
            save(records)
        except BaseException:
            if not exists(new):
                dest.rename(new)
            if previous:
                previous.rename(dest)
            raise


def remove(records, dest, restore):
    old = records.get(str(dest))
    if not managed(dest, old):
        if old or dest in (SHELL, HYPR):
            print(f"Unmanaged or replaced, kept: {dest}")
        return
    backup = Path(old["backup"]) if old["backup"] and restore else None
    if backup and (backup.parent.parent != dest.parent or backup.name != "original"
                   or not backup.parent.name.startswith(dest.name + ".backup.")
                   or backup.parent.is_symlink() or not exists(backup)):
        raise ValueError(f"Missing or unsafe backup: {backup}. Kept {dest}")
    # Copies may contain local changes. Always keep them, including under --yes.
    if old["mode"] == "copy":
        previous = archive(dest)
    else:
        dest.unlink()
        previous = None
    try:
        if backup:
            backup.rename(dest)
            print(f"Restored: {dest}")
        del records[str(dest)]
        save(records)
    except BaseException:
        if backup and not exists(backup):
            dest.rename(backup)
        if previous:
            previous.rename(dest)
        else:
            dest.symlink_to(old["target"])
        raise


def targets(records):
    yield SHELL, REPO
    yield HYPR, REPO / "hypr/hyprland.lua"
    for name, base in (("config", CONFIG), ("home", HOME)):
        root = REPO / "dotfiles" / name
        sources = {src for src in root.rglob("*") if src.is_file() and not src.is_symlink()}
        # A later release may have dropped a previously installed app config.
        for record in records.values():
            src = Path(record["target"])
            if root in src.parents and ".." not in src.parts:
                sources.add(src)
        for src in sorted(sources):
            yield base / src.relative_to(root), src
    cache = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache")
    yield CONFIG / "yazi/theme.toml", cache / "quickshell_yazi_theme.toml"


def check_parent(dest):
    base = CONFIG if CONFIG in dest.parents else HOME
    if dest.parent.resolve() != base.resolve() / dest.parent.relative_to(base):
        raise ValueError(f"Refusing to follow a linked configuration directory: {dest}")
    actual = dest.parent.resolve() / dest.name
    for root in (STATE, Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "quickshell"):
        if actual == root.resolve() or actual in root.resolve().parents:
            raise ValueError(f"Configuration overlaps user data: {dest}")
    if actual in REPO.parents or REPO in actual.parents:
        raise ValueError(f"Repository overlaps destination: {dest}")


def main(action, mode="link", operation="install"):
    if not all(p.is_absolute() for p in (CONFIG, HOME, STATE, Path(os.environ.get("XDG_CACHE_HOME") or HOME))):
        raise ValueError("Expected absolute HOME and XDG paths")
    STATE.mkdir(mode=0o700, parents=True, exist_ok=True)
    lock = os.open(STATE, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    fcntl.flock(lock, fcntl.LOCK_EX)
    records = load()
    for dest, source in targets(records if action == "remove" else {}):
        if dest == SHELL and not dest.is_symlink() and dest.resolve() == REPO:
            continue
        if action == "remove":
            if str(dest) in records and records[str(dest)]["target"] == str(source):
                check_parent(dest)
                remove(records, dest, mode == "restore")
        elif action == "preflight":
            if dest == SHELL:
                check_parent(dest)
                if not managed(dest, records.get(str(dest))):
                    raise ValueError(f"Unmanaged or replaced installation: {dest}. Run install.sh first.")
        elif action == ("shell" if dest == SHELL else "hypr" if dest == HYPR else "apps"):
            check_parent(dest)
            update = operation == "update" or (operation == "ensure" and managed(dest, records.get(str(dest))))
            install(records, dest, source, mode, update)


if __name__ == "__main__":
    try:
        main(*sys.argv[1:])
    except (OSError, ValueError, KeyError, TypeError) as error:
        sys.exit(f"quickshell-dots: {error}")
