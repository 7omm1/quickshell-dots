import Quickshell
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../services"

Rectangle {
    id: root
    implicitHeight: 78
    radius: Theme.radiusLg
    color: Theme.bgCard
    border.color: Theme.borderCard
    border.width: 1

    function run(cmd) { Quickshell.execDetached(["bash", "-c", cmd]) }

    RowLayout {
        anchors { fill: parent; margins: 12 }
        spacing: 14

        Item {
            Layout.preferredWidth: 52
            Layout.preferredHeight: 52
            Layout.alignment: Qt.AlignVCenter

            Image {
                id: img
                anchors.fill: parent
                source: System.avatar !== "" ? "file://" + System.avatar : ""
                sourceSize: Qt.size(104, 104)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }
            Rectangle { id: mask; anchors.fill: parent; radius: width / 2; visible: false }
            OpacityMask { anchors.fill: parent; source: img; maskSource: mask; visible: img.status === Image.Ready }

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                visible: img.status !== Image.Ready
                color: Qt.rgba(1, 1, 1, 0.07)
                border.color: Theme.borderFocus
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: System.distroGlyph
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 26
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: (System.distro !== "" ? System.distro : System.username) + " " + System.distroGlyph
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 13
                    font.bold: true
                    elide: Text.ElideRight
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "󰅐 " + (System.uptime !== "" ? System.uptime : "activo")
                    color: Theme.fgDim
                    font.family: Theme.font
                    font.pixelSize: 11
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: [
                        { icon: "󰌾", hot: false, cmd: "hyprlock" },
                        { icon: "󰍃", hot: false, cmd: "hyprshutdown -t 'Cerrando sesión...' --vt 1" },
                        { icon: "󰜉", hot: false, cmd: "systemctl reboot" },
                        { icon: "󰐥", hot: true,  cmd: "systemctl poweroff" }
                    ]
                    delegate: Item {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 30

                        PwrBtn {
                            anchors.centerIn: parent
                            icon: modelData.icon
                            hot: modelData.hot
                            onAct: { RightSidebarState.hide(); root.run(modelData.cmd) }
                        }
                    }
                }
            }
        }
    }
}
