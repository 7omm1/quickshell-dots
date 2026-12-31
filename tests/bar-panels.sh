#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/services" "$tmp/bar"
cp services/{*PanelState,GummyMouseArea,UIState}.qml "$tmp/services/"
cp bar/{CapsuleGeometry,PanelIcon,VolumeCapsule,BatteryCapsule}.qml "$tmp/bar/"
cat > "$tmp/services/ReminderService.qml" <<'QML'
pragma Singleton
import Quickshell
Singleton { property bool alarmPanelOpen: false }
QML
cat > "$tmp/services/System.qml" <<'QML'
pragma Singleton
import Quickshell
Singleton {
    property int batPercent: 70
    property bool batCharging: false
    property bool hasBattery: true
    property bool visualsPaused: false
}
QML
cat > "$tmp/services/Audio.qml" <<'QML'
pragma Singleton
import Quickshell
Singleton {
    property real outputVolume: 0.5
    property bool outputMuted: false
    function volumeIcon(volume, muted) { return "V" }
}
QML
{
    echo 'pragma Singleton'
    echo 'import Quickshell'
    echo 'import QtQuick'
    echo 'Singleton {'
    for prop in fg accent bgCard bgCardHover borderCard borderFocus rose shadow shadowSoft tintActive tintHover; do
        echo "property color $prop: 'white'"
    done
    echo 'readonly property color onAccent: { return "white" }'
    echo 'property int fontSm: 12; property int barHeight: 30; property string font: "Sans"'
    echo '}'
} > "$tmp/services/Theme.qml"
cat > "$tmp/shell.qml" <<'QML'
import Quickshell
import QtQuick
import "services"
import "bar"
ShellRoot {
    QtObject {
        id: firstBar
        property var screen: ({name: "DP-1"})
        property var margins: ({left: 7, top: 3})
        property Item contentItem: content
    }
    QtObject {
        id: other
        property var screen: ({name: "DP-2"})
        property var margins: ({left: 0, top: 0})
        property Item contentItem: content
    }
    Item {
        id: content
        Item {
            id: zone
            x: 140; y: 4
            Item {
                id: row
                x: 12; y: 2
                Item { id: tank; x: 6; y: 1; width: 40; height: 20 }
            }
        }
    }
    CapsuleGeometry { id: first; bar: firstBar; target: tank; panelState: BatteryPanelState }
    CapsuleGeometry { bar: other; target: row; panelState: BatteryPanelState }

    FloatingWindow {
        id: window
        visible: true
        property var margins: ({left: 9, top: 4})
        Row {
            id: zoneRow
            x: 100
            Item { id: tray; width: 36; height: 20 }
            Row {
                Item { id: tasks; width: 24; height: 20 }
                VolumeCapsule { id: volume; width: 40; height: 20; state: VolumePanelState }
                PanelIcon { id: wifi; width: 30; height: 20; state: WifiPanelState }
                BatteryCapsule { id: battery; framed: false }
            }
        }
    }

    function check(condition, label) {
        if (!condition) throw new Error(label)
    }

    Timer {
        interval: 50; running: true
        onTriggered: {
            const states = [WifiPanelState, BluetoothPanelState, VolumePanelState, BatteryPanelState, VpnPanelState]
            const names = ["wifi", "bluetooth", "volume", "battery", "vpn"]
            for (let i = 0; i < states.length; ++i) {
                const panel = states[i]
                panel.show()
                states[(i + 1) % states.length].hide()
                check(panel.open && UIState.barPanel === names[i], names[i])
                check(states.filter(state => state.open).length === 1, "exclusive selection")
                panel.toggle()
                check(!panel.open && UIState.barPanel === "", "toggle off")
                panel.toggle()
                check(panel.open, "toggle on")
            }
            VpnPanelState.hide()
            check(first.bounds === Qt.rect(165, 10, 40, 20), "initial bounds")
            check(BatteryPanelState.iconCenter(firstBar.screen) === 185, "first screen")
            check(BatteryPanelState.iconCenter(other.screen) === 152, "second screen")
            zone.x -= 30
            row.y += 2
            check(first.bounds === Qt.rect(135, 12, 40, 20), "ancestor movement")
            tank.width = 60
            firstBar.margins = {left: 12, top: 1}
            check(BatteryPanelState.iconCenter(firstBar.screen) === 170, "resize and margin")
            tank.parent = zone
            check(first.bounds === Qt.rect(128, 6, 60, 20), "reparent")
            zoneRow.forceLayout()
            check(WifiPanelState.iconCenter(window.screen) === 224, "icon center")
            check(BatteryPanelState.iconCenter(window.screen) > 239, "battery tank")
            check(VolumePanelState.iconCenter(window.screen) === 189, "layout center")
            tray.width = 60
            zoneRow.forceLayout()
            check(VolumePanelState.iconCenter(window.screen) === 213, "tray width")
            tasks.visible = false
            tasks.parent.forceLayout()
            check(VolumePanelState.iconCenter(window.screen) === 189, "task removed")
            volume.jellyX = 1.2
            check(VolumePanelState.iconCenter(window.screen) === 189, "press transform")
            UIState.enterBarPanel("wifi")
            hoverCheck.start()
        }
    }

    Timer {
        id: hoverCheck
        interval: 250
        onTriggered: {
            check(WifiPanelState.open, "hover open")
            UIState.leaveBarPanel("wifi")
            UIState.enterBarPanel("volume")
            switchCheck.start()
        }
    }

    Timer {
        id: switchCheck
        interval: 150
        onTriggered: {
            check(VolumePanelState.open && !WifiPanelState.open, "hover switch")
            console.log("Bar panels passed")
            Qt.quit()
        }
    }
}
QML
HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" XDG_RUNTIME_DIR="$tmp" QT_QPA_PLATFORM=offscreen \
    timeout 5 qs -p "$tmp" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
if grep -Eq "TypeError|ReferenceError|Binding loop|Cannot assign|Unable to assign" "$tmp/log"; then cat "$tmp/log"; exit 1; fi
grep -q 'Bar panels passed' "$tmp/log" || { cat "$tmp/log"; exit 1; }
echo 'Bar panels passed'
