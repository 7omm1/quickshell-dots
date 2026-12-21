pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"
import "../clipboard"
import "../sidebar"

Scope {
    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: win

            required property var modelData
            readonly property string selectedPanel: UIState.barPanel
            // Conserva el tamaño y el contenido durante la retirada del panel.
            property string displayedPanel: ""
            readonly property string sizePanel: selectedPanel || displayedPanel
            readonly property Page sizePage: [wifi, bluetooth, volume, clipboard, battery, alerts, calendarPage]
                .find(page => page.name === sizePanel) ?? volume
            readonly property real cornerRadius: 22
            readonly property real padding: 14
            readonly property real heightLimit: Math.max(0, modelData.height - Theme.barH - 20)
            readonly property bool askingPassword: WifiPanelState.open && !!(wifi.item as WifiPanel)?.pwdSsid

            screen: modelData
            visible: selectedPanel !== "" || frame.progress > 0
            color: "transparent"
            WlrLayershell.namespace: "qs-bar-popout"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: askingPassword ? WlrKeyboardFocus.Exclusive
                : UIState.launcherOpen ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand
            anchors.top: true
            anchors.left: true
            anchors.right: true
            margins.top: 60
            implicitHeight: heightLimit

            onSelectedPanelChanged: {
                if (selectedPanel === "") return
                if (frame.progress === 0 || displayedPanel === "") {
                    swapContent.stop()
                    displayedPanel = selectedPanel
                    pages.blend = 1
                } else if (selectedPanel !== displayedPanel || swapContent.running) {
                    swapContent.restart()
                }
                Qt.callLater(function() {
                    if (win.selectedPanel !== "" && !win.askingPassword && !UIState.launcherOpen
                            && win.selectedPanel !== "clipboard")
                        frame.forceActiveFocus()
                })
            }

            Shortcut {
                sequence: "Escape"
                enabled: win.selectedPanel !== ""
                onActivated: {
                    if (win.askingPassword) (wifi.item as WifiPanel).pwdSsid = ""
                    else UIState.barPanel = ""
                }
            }

            mask: Region { item: frame }

            Item {
                id: frame

                property real progress: 0
                property real contentWidth: Math.min(win.sizePage.pageWidth, Math.max(0, parent.width - 20))
                property real contentHeight: win.sizePage.panelHeight
                property real centerX: win.sizePage.centerX

                x: Math.max(10, Math.min(parent.width - width - 10, centerX - width / 2))
                width: contentWidth * (0.55 + 0.45 * progress)
                height: contentHeight * progress

                Behavior on contentWidth {
                    enabled: frame.progress > 0
                    NumberAnimation {
                        duration: 280
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1]
                    }
                }

                Behavior on contentHeight {
                    enabled: frame.progress > 0
                    NumberAnimation {
                        duration: 280
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1]
                    }
                }

                Behavior on centerX {
                    enabled: frame.progress > 0
                    NumberAnimation {
                        duration: 280
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1]
                    }
                }

                DropReveal {
                    target: frame
                    open: win.selectedPanel !== ""
                    openMs: 320
                    closeMs: 220
                }

                ConcaveCorner {
                    x: -r
                    r: Math.min(win.cornerRadius * frame.progress, frame.height)
                    color: Theme.bgShell
                }

                ConcaveCorner {
                    x: frame.width
                    mirror: true
                    r: Math.max(0, Math.min(win.cornerRadius * frame.progress, frame.height,
                        frame.parent.width - frame.x - frame.width - 10))
                    color: Theme.bgShell
                }

                Rectangle {
                    anchors.fill: parent
                    color: Theme.bgShell
                    bottomLeftRadius: win.cornerRadius * frame.progress
                    bottomRightRadius: bottomLeftRadius
                }

                Item {
                    id: pages

                    property real blend: 1

                    anchors.fill: parent
                    clip: true
                    opacity: blend * Math.max(0, (frame.progress - 0.3) / 0.7)

                    SequentialAnimation {
                        id: swapContent

                        NumberAnimation { target: pages; property: "blend"; to: 0; duration: 75; easing.type: Easing.InQuad }
                        ScriptAction {
                            script: {
                                if (win.selectedPanel !== "")
                                    win.displayedPanel = win.selectedPanel
                            }
                        }
                        NumberAnimation { target: pages; property: "blend"; to: 1; duration: 135; easing.type: Easing.OutCubic }
                    }

                    Page {
                        id: wifi
                        name: "wifi"
                        panelState: WifiPanelState
                        sourceComponent: WifiPanel {}
                    }

                    Page {
                        id: bluetooth
                        name: "bluetooth"
                        panelState: BluetoothPanelState
                        sourceComponent: BluetoothPanel {}
                    }

                    Page {
                        id: volume
                        name: "volume"
                        panelState: VolumePanelState
                        sourceComponent: VolumePanel {}
                    }

                    Page {
                        id: clipboard
                        name: "clipboard"
                        pageWidth: 420
                        panelHeight: Math.min(400, win.heightLimit)
                        height: Math.max(0, panelHeight - win.padding * 2)
                        sourceComponent: ClipboardPanel {}
                    }

                    Page {
                        id: battery
                        name: "battery"
                        panelState: BatteryPanelState
                        sourceComponent: BatteryPanel {}
                    }

                    Page {
                        id: alerts
                        name: "alerts"
                        pageWidth: 400
                        centerX: AlertCenter.capsuleCX || win.width / 2
                        sourceComponent: AlertPanel { heightLimit: win.heightLimit }
                    }

                    Page {
                        id: calendarPage
                        name: "calendar"
                        pageWidth: (item as CalendarPopup)?.implicitWidth ?? 300
                        centerX: win.width / 2
                        sourceComponent: CalendarPopup {
                            contentHeight: Math.max(0, frame.height - win.padding * 2)
                        }
                    }
                }
            }

            component Page: Loader {
                id: page

                required property string name
                property var panelState: null
                property real pageWidth: 340
                property real centerX: win.width
                readonly property bool displayed: win.displayedPanel === name
                property real panelHeight: Math.min(win.heightLimit, implicitHeight + win.padding * 2)

                anchors.top: parent.top
                anchors.topMargin: win.padding
                x: name === "calendar" ? win.padding : parent.width - width - win.padding
                width: pageWidth - win.padding * 2
                visible: displayed
                enabled: displayed && win.selectedPanel === name

                Binding { target: page.panelState; when: page.panelState !== null; property: "panelX"; value: win.modelData.width - page.pageWidth - 10 }
                Binding { target: page.panelState; when: page.panelState !== null; property: "panelTop"; value: win.margins.top }
                Binding { target: page.panelState; when: page.panelState !== null; property: "panelW"; value: page.pageWidth }
                Binding { target: page.panelState; when: page.panelState !== null; property: "panelH"; value: page.panelHeight }
            }
        }
    }
}
