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
mkdir -p "$tmp/scripts" "$tmp/cache"
cp scripts/record.sh "$tmp/scripts/"
cat > "$tmp/bin/gpu-screen-recorder" <<'PY'
#!/usr/bin/env python3
import signal, sys
if "fail" in sys.argv: sys.exit(1)
signal.signal(signal.SIGINT, lambda *_: exit(0))
signal.pause()
PY
printf '#!/bin/sh\necho "$HOME/Videos"\n' > "$tmp/bin/xdg-user-dir"
printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/notify-send"
chmod +x "$tmp/bin/"*
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_RUNTIME_DIR="$tmp" XDG_CACHE_HOME="$tmp/cache"
export PATH="$tmp/bin:$PATH" QT_QPA_PLATFORM=offscreen
cat > "$tmp/shell.qml" <<'QML'
import Quickshell
import QtQuick
import "services"
ShellRoot {
    property int phase: 0
    Timer {
        interval: 400; running: true; repeat: true
        onTriggered: {
            if (phase === 0 && UIState.recording && UIState.recordToken === "123") {
                UIState.stopRecording()
                phase++
            } else if (phase === 1 && !UIState.recording) {
                UIState.startRecording("screen", "test", true, false, false, 60, "high", "mp4")
                phase++
            } else if (phase === 2 && UIState.recording) {
                UIState.stopRecording()
                phase++
            } else if (phase === 3 && !UIState.recording) {
                Quickshell.execDetached(["bash", Quickshell.shellDir + "/scripts/record.sh",
                    "screen", "test", "yes", "no", "no", "60", "high", "mp4", "456"])
                phase++
            } else if (phase === 4 && UIState.recordToken === "456") {
                UIState.stopRecording()
                phase++
            } else if (phase === 5 && !UIState.recording) {
                UIState.startRecording("screen", "fail", true, false, false, 60, "high", "mp4")
                phase++
            } else if (phase === 6 && !UIState.recording && UIState.recordToken === "") {
                console.log("Recording passed")
                Qt.quit()
            }
        }
    }
}
QML
bash "$tmp/scripts/record.sh" screen test yes no no 60 high mp4 123 &
owner=$!
cleanup() {
    token=$(bash "$tmp/scripts/record.sh" status)
    if [[ -n "$token" ]]; then bash "$tmp/scripts/record.sh" stop "$token"; fi
    wait "$owner" || true
    rm -rf -- "$tmp"
}
trap cleanup EXIT
timeout 9 qs -p "$tmp" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
grep -q 'Recording passed' "$tmp/log" || { cat "$tmp/log"; exit 1; }
echo 'Recording passed'
