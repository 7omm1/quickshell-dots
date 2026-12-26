#!/usr/bin/env python3
"""Run mpvpaper and pause it while a visible Hyprland workspace is fullscreen."""
import json
import os
from pathlib import Path
import selectors
import signal
import socket
import subprocess
import sys
import time

runtime = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp"))
state_dir = runtime / "quickshell-live-wallpaper"
pid_file = state_dir / "controller.pid"
mpv_socket = state_dir / "mpv.sock"
hypr_dir = runtime / "hypr" / os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
running = True


def stop_controller():
    try:
        pid = int(pid_file.read_text())
        command = Path(f"/proc/{pid}/cmdline").read_bytes().split(b"\0")
        if any(Path(os.fsdecode(arg)).name == "live-wallpaper.py" for arg in command):
            os.kill(pid, signal.SIGTERM)
            for _ in range(30):
                if not pid_file.exists():
                    break
                time.sleep(0.1)
    except (OSError, ValueError):
        pass


def request(path, message):
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as client:
        client.settimeout(1)
        client.connect(str(path))
        client.sendall(message)
        chunks = []
        while True:
            chunk = client.recv(65536)
            if not chunk:
                break
            chunks.append(chunk)
        return b"".join(chunks)


def is_fullscreen(monitors, clients):
    visible = set()
    for monitor in monitors:
        for key in ("activeWorkspace", "specialWorkspace"):
            workspace = monitor.get(key) or {}
            if workspace.get("id") and workspace.get("name"):
                visible.add(workspace["id"])
    return any(client.get("mapped", True) and client.get("workspace", {}).get("id") in visible
               and bool(int(client.get("fullscreen", 0)) & 2) for client in clients)


def fullscreen_state():
    monitors = json.loads(request(hypr_dir / ".socket.sock", b"j/monitors"))
    clients = json.loads(request(hypr_dir / ".socket.sock", b"j/clients"))
    return is_fullscreen(monitors, clients)


def set_paused(paused):
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as client:
        client.settimeout(1)
        client.connect(str(mpv_socket))
        client.sendall(json.dumps({"command": ["set_property", "pause", paused]}).encode() + b"\n")
        reply = json.loads(client.makefile("rb").readline())
        return reply.get("error") == "success"


def shutdown(_signum, _frame):
    global running
    running = False


def main():
    global running
    if len(sys.argv) == 2 and sys.argv[1] == "--stop":
        stop_controller()
        return 0
    if len(sys.argv) != 2:
        return 2
    state_dir.mkdir(mode=0o700, parents=True, exist_ok=True)
    stop_controller()
    mpv_socket.unlink(missing_ok=True)
    pid_file.write_text(str(os.getpid()))
    signal.signal(signal.SIGTERM, shutdown)
    signal.signal(signal.SIGINT, shutdown)
    player = None
    selector = selectors.DefaultSelector()
    events = None
    paused = None
    try:
        player = subprocess.Popen([
            "mpvpaper", "-o",
            f"loop no-audio hwdec=auto panscan=1.0 input-ipc-server={mpv_socket}",
            "ALL", sys.argv[1],
        ], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        next_check = 0.0
        resume_at = None
        while running and player.poll() is None:
            now = time.monotonic()
            if events is None:
                try:
                    events = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
                    events.connect(str(hypr_dir / ".socket2.sock"))
                    events.setblocking(False)
                    selector.register(events, selectors.EVENT_READ)
                except OSError:
                    if events:
                        events.close()
                    events = None
            if now >= next_check:
                try:
                    desired = fullscreen_state()
                    if desired:
                        resume_at = None
                        if paused is not True and set_paused(True):
                            paused = True
                    elif paused is True:
                        if resume_at is None:
                            resume_at = now + 0.5
                        elif now >= resume_at:
                            if set_paused(False):
                                paused = False
                                resume_at = None
                            else:
                                resume_at = now + 0.5
                    elif paused is None and set_paused(False):
                        paused = False
                except (OSError, ValueError, json.JSONDecodeError):
                    pass
                next_check = resume_at if resume_at is not None and resume_at > now else now + 5.0
            for key, _ in selector.select(timeout=min(0.5, max(0, next_check - time.monotonic()))):
                try:
                    data = key.fileobj.recv(65536)
                    if data:
                        if any(event in data for event in (b"fullscreen>>", b"workspace", b"movewindow",
                                                           b"openwindow", b"closewindow", b"monitor",
                                                           b"focusedmon", b"activespecial")):
                            # Coalesce workspace events and let the animation start before resuming playback.
                            event_time = time.monotonic()
                            if resume_at is not None:
                                resume_at = event_time + 0.5
                            next_check = min(next_check, event_time + 0.1)
                    else:
                        selector.unregister(events)
                        events.close()
                        events = None
                except OSError:
                    selector.unregister(events)
                    events.close()
                    events = None
        return player.returncode if running and player.returncode is not None else 0
    finally:
        if events:
            selector.unregister(events)
            events.close()
        selector.close()
        if player and player.poll() is None:
            player.terminate()
            try:
                player.wait(timeout=3)
            except subprocess.TimeoutExpired:
                player.kill()
                player.wait()
        mpv_socket.unlink(missing_ok=True)
        try:
            if pid_file.read_text() == str(os.getpid()):
                pid_file.unlink()
        except OSError:
            pass


if __name__ == "__main__":
    sys.exit(main())
