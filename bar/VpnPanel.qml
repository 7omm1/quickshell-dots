import QtQuick
import QtQuick.Layouts
import "../services"

ColumnLayout {
    readonly property bool preview: System.vpnPreview && System.vpnName === "" && System.vpnTunnel === ""
    spacing: 10

    function bytes(value) {
        if (value < 0 || !isFinite(value)) return "No disponible"
        const units = ["B", "KiB", "MiB", "GiB", "TiB"]
        let unit = 0
        while (value >= 1024 && unit < units.length - 1) { value /= 1024; unit++ }
        return (unit === 0 ? value.toFixed(0) : value.toFixed(1)) + " " + units[unit]
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Rectangle {
            width: 40; height: 40; radius: 13
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28)
            Text {
                anchors.centerIn: parent
                text: "󰒃"
                color: Theme.accent
                font.family: Theme.font
                font.pixelSize: 22
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text {
                text: "VPN"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 14
                font.bold: true
            }
            Text {
                Layout.fillWidth: true
                text: preview ? "Japón" : (System.vpnName || System.vpnTunnel)
                color: Theme.fgMute
                font.family: Theme.font
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }
    }

    Repeater {
        model: [
            { label: "Interfaz del túnel", value: preview ? "tun0" : (System.vpnDevice || System.vpnTunnel) },
            { label: "Dirección VPN", value: preview ? "10.8.0.2/24" : System.vpnAddress },
            { label: "Puerta de enlace", value: preview ? "10.8.0.1" : System.vpnGateway },
            { label: "Recibido", value: preview ? "12.4 MiB" : bytes(System.vpnRx) },
            { label: "Enviado", value: preview ? "3.1 MiB" : bytes(System.vpnTx) }
        ]
        delegate: RowLayout {
            required property var modelData
            Layout.fillWidth: true
            Text {
                text: modelData.label
                color: Theme.fgMute
                font.family: Theme.font
                font.pixelSize: 11
            }
            Item { Layout.fillWidth: true }
            Text {
                text: modelData.value && modelData.value !== "--" ? modelData.value : "No disponible"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
                elide: Text.ElideRight
                Layout.maximumWidth: 145
            }
        }
    }
    Text {
        Layout.fillWidth: true
        text: "Tráfico acumulado de la interfaz VPN"
        color: Theme.fgMute
        font.family: Theme.font
        font.pixelSize: 9
        wrapMode: Text.WordWrap
    }
}
