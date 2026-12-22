import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts
import "../services"

Scope {
    NotificationServer {
        id: ns
        actionsSupported: true
        bodyMarkupSupported: true
        onNotification: (n) => {
            AlertCenter.pushNotification(n)
            if (UIState.dnd) return
            n.tracked = true
            // Mantiene solo la última ventana de una notificación idéntica.
            const tracked = ns.trackedNotifications.values.slice()
            for (let i = 0; i < tracked.length; i++) {
                const old = tracked[i]
                if (old !== n && old.appName === n.appName && old.appIcon === n.appIcon
                        && old.summary === n.summary && old.body === n.body
                        && old.urgency === n.urgency)
                    old.dismiss()
            }
        }
    }

    Connections {
        target: UIState
        function onDndChanged() {
            if (!UIState.dnd) return
            const tracked = ns.trackedNotifications.values.slice()
            for (let i = 0; i < tracked.length; i++) tracked[i].dismiss()
        }
    }

    Variants {
        model: UIState.realScreens
        PanelWindow {
            required property var modelData
            screen: modelData
            // Toasts clásicos opcionales (UIState.notifPopups). Por defecto las
            // notificaciones viven en el carrusel de la barra y el AlertPanel.
            visible: UIState.notifPopups && !UIState.dnd && ns.trackedNotifications.values.length > 0
            color: "transparent"
            WlrLayershell.namespace: "qs-notifications"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            // Ventana ajustada a las tarjetas: no captura clics fuera de ellas.
            anchors.top: true; anchors.right: true
            margins.top: 60 + Theme.barH + 16
            margins.right: 14
            implicitWidth: notifColumn.width
            implicitHeight: notifColumn.implicitHeight

            Column {
                id: notifColumn
                x: 0
                y: 0
                width: 360
                spacing: 10

                Repeater {
                    model: ns.trackedNotifications
                    Rectangle {
                        required property var modelData
                        property var n: modelData

                        width: 360
                        implicitHeight: nc.implicitHeight + 28
                        color: Theme.bgShell
                        radius: Theme.radiusLg
                        border.color: hoverArea.containsMouse ? Theme.borderFocus : Theme.borderCard
                        border.width: 1

                        ColumnLayout {
                            id: nc
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                            spacing: 5

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Text { text: "󰂚"; color: Theme.accent; font.family: Theme.font; font.pixelSize: 16 }
                                Text {
                                    text: n.appName || "Sistema"
                                    color: Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    font.bold: true
                                    Layout.fillWidth: true
                                }
                                Text {
                                    readonly property var alert: AlertCenter.alerts.find(a =>
                                        a.appName === (n.appName || "Sistema")
                                        && a.appIcon === (n.appIcon || "")
                                        && a.title === (n.summary || "Notificación")
                                        && a.body === (n.body || "") && a.urgency === n.urgency)
                                    visible: alert && alert.repetitions > 1
                                    text: alert ? "×" + alert.repetitions : ""
                                    color: Theme.accent
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                                Rectangle {
                                    width: 22; height: 22; radius: 11
                                    color: closeArea.containsMouse ? Qt.rgba(Theme.rose.r, Theme.rose.g, Theme.rose.b, 0.2) : "transparent"
                                    Text { anchors.centerIn: parent; text: "󰅖"; color: Theme.fgMute; font.family: Theme.font; font.pixelSize: 12 }
                                    MouseArea { id: closeArea; anchors.fill: parent; hoverEnabled: true; onClicked: n.dismiss() }
                                }
                            }

                            Text {
                                text: n.summary
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                visible: (n.body || "") !== ""
                                text: n.body || ""
                                color: Theme.fgDim
                                font.family: Theme.font
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                maximumLineCount: 3
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
                        }

                        MouseArea {
                            id: hoverArea
                            anchors.fill: parent
                            hoverEnabled: true
                            z: -1
                            onClicked: n.dismiss()
                        }

                        Timer {
                            interval: n.expireTimeout > 0 ? n.expireTimeout : 5000
                            running: true
                            onTriggered: n.dismiss()
                        }
                    }
                }
            }
        }
    }
}
