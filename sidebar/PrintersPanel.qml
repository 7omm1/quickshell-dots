import QtQuick
import QtQuick.Layouts
import Quickshell
import "../services"

ColumnLayout {
    id: root
    Layout.fillWidth: true
    spacing: 8

    readonly property string activePrinter: PrinterService.defaultPrinter !== ""
        ? PrinterService.defaultPrinter
        : (PrinterService.printers.length > 0 ? PrinterService.printers[0].name : "")

    Component.onCompleted: PrinterService.refresh()

    Connections {
        target: UIState
        function onToolDialogChanged() {
            if (UIState.toolDialog === "printers") PrinterService.refresh()
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        MiniBtn {
            Layout.fillWidth: true
            icon: "󰑐"
            label: "Actualizar"
            onAct: PrinterService.refresh()
        }
        MiniBtn {
            Layout.fillWidth: true
            icon: "󰐪"
            label: "Auto USB"
            ink: Theme.foam
            onAct: PrinterService.autoSetup()
        }
        MiniBtn {
            Layout.fillWidth: true
            icon: "󰒓"
            label: "Ajustes"
            onAct: PrinterService.openSettings()
        }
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
            MiniBtn {
                Layout.fillWidth: true
                icon: "󰐪"
                label: "Instalar soporte de impresión"
                ink: Theme.foam
                onAct: Quickshell.execDetached(["bash", "-c",
                    "bash ~/.config/quickshell/scripts/ensure-tools.sh print"])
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
            Text {
                Layout.fillWidth: true
                text: "Al activarlo se conectarán solas las impresoras USB que detecte."
                color: Theme.fgMute
                font.family: Theme.font
                font.pixelSize: 9
                wrapMode: Text.WordWrap
            }
            MiniBtn {
                Layout.fillWidth: true
                icon: "󰐪"
                label: PrinterService.busy ? "Activando…" : "Activar impresión"
                ink: Theme.foam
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

    Text {
        visible: PrinterService.message !== ""
        Layout.fillWidth: true
        text: PrinterService.message
        color: Theme.fgMute
        font.family: Theme.font
        font.pixelSize: 9
        wrapMode: Text.WordWrap
    }

    // ── Impresoras USB detectadas (aunque aún no estén configuradas) ──
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        visible: PrinterService.usbDevices.length > 0

        Text {
            Layout.fillWidth: true
            text: "USB detectado"
            color: Theme.fgMute
            font.family: Theme.font
            font.pixelSize: 9
            font.bold: true
        }

        Repeater {
            model: PrinterService.usbDevices

            delegate: Rectangle {
                id: usbRow
                required property var modelData

                readonly property bool connected: {
                    const ps = PrinterService.printers
                    for (let i = 0; i < ps.length; i++)
                        if (ps[i].uri === modelData.uri) return true
                    return false
                }

                Layout.fillWidth: true
                implicitHeight: usbInner.implicitHeight + 14
                radius: Theme.radiusMd
                color: Theme.bgSurface
                border.width: 1
                border.color: connected ? Theme.foam : Theme.borderCard

                RowLayout {
                    id: usbInner
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: 9
                        rightMargin: 7
                    }
                    spacing: 8

                    Text {
                        text: "󰐪"
                        color: connected ? Theme.foam : Theme.fgMute
                        font.family: Theme.font
                        font.pixelSize: 16
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: usbRow.modelData.name !== ""
                                ? usbRow.modelData.name : usbRow.modelData.uri
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 10
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: usbRow.connected ? "Conectada" : "Lista para conectar"
                            color: Theme.fgMute
                            font.family: Theme.font
                            font.pixelSize: 9
                            elide: Text.ElideRight
                        }
                    }

                    MiniBtn {
                        icon: usbRow.connected ? "󰄳" : "󰐪"
                        label: usbRow.connected ? "Lista" : "Conectar"
                        ink: Theme.foam
                        onAct: {
                            if (!usbRow.connected)
                                PrinterService.addUsb(usbRow.modelData.uri,
                                    usbRow.modelData.make, usbRow.modelData.model)
                        }
                    }
                }
            }
        }
    }

    Repeater {
        model: PrinterService.printers

        delegate: Rectangle {
            required property var modelData

            Layout.fillWidth: true
            implicitHeight: prow.implicitHeight + 14
            radius: Theme.radiusMd
            color: Theme.bgSurface
            border.width: 1
            border.color: Theme.borderCard

            RowLayout {
                id: prow
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: 9
                    rightMargin: 7
                }
                spacing: 8

                Text {
                    text: "󰐪"
                    color: modelData.status === "Imprimiendo" ? Theme.foam : Theme.fgMute
                    font.family: Theme.font
                    font.pixelSize: 16
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5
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
                            visible: modelData.name === PrinterService.defaultPrinter
                            text: "󰓎"
                            color: Theme.gold
                            font.family: Theme.font
                            font.pixelSize: 9
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: (modelData.status || "Lista")
                              + (modelData.uri !== "" ? " · " + modelData.uri : "")
                        color: Theme.fgMute
                        font.family: Theme.font
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                }

                MiniBtn {
                    icon: "󰐪"
                    label: "Prueba"
                    ink: Theme.foam
                    onAct: PrinterService.testPrint(modelData.name)
                }
                MiniBtn {
                    icon: "󰓛"
                    label: "Parar"
                    ink: Theme.rose
                    onAct: PrinterService.cancelPrinter(modelData.name)
                }
            }
        }
    }

    Text {
        visible: PrinterService.available && PrinterService.cupsRunning
                 && PrinterService.printers.length === 0
                 && PrinterService.usbDevices.length === 0
        Layout.fillWidth: true
        text: "Sin impresoras. Conecta una por USB o revisa la red."
        color: Theme.fgMute
        font.family: Theme.font
        font.pixelSize: 9
        wrapMode: Text.WordWrap
    }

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
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            text: modelData.id
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 10
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData.printer + (modelData.user !== "" ? " · " + modelData.user : "")
                            color: Theme.fgMute
                            font.family: Theme.font
                            font.pixelSize: 9
                            elide: Text.ElideRight
                        }
                    }
                    MiniBtn {
                        icon: "󰅖"
                        label: "Cancelar"
                        ink: Theme.rose
                        onAct: PrinterService.cancelJob(modelData.id)
                    }
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        visible: PrinterService.available && PrinterService.connections.length > 0

        Text {
            Layout.fillWidth: true
            text: "Conexiones detectadas"
            color: Theme.fgMute
            font.family: Theme.font
            font.pixelSize: 9
            font.bold: true
        }

        Repeater {
            model: PrinterService.connections.slice(0, 6)

            delegate: Rectangle {
                required property var modelData

                Layout.fillWidth: true
                implicitHeight: 26
                radius: Theme.radiusSm
                color: Theme.bgSurface
                border.width: 1
                border.color: Theme.borderCard

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 8
                        rightMargin: 8
                    }
                    spacing: 6
                    Text {
                        text: modelData.type === "network" ? "󰖟" : "󰐪"
                        color: Theme.fgMute
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                    Text {
                        Layout.fillWidth: true
                        text: modelData.uri
                        color: Theme.fgMute
                        font.family: Theme.font
                        font.pixelSize: 9
                        elide: Text.ElideMiddle
                    }
                }
            }
        }
    }
}
