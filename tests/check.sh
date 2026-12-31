#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
while IFS= read -r -d '' file; do
    bash -n "$file"
done < <(git ls-files -co --exclude-standard -z -- '*.sh')
python3 - <<'PY'
from pathlib import Path
import subprocess

files = subprocess.check_output(["git", "ls-files", "-co", "--exclude-standard", "-z", "--", "*.py"])
for name in files.decode().split("\0"):
    if name:
        compile(Path(name).read_bytes(), name, "exec")
PY
for zone in America/Lima America/New_York Europe/Madrid; do
    TZ="$zone" node tests/alarms.js
done
bash tests/storage.sh
python3 tests/rollback.py
python3 tests/karaoke.py
"${QS_WIFI_PYTHON:-python3}" tests/wifi.py
bash tests/lifecycle.sh
if command -v qs >/dev/null; then
    bash tests/bar-panels.sh
    bash tests/bar-transition.sh
    bash tests/connectivity.sh
    bash tests/resources.sh
    bash tests/voice.sh
    bash tests/recording.sh
    bash tests/night-light.sh
    bash tests/quickshell.sh
    bash tests/karaoke.sh
else
    echo "SKIP tests/quickshell.sh (requires Quickshell)"
fi
