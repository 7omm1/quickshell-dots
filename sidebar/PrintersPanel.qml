import QtQuick
import QtQuick.Layouts
import Quickshell
import "../services"

ColumnLayout {
    id: root
    Layout.fillWidth: true
    spacing: 8

    readonly property bool working: PrinterService.busy

    // Impresoras detectadas que aún no están conectadas, sin separar por
    // tipo de conexión.
    readonly property var detectedDevices: {
        const out = []
        const all = (PrinterService.usbDevices || [])
            .concat(PrinterService.networkDevices || [])
        const printers = PrinterService.printers || []
        const seen = {}

        for (let i = 0; i < all.length; i++) {
            const d = all[i]
            const u = String(d.uri || "")
            const h = PrinterService.uriHost(u)
            let connected = false

            for (let j = 0; j < printers.length; j++) {
                const pu = String(printers[j].uri || "")
                if (u !== "" && pu === u) { connected = true; break }
                if (h !== "" && PrinterService.uriHost(pu) === h) { connected = true; break }
            }
            if (connected) continue

            const key = u !== "" ? u : (d.make + "|" + d.model)
            if (seen[key]) continue
            seen[key] = true
            out.push(d)
        }
        return out
    }

    Component.onCompleted: PrinterService.refresh()

    Connections {
        target: UIState
        function onToolDialogChanged() {
            if (UIState.toolDialog === "printers") PrinterService.refresh()
        }
    }

    // ── Acciones rápidas ──
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        MiniBtn {
            Layout.fillWidth: true
            icon: "󰍉"
            label: "Buscar"
            enabled: !root.working
            onAct: PrinterService.search()
        }
        MiniBtn {
            Layout.fillWidth: true
            icon: "󰒓"
            label: "Ajustes"
            enabled: !root.working
            onAct: PrinterService.openSettings()
        }
    }

    // Aviso de autenticación mientras se ejecuta una acción con root.
    Text {
        Layout.fillWidth: true
        visible: root.working
        text: "Si aparece una ventana de contraseña, introdúcela para autorizar el cambio."
        color: Theme.gold
        font.family: Theme.font
        font.pixelSize: 9
        wrapMode: Text.WordWrap
    }

    // ── CUPS apagado o cliente sin instalar ──
    Rectangle {
        Layout.fillWidth: true
        visible: !PrinterService.available
        implicitHeight: cpusBody.implicitHeight + 16
        radius: Theme.radiusMd
        color: Theme.bgSurface
        border.width: 1
        border.color: Theme.borderCard

        ColumnLayout {
            id: cpusBody
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 8
            }
            spacing: 6

            Text {
                Layout.fillWidth: true
                text: "Soporte de impresión no instalado"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 10
                font.bold: true
                wrapMode: Text.WordWrap
            }
            Text {
                Layout.fillWidth: true
                text: "Se instalarán CUPS, utilidades y controladores básicos. Necesita tu contraseña."
                color: Theme.fgMute
                font.family: Theme.font
                font.pixelSize: 9
                wrapMode: Text.WordWrap
            }
            MiniBtn {
                Layout.fillWidth: true
                icon: "󰐪"
                label: root.working ? "Instalando…" : "Instalar soporte de impresión"
                ink: Theme.foam
                enabled: !root.working
                onAct: PrinterService.installSupport()
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        visible: PrinterService.available && !PrinterService.cupsRunning
        implicitHeight: cupsBody.implicitHeight + 16
        radius: Theme.radiusMd
        color: Theme.bgSurface
        border.width: 1
        border.color: Theme.borderCard

        ColumnLayout {
            id: cupsBody
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 8
            }
            spacing: 6

            Text {
                Layout.fillWidth: true
                text: PrinterService.cupsService === "missing"
                    ? "CUPS no está habilitado en el sistema"
                    : "CUPS está apagado"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 10
                font.bold: true
                wrapMode: Text.WordWrap
            }
            MiniBtn {
                Layout.fillWidth: true
                icon: "󰐪"
                label: root.working ? "Activando…" : "Activar impresión"
                ink: Theme.foam
                enabled: !root.working
                onAct: PrinterService.enableCups()
            }
        }
    }

    Text {
        visible: !PrinterService.loaded
        Layout.fillWidth: true
        text: "Buscando impresoras..."
        color: Theme.fgMute
        font.family: Theme.font
        font.pixelSize: 9
    }

    // ── Mensajes de la última operación ──
    Rectangle {
        Layout.fillWidth: true
        visible: PrinterService.message !== ""
        implicitHeight: msgRow.implicitHeight + 14
        radius: Theme.radiusSm
        color: Theme.bgSurface
        border.width: 1
        border.color: Theme.borderCard

        RowLayout {
            id: msgRow
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 7
            }
            spacing: 6
            Text {
                text: root.working ? "󰔟" : "󰄬"
                color: root.working ? Theme.gold : Theme.foam
                font.family: Theme.font
                font.pixelSize: 12
            }
            Text {
                Layout.fillWidth: true
                text: PrinterService.message
                color: Theme.fgDim
                font.family: Theme.font
                font.pixelSize: 9
                wrapMode: Text.WordWrap
            }
        }
    }

    // ── Impresoras detectadas y conectadas ──
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        visible: PrinterService.printers.length > 0
                 || (root.detectedDevices || []).length > 0

        Text {
            Layout.fillWidth: true
            text: "Impresoras"
            color: Theme.fgMute
            font.family: Theme.font
            font.pixelSize: 9
            font.bold: true
        }

        Repeater {
            model: PrinterService.printers

            delegate: Rectangle {
                id: printerCard
                required property var modelData

                readonly property bool isDefault: modelData.name === PrinterService.defaultPrinter

                Layout.fillWidth: true
                implicitHeight: prow.implicitHeight + 14
                radius: Theme.radiusMd
                color: Theme.bgSurface
                border.width: 1
                border.color: modelData.error !== ""
                    ? Theme.rose
                    : (printerCard.isDefault ? Theme.foam : Theme.borderCard)

                ColumnLayout {
                    id: prow
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: 8
                    }
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "󰐪"
                            color: modelData.error !== "" ? Theme.rose : Theme.fgMute
                            font.family: Theme.font
                            font.pixelSize: 16
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.name
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 11
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: printerCard.isDefault
                            text: "󰓎"
                            color: Theme.gold
                            font.family: Theme.font
                            font.pixelSize: 9
                        }
                    }

                    // Solo se muestran errores reales de la impresora.
                    Text {
                        Layout.fillWidth: true
                        visible: modelData.error !== ""
                        text: modelData.error
                        color: Theme.rose
                        font.family: Theme.font
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        MiniBtn {
                            Layout.fillWidth: true
                            visible: !printerCard.isDefault
                            icon: "󰓎"
                            label: "Predeterminar"
                            ink: Theme.gold
                            enabled: !root.working
                            onAct: PrinterService.setDefault(modelData.name)
                        }
                        MiniBtn {
                            Layout.fillWidth: true
                            icon: "󰐪"
                            label: "Prueba"
                            ink: Theme.foam
                            enabled: !root.working
                            onAct: PrinterService.testPrint(modelData.name)
                        }
                        MiniBtn {
                            Layout.fillWidth: true
                            icon: "󰓛"
                            label: "Parar"
                            ink: Theme.rose
                            enabled: !root.working
                            onAct: PrinterService.cancelPrinter(modelData.name)
                        }
                    }
                }
            }
        }

        Repeater {
            model: root.detectedDevices || []

            delegate: Rectangle {
                id: deviceRow
                required property var modelData

                readonly property bool needsCups: String(modelData.uri || "") === ""

                Layout.fillWidth: true
                implicitHeight: deviceInner.implicitHeight + 14
                radius: Theme.radiusMd
                color: Theme.bgSurface
                border.width: 1
                border.color: Theme.borderCard

                RowLayout {
                    id: deviceInner
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: 9
                        rightMargin: 7
                    }
                    spacing: 8

                    Text {
                        text: String(modelData.uri || "").startsWith("usb:") ? "󰐪" : "󰖟"
                        color: Theme.fgMute
                        font.family: Theme.font
                        font.pixelSize: 16
                    }

                    Text {
                        Layout.fillWidth: true
                        text: modelData.name
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 10
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    MiniBtn {
                        icon: "󰐪"
                        label: deviceRow.needsCups
                            ? (root.working ? "…" : "Activar")
                            : (root.working ? "…" : "Conectar")
                        ink: Theme.foam
                        enabled: !root.working
                        onAct: {
                            if (deviceRow.needsCups)
                                PrinterService.enableCups()
                            else
                                PrinterService.addUsb(deviceRow.modelData.uri,
                                    deviceRow.modelData.make, deviceRow.modelData.model)
                        }
                    }
                }
            }
        }
    }

    // ── Sin impresoras ──
    Text {
        visible: PrinterService.available && PrinterService.cupsRunning
                 && PrinterService.printers.length === 0
                 && (root.detectedDevices || []).length === 0
        Layout.fillWidth: true
        text: "Sin impresoras."
        color: Theme.fgMute
        font.family: Theme.font
        font.pixelSize: 9
        wrapMode: Text.WordWrap
    }

    // ── Trabajos en cola ──
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        visible: PrinterService.jobs.length > 0

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: "En cola"
                color: Theme.fgMute
                font.family: Theme.font
                font.pixelSize: 9
                font.bold: true
            }
            MiniBtn {
                icon: "󰓛"
                label: "Detener todo"
                ink: Theme.rose
                enabled: !root.working
                onAct: PrinterService.cancelAll()
            }
        }

        Repeater {
            model: PrinterService.jobs

            delegate: Rectangle {
                required property var modelData

                Layout.fillWidth: true
                implicitHeight: 32
                radius: Theme.radiusSm
                color: Theme.bgSurface
                border.width: 1
                border.color: Theme.borderCard

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 9
                        rightMargin: 7
                    }
                    spacing: 7

                    Text {
                        text: "󰏤"
                        color: Theme.gold
                        font.family: Theme.font
                        font.pixelSize: 13
                    }
                    Text {
                        Layout.fillWidth: true
                        text: modelData.id
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 10
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    MiniBtn {
                        icon: "󰅖"
                        label: "Cancelar"
                        ink: Theme.rose
                        enabled: !root.working
                        onAct: PrinterService.cancelJob(modelData.id)
                    }
                }
            }
        }
    }

}
