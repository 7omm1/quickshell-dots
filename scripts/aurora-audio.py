#!/usr/bin/env python3
"""Report the current output monitor's audio level for the cover glow."""
import array
import math
import signal
import subprocess
import sys

try:
    capture = subprocess.Popen(
        ["parec", "--device=@DEFAULT_MONITOR@", "--format=s16le", "--rate=16000", "--channels=1"],
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
    )
except OSError:
    sys.exit(1)


def stop(_signum, _frame):
    capture.terminate()
    sys.exit(0)


signal.signal(signal.SIGTERM, stop)
try:
    while True:
        data = capture.stdout.read(1600)
        if len(data) != 1600:
            break
        samples = array.array("h", data)
        if sys.byteorder != "little":
            samples.byteswap()
        rms = math.sqrt(sum(sample * sample for sample in samples) / len(samples)) / 32768
        print(min(1.0, rms * 5), flush=True)
except (BrokenPipeError, KeyboardInterrupt):
    pass
finally:
    capture.terminate()
    capture.wait()
