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
cat > "$tmp/bin/hyprsunset" <<'SH'
#!/bin/bash
echo "$$" > "$HOME/light"
trap 'rm -f "$HOME/light"' EXIT
sleep 1
SH
cat > "$tmp/bin/pgrep" <<'SH'
#!/bin/bash
test -s "$HOME/light"
SH
cat > "$tmp/bin/pkill" <<'SH'
#!/bin/bash
rm -f "$HOME/light"
SH
chmod +x "$tmp/bin/"*
cat > "$tmp/shell.qml" <<'QML'
import Quickshell
import QtQuick
import "services"
ShellRoot {
    property int phase: 0
    Timer {
        interval: 500; running: true; repeat: true
        onTriggered: {
            if (phase === 0 && UIState.nightLight) UIState.toggleNightLight()
            else if (phase === 1 && !UIState.nightLight) UIState.toggleNightLight()
            else if (phase === 2 && UIState.nightLight) {}
            else if (phase === 3 && !UIState.nightLight) {
                console.log("Night light passed")
                Qt.quit()
            } else return
            phase++
        }
    }
}
QML
echo 99999999 > "$tmp/light"
PATH="$tmp/bin:$PATH" HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_RUNTIME_DIR="$tmp" QT_QPA_PLATFORM=offscreen \
    timeout 6 qs -p "$tmp" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
grep -q 'Night light passed' "$tmp/log" || { cat "$tmp/log"; exit 1; }
echo 'Night light passed'
