#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/services" "$tmp/bin"
cp services/UIState.qml "$tmp/services/"
cat > "$tmp/services/Theme.qml" <<'QML'
pragma Singleton
import Quickshell
Singleton { property string font: "Sans"; property int barHeight: 30 }
QML
cat > "$tmp/services/ReminderService.qml" <<'QML'
pragma Singleton
import Quickshell
Singleton { property bool alarmPanelOpen: false }
QML
cat > "$tmp/shell.qml" <<'QML'
import Quickshell
import QtQuick
import "services"
ShellRoot {
    property int phase: 0
    property bool failed: false
    Timer {
        interval: 50; running: true; repeat: true
        onTriggered: {
            if (phase === 0 && UIState.voiceListening && UIState.voiceBands[0] === 0.3) phase = 1
            else if (phase === 1 && UIState.voiceListening && UIState.voiceBands[0] === 0.7) phase = 2
            else if (phase === 2 && !UIState.voiceListening && UIState.voiceBands.length === 0) phase = 3
            else if (phase === 3 && UIState.voiceListening && UIState.voiceBands[0] === 0.9) phase = 4
            else if (phase === 4 && !UIState.voiceListening) {
                console.log("Voice passed"); Qt.quit()
            }
        }
    }
}
QML
cat > "$tmp/writer.py" <<'PY'
import json, os, pathlib, time
directory = pathlib.Path(os.environ['XDG_RUNTIME_DIR']) / ('quickshell-voice-' + str(os.getuid()))
def write(band):
    temp = directory / 'state.tmp'
    temp.write_text(json.dumps({'phase': 'listening', 'updated': time.time(), 'bands': [band]}))
    os.replace(temp, directory / 'state.json')
time.sleep(1)
write(0.3)
time.sleep(0.4)
write(0.7)
time.sleep(2.5)
write(0.9)
time.sleep(0.4)
(directory / 'state.json').unlink()
PY
XDG_RUNTIME_DIR="$tmp" python3 "$tmp/writer.py" &
writer=$!
HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_RUNTIME_DIR="$tmp" QT_QPA_PLATFORM=offscreen \
    timeout 8 qs -p "$tmp" > "$tmp/log" 2>&1 || { cat "$tmp/log"; wait "$writer" || true; exit 1; }
wait "$writer"
grep -q 'Voice passed' "$tmp/log" || { cat "$tmp/log"; exit 1; }
echo 'Voice passed'
