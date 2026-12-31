#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp"/{services,scripts,bin,bar}
cp services/{System,GummyMouseArea,WifiPanelState}.qml "$tmp/services/"
cp bar/WifiPanel.qml "$tmp/bar/"
cat > "$tmp/services/UIState.qml" <<'QML'
pragma Singleton
import Quickshell
Singleton { property string barPanel: "wifi" }
QML
{
    echo 'pragma Singleton'
    echo 'import Quickshell'
    echo 'import QtQuick'
    echo 'Singleton {'
    for prop in accent bgCard bgCardHover bgInput bgSurface borderFocus borderSep fg fgDim fgMute fgSubtle rose; do
        echo "readonly property color $prop: 'white'"
    done
    echo 'readonly property color onAccent: { return "white" }'
    echo 'property int radiusSm: 4; property int radiusLg: 12; property string font: "Sans"'
    echo '}'
} > "$tmp/services/Theme.qml"
cd "$tmp"
# Keep unrelated desktop queries away from the host.
for tool in bash sh nmcli hyprctl ip; do
    ln -s /bin/true "bin/$tool"
done
cat > scripts/wifi.py <<'PY'
import json, sys
network = dict(ssid=" Casa:5G ", active=False, secure=True, uuid="", mode="wpa-psk")
if sys.argv[1] == "scan":
    print(json.dumps(dict(available=True, enabled=True, networks=[network])))
elif sys.argv[1] == "action":
    assert len(sys.argv) == 2
    req = json.load(sys.stdin)
    assert req["network"] == network
    assert req["password"] == " abcdef " and req["remember"] is False
    print("connected")
PY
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
