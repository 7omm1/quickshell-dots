#!/usr/bin/env python3
"""Publish hardware and link information readable by the SDDM greeter."""

import json
import os
import shlex
from pathlib import Path
import subprocess
import tempfile

SYS = Path("/sys/class")


def read(path):
    try:
        return path.read_text().strip()
    except OSError:
        return ""


def network():
    wifi = False
    for interface in (SYS / "net").glob("*"):
        if read(interface / "carrier") != "1":
            continue
        if (interface / "wireless").exists() or (interface / "phy80211").exists():
            wifi = True
        elif (interface / "device").exists() and read(interface / "type") == "1":
            return "Ethernet"
    return "Wi-Fi" if wifi else ""


def battery():
    for supply in sorted((SYS / "power_supply").glob("*")):
        if (read(supply / "type") == "Battery"
                and read(supply / "scope") != "Device"
                and read(supply / "present") != "0"):
            capacity = read(supply / "capacity")
            if capacity.isdecimal():
                return f"Batería {capacity}%"
    return ""


def command(*args):
    try:
        return subprocess.run(args, capture_output=True, text=True,
                              check=False, timeout=2).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def cpu_usage(previous):
    fields = read(Path("/proc/stat")).splitlines()
    ticks = fields[0].split()[1:9] if fields and fields[0].startswith("cpu ") else []
    if len(ticks) < 5 or not all(value.isdecimal() for value in ticks):
        return None, None
    ticks = list(map(int, ticks))
    sample = [sum(ticks), ticks[3] + ticks[4]]
    if not isinstance(previous, list) or len(previous) != 2:
        return None, sample
    total = sample[0] - previous[0]
    idle = sample[1] - previous[1]
    return (100 * (total - idle) / total if total > 0 and 0 <= idle <= total else None), sample


def gpu_usage():
    cards = [card / "device" for card in (SYS / "drm").glob("card*")
             if card.name[4:].isdecimal()]
    loads = [read(card / "gpu_busy_percent") for card in cards]
    if any(read(card / "vendor") == "0x10de" for card in cards):
        loads.extend(command("nvidia-smi", "--query-gpu=utilization.gpu",
                             "--format=csv,noheader,nounits").splitlines())
    return max((int(load) for load in loads if load.strip().isdecimal()
                and 0 <= int(load) <= 100), default=None)


def hardware(previous):
    cpu_info = read(Path("/proc/cpuinfo")).splitlines()
    cpu = next((line.split(":", 1)[1].strip() for line in cpu_info
                if line.startswith("model name") and ":" in line), "")
    mem_info = read(Path("/proc/meminfo")).splitlines()
    memory = {}
    for line in mem_info:
        fields = line.split()
        if len(fields) >= 2 and fields[0] in {"MemTotal:", "MemAvailable:"} and fields[1].isdecimal():
            memory[fields[0]] = int(fields[1])
    total = memory.get("MemTotal:", 0)
    available = memory.get("MemAvailable:")
    used = max(0, min(total, total - available)) if available is not None else None
    graphics = [fields[3] for line in command("lspci", "-mm").splitlines()
                if len(fields := shlex.split(line)) >= 4 and fields[1] in
                {"VGA compatible controller", "3D controller", "Display controller"}]
    cpu_load, sample = cpu_usage(previous)
    ram = f"{total / 1048576:.1f} GiB" if total else ""
    if total and used is not None:
        ram = f"{used / 1048576:.1f} / {ram}"
    return {
        "cpu": cpu,
        "gpu": " · ".join(graphics),
        "ram": ram,
        "cpu_sample": sample,
        "usage": {
            "cpu": cpu_load,
            "gpu": gpu_usage(),
            "ram": 100 * used / total if total and used is not None else None,
        },
    }


def main():
    directory = Path("/run/quickshell-sddm")
    directory.mkdir(mode=0o755, parents=True, exist_ok=True)
    status_file = directory / "status.json"
    try:
        previous = json.loads(read(status_file)).get("cpu_sample")
    except (ValueError, AttributeError):
        previous = None
    status = hardware(previous)
    status.update(network=network(), battery=battery())

    with tempfile.NamedTemporaryFile(mode="w", dir=directory, delete=False) as output:
        json.dump(status, output)
        os.fchmod(output.fileno(), 0o644)
    os.replace(output.name, status_file)


if __name__ == "__main__":
    main()
