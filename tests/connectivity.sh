#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
source tests/system-fixture.sh
cat > shell.qml <<'QML'
import Quickshell
import QtQuick
import "services"
import "bar"
ShellRoot {
    WifiPanel { id: panel; width: 280 }
    Connections {
        target: System
        function onWifiListChanged() {
            if (!System.wifiList.length) return
            panel.pwdNetwork = System.wifiList[0]
            if (panel.pwdSsid !== " Casa:5G ") return
            panel.pwdNetwork = null
            if (panel.pwdSsid !== "") return
            System.wifiRequest(System.wifiList[0], false, " abcdef ", false)
        }
        function onWifiAuthResult(network, ok) {
            const demo = Quickshell.env("QS_VPN_DEMO") === "1"
            if (ok && network.ssid === " Casa:5G " && !System.vpnActive
                    && System.vpnPreview === demo && System.vpnVisible === demo) {
                System.vpnName = "real"
                if (System.vpnActive && !System.vpnPreview) console.log("Connectivity passed")
            }
            Qt.quit()
        }
    }
}
QML
for demo in 0 1; do
    PATH="$tmp/bin:$PATH" HOME="$tmp" XDG_RUNTIME_DIR="$tmp" QT_QPA_PLATFORM=offscreen \
        QS_WIFI_DEMO=0 QS_WIFI_PYTHON=python3 QS_VPN_DEMO="$demo" timeout 8 qs -p "$tmp" > log 2>&1 || { cat log; exit 1; }
    grep -q 'Connectivity passed' log || { cat log; exit 1; }
done
echo "Connectivity passed"
cat > shell.qml <<'QML'
import Quickshell
import QtQuick
import "services"
ShellRoot {
    QtObject { id: firstOutput }
    QtObject { id: secondOutput }
    property int step: 0
    Timer {
        interval: 100; running: true; repeat: true
        onTriggered: {
            switch (step++) {
            case 0: System.osdVisible = false; Audio.output = firstOutput; Audio.outputVolume = 0.5; break
            case 1:
                if (System.osdVisible || System.volume !== 0.5) throw new Error("initial output")
                Audio.outputVolume = 0.7; break
            case 2:
                if (!System.osdVisible || System.osdLabel !== "70%") throw new Error("external volume")
                System.osdVisible = false; Audio.outputMuted = true; break
            case 3:
                if (!System.osdVisible || System.osdLabel !== "Mute") throw new Error("external mute")
                System.osdVisible = false; Audio.output = secondOutput; Audio.outputVolume = 0.3; Audio.outputMuted = false; break
            case 4:
                if (System.osdVisible || System.volume !== 0.3 || System.muted) throw new Error("output switch")
                System.setVolume(0.4); break
            case 5:
                if (!System.osdVisible || System.osdLabel !== "40%") throw new Error("local volume")
                System.osdVisible = false; System.toggleMute(); break
            case 6:
                if (!System.osdVisible || System.osdLabel !== "Mute") throw new Error("local mute")
                console.log("Audio passed"); Qt.quit(); break
            }
        }
    }
}
QML
PATH="$tmp/bin:$PATH" HOME="$tmp" XDG_RUNTIME_DIR="$tmp" QT_QPA_PLATFORM=offscreen \
    QS_WIFI_PYTHON=python3 timeout 8 qs -p "$tmp" > log 2>&1 || { cat log; exit 1; }
grep -q 'Audio passed' log || { cat log; exit 1; }
echo "Audio passed"
cat > shell.qml <<'QML'
import Quickshell
import Quickshell.Io
import QtQuick
import "services"
ShellRoot {
    FileView { id: writer; path: Quickshell.shellPath("brightness") }
    Component.onCompleted: {
        System.backlightMax = 200
        System.backlightPath = writer.path
    }
    Timer {
        interval: 300; running: true; repeat: true
        onTriggered: {
            if (System.brightness === 0.4 && !System.osdVisible) writer.setText("82")
            else if (System.brightness === 0.41 && System.osdLabel === "41%") {
                console.log("Brightness passed")
                Qt.quit()
            }
        }
    }
}
QML
echo 80 > brightness
PATH="$tmp/bin:$PATH" HOME="$tmp" XDG_RUNTIME_DIR="$tmp" QT_QPA_PLATFORM=offscreen \
    timeout 2 qs -p "$tmp" > log 2>&1 || { cat log; exit 1; }
grep -q 'Brightness passed' log || { cat log; exit 1; }
echo "Brightness passed"
unlink bin/nmcli
unlink bin/hyprctl
cat > bin/nmcli <<'SH'
#!/bin/bash
if [[ $1 == monitor ]]; then
    if [[ -e "$HOME/reconnect" ]]; then
        echo ethernet:connected:Cable > "$HOME/net"
        exec sleep 20
    fi
    sleep 1
    echo 'wifi:connected:Casa:5G' > "$HOME/net"
    echo changed
    sleep 1
    touch "$HOME/reconnect"
elif [[ ${!#} == dev ]]; then
    cat "$HOME/net"
fi
SH
cat > bin/hyprctl <<'SH'
#!/bin/bash
printf '{"keyboards":[{"main":true,"active_keymap":"%s"}]}\n' "$(cat "$HOME/layout")"
SH
chmod +x bin/nmcli bin/hyprctl
echo English > layout
touch net
cat > shell.qml <<'QML'
import Quickshell
import Quickshell.Io
import QtQuick
import "services"
ShellRoot {
    FileView { id: layout; path: Quickshell.shellPath("layout"); onSaved: System.handleHyprlandEvent("activelayout") }
    property int step: 0
    Timer {
        interval: 100; running: true; repeat: true
        onTriggered: {
            if (step === 0 && System.keyboardLayout === "English" && System.netType === "offline") {
                layout.setText("Spanish")
                step++
            } else if (step === 1 && System.keyboardLayout === "Spanish" && System.netSsid === "Casa:5G") {
                step++
            } else if (step === 2 && System.netType === "ethernet" && System.netSsid === "Cable") {
                console.log("Network events passed")
                Qt.quit()
            }
        }
    }
}
QML
PATH="$tmp/bin:$PATH" HOME="$tmp" XDG_RUNTIME_DIR="$tmp" QT_QPA_PLATFORM=offscreen \
    timeout 10 qs -p "$tmp" > log 2>&1 || { cat log; exit 1; }
grep -q 'Network events passed' log || { cat log; exit 1; }
echo "Network events passed"
