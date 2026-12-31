#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cp sidebar/DropReveal.qml bar/PanelTransition.qml "$tmp/"
# Exercise the real frame bindings without a Wayland layer surface or device services.
cat > "$tmp/shell.qml" <<'QML'
pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
ShellRoot {
    Item {
        id: win
        width: 1200
        property string selectedPanel: ""
        readonly property int edgeInset: 32
        readonly property int rightInset: 48
        readonly property int leftShift: 16
        readonly property int cornerRadius: 22
        property var wifi: ({pageWidth: 280, panelHeight: 340, centerX: width})
        property var volume: ({pageWidth: 320, panelHeight: 180, centerX: 776})
        property var sizePage: wifi
        function setPanelHovered(window, hovered) {}
        Item {
QML
sed -n '/^                id: frame$/,/^                Shape {$/p' bar/BarPopout.qml |
    sed '$d;s/root.setPanelHovered/win.setPanelHovered/' >> "$tmp/shell.qml"
cat >> "$tmp/shell.qml" <<'QML'
        }
        function check(ok, label) {
            if (!ok) {
                console.error("Transition failed", label, frame.centerX, frame.width, frame.height, frame.progress)
                Qt.quit()
            }
        }
        Timer {
            property int phase: 0
            property real previous: 0
            interval: 450; running: true; triggeredOnStart: true; repeat: true
            onTriggered: {
                switch (phase++) {
                case 0:
                    win.selectedPanel = "wifi"
                    break
                case 1:
                    win.check(frame.progress === 1 && frame.centerX === 1012, "open")
                    win.sizePage = win.volume
                    win.selectedPanel = "volume"
                    win.check(frame.centerX === 1012 && frame.width === 280, "switch jumped")
                    interval = 70
                    break
                case 2:
                    previous = frame.centerX
                    win.check(previous < 1012 && previous > 760 && frame.width > 280 && frame.width < 320
                              && frame.height > 180 && frame.height < 340, "missing intermediate geometry")
                    win.sizePage = win.wifi
                    win.selectedPanel = "wifi"
                    win.check(frame.centerX === previous, "reversal jumped")
                    break
                case 3:
                    win.check(frame.centerX > previous && frame.centerX < 1012, "reversal")
                    interval = 350
                    break
                case 4:
                    win.check(frame.x === 872 && frame.width === 280 && frame.height === 340, "settled")
                    win.selectedPanel = ""
                    break
                case 5:
                    win.check(frame.progress === 0, "close")
                    console.log("Bar transition passed")
                    Qt.quit()
                }
            }
        }
    }
}
QML
HOME="$tmp" XDG_RUNTIME_DIR="$tmp" QT_QPA_PLATFORM=offscreen \
    timeout 5 qs -p "$tmp" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
if grep -q 'Transition failed' "$tmp/log"; then cat "$tmp/log"; exit 1; fi
grep -q 'Bar transition passed' "$tmp/log" || { cat "$tmp/log"; exit 1; }
echo 'Bar transition passed'
