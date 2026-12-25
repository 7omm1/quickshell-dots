import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"
import "../sidebar"

// Panel de alarma suspendido debajo del reloj.
Scope {
    Variants {
        model: UIState.realScreens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: ReminderService.alarmPanelOpen || panel.progress > 0.001
            color: "transparent"
            WlrLayershell.namespace: "qs-alarm-panel"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors.top: true; anchors.left: true
            margins.top: Theme.barHeight
            margins.left: Math.max(0, (modelData.width - implicitWidth) / 2)
            implicitWidth: 364
            implicitHeight: 210

            DropReveal { target: panel; open: ReminderService.alarmPanelOpen }

            Item {
                id: panel
                property real progress: 0
                readonly property real cr: 22
                width: 320 * (0.55 + 0.45 * progress)
                height: 185 * progress
                x: (parent.width - width) / 2

                ConcaveCorner { x: -r; r: Math.min(panel.cr * panel.progress, panel.height); color: Theme.bgShell }
                ConcaveCorner { x: panel.width; mirror: true; r: Math.min(panel.cr * panel.progress, panel.height); color: Theme.bgShell }
                Item {
                    anchors.fill: parent
                    clip: true
                    Rectangle {
                        anchors.fill: parent
                        color: Theme.bgShell
                        bottomLeftRadius: panel.cr * panel.progress
                        bottomRightRadius: panel.cr * panel.progress
                    }
                    ColumnLayout {
                        anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: 16 }
                        width: 288
                        spacing: 10
                        opacity: Math.max(0, Math.min(1, (panel.progress - 0.3) / 0.7))
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "󰂞  Alarma"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 16
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: ReminderService.currentAlarm ? ReminderService.currentAlarm.event.title : ""
                            elide: Text.ElideRight
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 15
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: ReminderService.currentAlarm ? ReminderService.currentAlarm.time : ""
                            color: Theme.fgDim
                            font.family: Theme.font
                            font.pixelSize: 12
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Repeater {
                                model: ["Posponer 10 min", "Cancelar"]
                                delegate: Rectangle {
                                    required property string modelData
                                    Layout.fillWidth: true
                                    implicitHeight: 36
                                    radius: 18
                                    color: action.containsMouse ? Theme.bgCardHover : Theme.bgCard
                                    border.width: 1
                                    border.color: Theme.borderCard
                                    Text { anchors.centerIn: parent; text: modelData; color: Theme.fg; font.family: Theme.font; font.pixelSize: 11; font.bold: true }
                                    MouseArea {
                                        id: action
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: modelData === "Cancelar" ? ReminderService.dismissAlarm() : ReminderService.snoozeAlarm()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
