#!/usr/bin/env python3
"""Convert Unity launcher D-Bus signals into newline-delimited JSON."""
import json
import re
import signal
import subprocess
import sys


def emit(event):
    print(json.dumps(event, separators=(',', ':')), flush=True)


def monitor(lines):
    kind = None
    sender = None
    strings = []
    key = None
    values = {}
    for raw in lines:
        line = raw.strip()
        if line.startswith('signal '):
            kind = 'update' if 'interface=com.canonical.Unity.LauncherEntry; member=Update' in line else (
                'owner' if 'interface=org.freedesktop.DBus; member=NameOwnerChanged' in line else None)
            match = re.search(r'\bsender=([^ ;]+)', line)
            sender = match.group(1) if match else ''
            strings, values, key = [], {}, None
        elif kind:
            match = re.fullmatch(r'(?:variant\s+)?string "(.*)"', line)
            if match:
                value = match.group(1)
                if kind == 'owner':
                    strings.append(value)
                    if len(strings) == 3 and strings[0].startswith(':') and not strings[2]:
                        emit({'gone': strings[0]})
                elif not strings:
                    strings.append(value)
                elif value in ('progress', 'progress-visible'):
                    key = value
            elif kind == 'update' and key:
                match = re.fullmatch(r'variant\s+(double|boolean)\s+(\S+)', line)
                if match:
                    value = match.group(2)
                    try:
                        values[key] = float(value) if match.group(1) == 'double' else value == 'true'
                    except ValueError:
                        pass
                    key = None
            if kind == 'update' and line == ']' and strings:
                if values:
                    emit({'sender': sender, 'app': strings[0], 'values': values})
                kind = None


def main():
    signal.signal(signal.SIGTERM, lambda _signum, _frame: sys.exit(0))
    command = ['dbus-monitor', '--session',
               "type='signal',interface='com.canonical.Unity.LauncherEntry',member='Update'",
               "type='signal',interface='org.freedesktop.DBus',member='NameOwnerChanged'"]
    try:
        process = subprocess.Popen(command, stdout=subprocess.PIPE, text=True, bufsize=1)
        try:
            monitor(process.stdout)
        finally:
            process.terminate()
            process.wait()
    except (OSError, BrokenPipeError) as error:
        print('task progress monitor:', error, file=sys.stderr)
        return 1
    return process.returncode or 0


if __name__ == '__main__':
    sys.exit(main())
