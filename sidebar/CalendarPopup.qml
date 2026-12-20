import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"

Scope {
    Variants {
        model: UIState.realScreens
        PanelWindow {
            id: panelWin
            required property var modelData
            screen: modelData
            visible: false
            color: "transparent"
            WlrLayershell.namespace: "qs-calendar"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            // Ceder el teclado al buscador mientras esté abierto; al cerrarlo,
            // el editor de recordatorios puede volver a solicitar el foco.
            WlrLayershell.keyboardFocus: UIState.launcherOpen
                ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand
            // Ventana ajustada al panel para no bloquear barra ni otros paneles.
            anchors.top: true; anchors.left: true
            margins.top: 60
            margins.left: Math.max(8, (panelWin.modelData.width
                                       - (Math.ceil(panel.baseW * 1.04) + panel.sideW + panel.cr * 2)) / 2)
            implicitWidth: Math.ceil(panel.baseW * 1.04) + panel.sideW + panel.cr * 2
            // Altura fija para no redimensionar la superficie al animar.
            implicitHeight: panelWin.modelData.height - Theme.barH - 20

            // Al abrirse toma el foco para que ESC funcione de inmediato.
            onVisibleChanged: if (visible) Qt.callLater(function() {
                if (panelWin.visible && !UIState.launcherOpen) panel.forceActiveFocus()
            })

            Connections {
                target: CalendarState
                function onVisibleChanged() {
                    if (CalendarState.visible) {
                        closeAnim.stop()
                        panelWin.visible = true
                        openAnim.restart()
                    } else {
                        openAnim.stop()
                        closeAnim.restart()
                    }
                }
            }

            NumberAnimation {
                id: openAnim
                target: panel
                property: "progress"
                to: 1
                duration: 260
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1]
            }
            NumberAnimation {
                id: closeAnim
                target: panel
                property: "progress"
                to: 0
                duration: 190
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.4, 0, 0.8, 0.4, 1, 1]
                onFinished: if (!CalendarState.visible) panelWin.visible = false
            }

            Shortcut {
                sequence: "Escape"
                onActivated: CalendarState.hide()
            }

            MouseArea {
                x: 0
                y: panel.height
                width: parent.width
                height: Math.max(0, parent.height - panel.height)
                onClicked: UIState.closeAll()
            }

            Item {
                id: panel

                readonly property real cr: 22
                readonly property real baseW: 300
                readonly property real sideW: 290
                readonly property real fullH: Math.min(panelWin.modelData.height - Theme.barH - 20,
                                                         calLayout.implicitHeight + 36)

                // progress drives the reveal; sideT controls the side tab.
                property real progress: 0
                property real sideT: 0

                readonly property real calW: baseW * (0.55 + 0.45 * progress)

                readonly property real windowX: Math.max(8, (panelWin.modelData.width - width) / 2)

                width: calW + sideW * Math.min(sideT, progress)
                height: fullH * progress
                x: (parent.width - width) / 2
                y: 0

                NumberAnimation {
                    id: sideOpenAnim
                    target: panel
                    property: "sideT"
                    to: 1
                    duration: 260
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    id: sideCloseAnim
                    target: panel
                    property: "sideT"
                    to: 0
                    duration: 200
                    easing.type: Easing.InCubic
                }

                Connections {
                    target: CalendarState
                    function onSelectedDateChanged() {
                        if (CalendarState.selectedDate !== "" && CalendarState.visible)
                            sideOpenAnim.restart()
                        else
                            sideCloseAnim.restart()
                    }
                }

                // Concave shoulders merging the panel with the bar
                // (0.6px overlap over the body hides the AA seam)
                ConcaveCorner {
                    x: -r; y: 0
                    r: Math.min(panel.cr * panel.progress, panel.height)
                    color: Theme.bgShell
                }
                ConcaveCorner {
                    x: panel.width; y: 0
                    mirror: true
                    r: Math.min(panel.cr * panel.progress, panel.height)
                    color: Theme.bgShell
                }

                Item {
                    anchors.fill: parent
                    clip: true

                    // Calendar background; right corner squares off while the tab is open
                    Rectangle {
                        x: 0
                        width: panel.calW + (panel.sideT > 0.01 ? 0.5 : 0)
                        height: parent.height
                        color: Theme.bgShell
                        topLeftRadius: 0
                        topRightRadius: 0
                        bottomLeftRadius: panel.cr * panel.progress
                        bottomRightRadius: panel.cr * panel.progress * (1 - panel.sideT)
                    }

                    // Side tab background, flush with the calendar
                    Rectangle {
                        x: panel.calW
                        width: panel.width - panel.calW
                        height: parent.height
                        color: Theme.bgShell
                        topLeftRadius: 0
                        topRightRadius: 0
                        bottomLeftRadius: 0
                        bottomRightRadius: panel.cr * panel.progress
                        visible: x < panel.width - 1
                    }

                    Rectangle {
                        x: panel.calW - 1
                        width: 1
                        height: parent.height
                        color: Theme.borderSep
                        opacity: panel.sideT
                    }

                    // Calendar (always visible)
                    Item {
                        anchors.top: parent.top
                        x: (panel.calW - width) / 2
                        width: panel.baseW - 24

                        opacity: Math.max(0, Math.min(1, (panel.progress - 0.3) / 0.7))

                        ColumnLayout {
                            id: calLayout
                            anchors.top: parent.top
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.topMargin: 18
                            width: panel.baseW - 24
                            MiniCalendar {
                                Layout.fillWidth: true
                            }
                        }
                    }

                    // Reminders tab
                    Item {
                        id: sideContent
                        x: panel.calW
                        width: panel.sideW
                        height: parent.height
                        clip: true
                        visible: panel.sideT > 0.01
                        opacity: Math.max(0, Math.min(1, (panel.sideT - 0.3) / 0.7))

                        ReminderPanel {
                            anchors.fill: parent
                            anchors.topMargin: 18
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            anchors.bottomMargin: 24
                        }
                    }
                }
            }
        }
    }
}
