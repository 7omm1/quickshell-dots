import QtQuick
import QtQuick.Layouts
import "../services"

ColumnLayout {
    id: root
    Layout.fillWidth: true
    spacing: 8

    Component.onCompleted: DisplayService.refresh()

    Connections {
        target: UIState
        function onToolDialogChanged() {
            if (UIState.toolDialog === "projection") DisplayService.refresh()
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 6
        rowSpacing: 6

        MiniBtn {
            Layout.fillWidth: true
            icon: "󰍹"
            label: "Duplicar"
            active: DisplayService.mode === "duplicate"
            onAct: DisplayService.setMode("duplicate")
        }
        MiniBtn {
            Layout.fillWidth: true
            icon: "󰍺"
            label: "Extender"
            active: DisplayService.mode === "extend"
            onAct: DisplayService.setMode("extend")
        }
        MiniBtn {
            Layout.fillWidth: true
            icon: "󰐊"
            label: "Solo externa"
            active: DisplayService.mode === "external"
            onAct: DisplayService.setMode("external")
        }
        MiniBtn {
            Layout.fillWidth: true
            icon: "󰌢"
            label: "Solo equipo"
            active: DisplayService.mode === "internal"
            onAct: DisplayService.setMode("internal")
        }
    }

    Text {
        visible: DisplayService.message !== ""
        Layout.fillWidth: true
        text: DisplayService.message
        color: Theme.fgMute
        font.family: Theme.font
        font.pixelSize: 9
        wrapMode: Text.WordWrap
    }

    Repeater {
        model: DisplayService.monitors

        delegate: Rectangle {
            required property var modelData

            Layout.fillWidth: true
            implicitHeight: mrow.implicitHeight + 14
            radius: Theme.radiusMd
            color: Theme.bgSurface
            border.width: 1
            border.color: Theme.borderCard
            opacity: modelData.disabled ? 0.62 : 1.0

            RowLayout {
                id: mrow
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: 9
                    rightMargin: 7
                }
                spacing: 8

                Text {
                    text: modelData.external ? "󰍹" : "󰌢"
                    color: modelData.disabled ? Theme.fgMute : Theme.foam
                    font.family: Theme.font
                    font.pixelSize: 16
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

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
                        Layout.fillWidth: true
                        text: modelData.disabled
                            ? "Desconectada"
                            : (modelData.width + "×" + modelData.height
                               + " · " + modelData.refresh + " Hz"
                               + (modelData.mirrorOf !== "none" ? " · duplicada" : ""))
                        color: Theme.fgMute
                        font.family: Theme.font
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                }

                MiniBtn {
                    label: modelData.disabled ? "Activar" : "Desactivar"
                    ink: modelData.disabled ? Theme.foam : Theme.rose
                    onAct: DisplayService.toggleOutput(modelData.name)
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        MiniBtn {
            Layout.fillWidth: true
            icon: "󰑐"
            label: "Actualizar"
            onAct: DisplayService.refresh()
        }
    }
}
