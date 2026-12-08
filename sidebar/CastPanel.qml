import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../services"

ColumnLayout {
    id: root
    Layout.fillWidth: true
    spacing: 6

    property bool available: false
    property bool pickerOpen: false
    property bool avahi: false
    property bool p2p: false
    property bool busy: false
    property string message: ""

    readonly property string helper: Quickshell.shellDir + "/scripts/cast-helper.sh"

    function refresh() {
        if (!statusProc.running) statusProc.running = true
    }

    function runAction(operation, pendingMessage) {
        if (busy) return
        busy = true
        message = pendingMessage
        action.command = ["bash", helper, operation]
        action.running = true
    }

    Timer {
        interval: 3000
        repeat: true
        running: UIState.toolDialog === "cast"
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: statusProc
        command: ["bash", root.helper, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = String(this.text || "").split("\n")
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim()
                    if (line.startsWith("AVAILABLE="))
                        root.available = line.slice(10) === "1"
                    else if (line.startsWith("RUNNING="))
                        root.pickerOpen = line.slice(8) === "1"
                    else if (line.startsWith("AVAHI="))
                        root.avahi = line.slice(6) === "1"
                    else if (line.startsWith("P2P="))
                        root.p2p = line.slice(4) === "1"
                }
            }
        }
    }

    Process {
        id: action
        stdout: StdioCollector { id: actionOut }
        stderr: StdioCollector {}

        onExited: function(code) {
            root.busy = false
            const result = (actionOut.text || "").trim()
            if (code !== 0) {
                root.message = result || "No se pudo completar la operación."
            } else if (result === "STARTED" || result === "STARTED_WITHOUT_AVAHI") {
                root.message = "Elige tu TV en GNOME Network Displays. El selector de Hyprland te permitirá elegir qué pantalla compartir."
                if (result === "STARTED_WITHOUT_AVAHI")
                    root.message += " Activa Avahi con «Preparar» para buscar Chromecast."
            } else if (result === "STOPPED") {
                root.message = "Buscador cerrado."
            } else if (result === "READY") {
                root.message = "Todo listo. Pulsa «Buscar TV o dispositivo»."
            } else if (result === "READY_WITHOUT_AVAHI") {
                root.message = "La aplicación está instalada. Activa Avahi para buscar Chromecast."
            }
            root.refresh()
        }
    }

    // ── Estado del sistema ──
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: statusCol.implicitHeight + 16
        radius: Theme.radiusMd
        color: Theme.bgSurface
        border.width: 1
        border.color: Theme.borderCard

        ColumnLayout {
            id: statusCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 8
            }
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: root.avahi ? "󰄳" : "󰅖"
                    color: root.avahi ? Theme.foam : Theme.rose
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                Text {
                    Layout.fillWidth: true
                    text: root.avahi ? "Avahi activo para Chromecast" : "Avahi inactivo"
                    color: Theme.fgMute
                    font.family: Theme.font
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: root.p2p ? "󰄳" : "󰅖"
                    color: root.p2p ? Theme.foam : Theme.rose
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                Text {
                    Layout.fillWidth: true
                    text: root.p2p ? "Wi-Fi Direct (P2P) disponible" : "Wi-Fi Direct no detectado"
                    color: Theme.fgMute
                    font.family: Theme.font
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }
            }
        }
    }

    MiniBtn {
        Layout.fillWidth: true
        icon: root.pickerOpen ? "󰓛" : "󰑮"
        label: root.busy ? "Preparando…"
            : (root.pickerOpen ? "Cerrar buscador"
            : (root.available ? "Buscar TV o dispositivo" : "Instalar y buscar"))
        ink: root.pickerOpen ? Theme.rose : Theme.foam
        active: root.pickerOpen
        onAct: root.pickerOpen
            ? root.runAction("stop", "Cerrando el buscador…")
            : root.runAction("start", root.available
                ? "Abriendo el buscador de pantallas…"
                : "Instalando GNOME Network Displays…")
    }

    MiniBtn {
        Layout.fillWidth: true
        visible: !root.available || !root.avahi
        icon: "󰒓"
        label: root.busy ? "Preparando sistema…" : "Preparar"
        ink: Theme.gold
        onAct: root.runAction("prepare", "Instalando dependencias y activando Avahi…")
    }

    Text {
        Layout.fillWidth: true
        text: "Para Chromecast, conecta ambos dispositivos a la misma red. Para Miracast, abre Screen Mirroring o Wireless Display en la TV."
        color: Theme.fgMute
        font.family: Theme.font
        font.pixelSize: 9
        wrapMode: Text.WordWrap
    }

    Text {
        visible: root.message !== ""
        Layout.fillWidth: true
        text: root.message
        color: Theme.fgMute
        font.family: Theme.font
        font.pixelSize: 9
        wrapMode: Text.WordWrap
    }
}
