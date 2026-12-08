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
    property bool casting: false
    property bool avahi: false
    property string avahiService: "unknown"
    property bool nm: false
    property bool p2p: false
    property bool busy: false
    property string message: ""

    readonly property string helper: Quickshell.env("HOME") + "/.config/quickshell/scripts/cast-helper.sh"

    function refresh() {
        if (!statusProc.running) statusProc.running = true
    }

    function startCast() {
        if (busy) return
        busy = true
        message = "Abriendo el buscador de pantallas…"
        action.command = ["bash", helper, "start"]
        action.running = true
    }

    function stopCast() {
        if (busy) return
        busy = true
        message = "Deteniendo transmisión…"
        action.command = ["bash", helper, "stop"]
        action.running = true
    }

    function prepareSystem() {
        if (busy) return
        busy = true
        message = "Instalando dependencias y preparando el descubrimiento…"
        action.command = ["bash", helper, "prepare"]
        action.running = true
    }

    Component.onCompleted: refresh()

    Connections {
        target: UIState
        function onToolDialogChanged() {
            if (UIState.toolDialog === "cast") root.refresh()
        }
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
                        root.casting = line.slice(8) === "1"
                    else if (line.startsWith("AVAHI="))
                        root.avahi = line.slice(6) === "1"
                    else if (line.startsWith("AVAHI_SERVICE="))
                        root.avahiService = line.slice(14)
                    else if (line.startsWith("NM="))
                        root.nm = line.slice(3) === "1"
                    else if (line.startsWith("P2P="))
                        root.p2p = line.slice(4) === "1"
                }
            }
        }
    }

    Process {
        id: action
        command: ["bash", "-c", "true"]
        stdout: StdioCollector { id: actionOut }

        onExited: function(code) {
            root.busy = false
            const txt = (actionOut.text || "").trim()
            if (code === 0) {
                if (txt.indexOf("STARTED") >= 0)
                    root.message = "Buscador abierto. Elige tu TV o dispositivo en GNOME Network Displays."
                else if (txt.indexOf("STOPPED") >= 0)
                    root.message = "Transmisión detenida"
                else if (txt.indexOf("READY_WITHOUT_AVAHI") >= 0)
                    root.message = "Avahi no está activo. Miracast puede funcionar con Wi-Fi Direct; Chromecast necesita descubrimiento en la misma Wi-Fi."
                else if (txt.indexOf("READY") >= 0)
                    root.message = "Servicios listos. Vuelve a pulsar para buscar pantallas."
                else
                    root.message = txt !== "" ? txt : "Listo"
            } else {
                if (txt.indexOf("NEED_AVAHI") >= 0)
                    root.message = "Falta Avahi. Pulsa «Preparar sistema» y acepta la autenticación."
                else if (txt.indexOf("MISSING") >= 0)
                    root.message = "No se pudo instalar gnome-network-displays. Revisa la autenticación del sistema e inténtalo otra vez."
                else
                    root.message = txt !== "" ? txt : "No se pudo iniciar la transmisión"
            }
            refreshTimer.restart()
        }
    }

    Timer {
        id: refreshTimer
        interval: 900
        onTriggered: { root.refresh(); compatTimer.start() }
    }

    Timer {
        id: compatTimer
        interval: 2500
        onTriggered: root.refresh()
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
                    text: root.avahi ? "Avahi activo (descubrimiento listo)"
                        : (root.avahiService === "missing" ? "Avahi no instalado en el sistema" : "Avahi detenido")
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
                    text: root.p2p ? "Wi-Fi Direct (P2P) disponible" : "Sin adaptador Wi-Fi P2P"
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
        icon: root.casting ? "󰓛" : "󰑮"
        label: root.busy ? "Preparando…"
            : (root.casting ? "Cerrar buscador"
            : (root.available ? "Buscar TV o dispositivo" : "Instalar y buscar"))
        ink: root.casting ? Theme.rose : Theme.foam
        active: root.casting
        onAct: root.casting ? root.stopCast() : root.startCast()
    }

    MiniBtn {
        Layout.fillWidth: true
        visible: !root.available || !root.avahi
        icon: "󰒓"
        label: root.busy ? "Preparando sistema…" : "Preparar sistema"
        ink: Theme.gold
        onAct: root.prepareSystem()
    }

    Text {
        Layout.fillWidth: true
        text: "Compatible con Miracast (Wi-Fi Direct) y Chromecast. En la TV activa Screen Mirroring / Wireless Display; para Chromecast, conecta ambos a la misma Wi-Fi. AirPlay no está soportado."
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
