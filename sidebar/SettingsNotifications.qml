import Quickshell
import QtQuick
import QtQuick.Layouts
import "../services"

ColumnLayout {
    Layout.fillWidth: true
    spacing: 12

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: options.implicitHeight + 28
        radius: Theme.radiusMd
        color: Theme.tint
        border.color: Theme.borderCard

        ColumnLayout {
            id: options
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            SettingRow {
                icon: "󰂛"
                title: "No molestar"
                on: UIState.dnd
                onToggled: UIState.toggleDnd()
            }
            SettingRow {
                icon: "󰂚"
                title: "Ventanas emergentes"
                on: UIState.notifPopups
                onToggled: UIState.notifPopups = !UIState.notifPopups
            }
            MiniBtn {
                icon: "󰂞"
                label: "Enviar aviso de prueba"
                onAct: Quickshell.execDetached(["notify-send", "--app-name=Quickshell", "Aviso de prueba", "Enviado desde Ajustes."])
            }
        }
    }

    SettingsHeading {
        text: "Avisos recientes"
    }

    SettingsCaption {
        visible: AlertCenter.count === 0
        text: "No hay avisos recientes."
    }

    Repeater {
        model: AlertCenter.alerts.slice(0, 5)
        delegate: Rectangle {
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: info.implicitHeight + 22
            radius: Theme.radiusMd
            color: Theme.tint
            border.color: Theme.borderCard

            ColumnLayout {
                id: info
                anchors.fill: parent
                anchors.margins: 11
                spacing: 4

                SettingsCaption {
                    text: modelData.appName + " · " + modelData.time
                }
                SettingsInfoLabel {
                    Layout.fillWidth: true
                    font.bold: true
                    text: modelData.title
                }
                SettingsCaption {
                    visible: !!modelData.body
                    text: modelData.body
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
            }
        }
    }
}
