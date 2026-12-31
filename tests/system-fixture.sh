#!/usr/bin/env bash
mkdir -p "$tmp"/{services,scripts,bin,bar}
cp services/{System,NetworkMonitor,ResourceSampler,GummyMouseArea,BarPanelState,WifiPanelState}.qml "$tmp/services/"
cp bar/WifiPanel.qml "$tmp/bar/"
cat > "$tmp/services/Audio.qml" <<'QML'
pragma Singleton
import Quickshell
Singleton {
    property var output: null
    property real outputVolume: 0
    property bool outputMuted: false
    function volumeIcon(volume, muted) { return "audio" }
    function setOutputVolume(volume) { outputVolume = volume }
    function setOutputMuted(muted) { outputMuted = muted }
}
QML
cat > "$tmp/services/UIState.qml" <<'QML'
pragma Singleton
import Quickshell
Singleton { property string barPanel: "wifi"; property bool leftOpen: false; property int leftSelectedTab: 0 }
QML
cat > "$tmp/services/LockState.qml" <<'QML'
pragma Singleton
import Quickshell
Singleton { property bool locked: false }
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
for tool in bash sh nmcli hyprctl ip brightnessctl; do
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
