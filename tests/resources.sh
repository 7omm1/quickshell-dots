#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
source tests/system-fixture.sh
cat > services/AlertCenter.qml <<'QML'
pragma Singleton
import Quickshell
Singleton { function resolveSource(source) {} }
QML
mkdir -p sensors/thermal/thermal_zone0 sensors/power_supply/BAT0
echo 52000 > sensors/thermal/thermal_zone0/temp
echo 60 > sensors/power_supply/BAT0/capacity
echo Discharging > sensors/power_supply/BAT0/status
echo 30000000 > sensors/power_supply/BAT0/energy_now
echo 10000000 > sensors/power_supply/BAT0/power_now
sed -i "s|/sys/class/|$tmp/sensors/|g" services/ResourceSampler.qml
sed -i 's/readonly property bool displaysOff: allDisplaysOff(Hyprland.monitors.values)/property bool displaysOff: false/' services/System.qml
# Accelerate only the battery fallback to verify it survives display sleep.
sed -i 's/^        idleMs: 15000$/        idleMs: 400/' services/ResourceSampler.qml
ln -s /bin/true bin/notify-send
unlink bin/bash
cat > bin/bash <<'SH'
#!/bin/bash
case "$*" in
    *gpu-stats.sh) echo '37,62' ;;
    *sensors/*) exec /bin/bash "$@" ;;
esac
SH
chmod +x bin/bash
cat > shell.qml <<'QML'
import Quickshell
import QtQuick
import Quickshell.Io
import "services"
ShellRoot {
    FileView { id: capacity; path: Quickshell.shellPath("sensors/power_supply/BAT0/capacity") }
    property int samples: 0
    property int step: 0
    property int beforePause: 0
    Connections {
        target: System
        function onResourcesSampled() { samples++ }
    }
    Timer {
        interval: 1300; running: true; repeat: true
        onTriggered: {
            console.log("metrics", step, samples, System.ramTotalGiB, System.cpuTemp, System.gpu, System.batMinutes, System.diskFreeGiB)
            if (step === 0) {
                if (samples !== 1 || !(System.ramTotalGiB > 0) || System.cpuTemp !== 52 ||
                    System.gpu !== 37 || System.batMinutes !== 180 || !(System.diskFreeGiB >= 0)) Qt.quit()
                UIState.leftOpen = true
            } else if (step === 1) {
                if (samples < 2 || !System.coreLoads.length) Qt.quit()
                const off = {name: "DP-1", lastIpcObject: {dpmsStatus: false}}
                const on = {name: "DP-2", lastIpcObject: {dpmsStatus: true}}
                if (!System.allDisplaysOff([off]) || System.allDisplaysOff([off, on]) || System.allDisplaysOff([])) Qt.quit()
                LockState.locked = true
                beforePause = samples
            } else if (step === 2) {
                if (!System.visualsPaused || samples !== beforePause) Qt.quit()
                System.displaysOff = true
                LockState.locked = false
                capacity.setText("19\n")
            } else if (step === 3) {
                if (!System.visualsPaused || samples !== beforePause) Qt.quit()
                if (!System.batWarningVisible || System.batPercent !== 19) Qt.quit()
                System.displaysOff = false
            } else if (step === 4) {
                if (System.visualsPaused || samples <= beforePause) return Qt.quit()
                console.log("Resources passed")
                Qt.quit()
            }
            step++
        }
    }
}
QML
PATH="$tmp/bin:$PATH" HOME="$tmp" XDG_RUNTIME_DIR="$tmp" QT_QPA_PLATFORM=offscreen \
    timeout 10 qs -p "$tmp" > log 2>&1 || { cat log; exit 1; }
grep -q 'Resources passed' log || { cat log; exit 1; }
echo 'Resources passed'
