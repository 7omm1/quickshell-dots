pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import "../services"
import "../clipboard"
import "../sidebar"

Scope {
    id: root

    property var hoveredWindows: []

    function setPanelHovered(window, hovered) {
        const remaining = hoveredWindows.filter(item => item !== window)
        hoveredWindows = hovered ? [...remaining, window] : remaining
    }

    // Da tiempo para cruzar desde el icono hasta el panel bajo la barra.
    Timer {
        interval: 250
        running: UIState.barPanel !== "" && UIState.hoveredBarPanel === ""
            && root.hoveredWindows.length === 0
        onTriggered: UIState.barPanel = ""
    }

    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: win

            required property var modelData
            readonly property string selectedPanel: UIState.barPanel
            // Conserva el tamaño y el contenido durante la retirada del panel.
            property string lastPanel: ""
            readonly property string sizePanel: selectedPanel || lastPanel
            readonly property Page sizePage: [wifi, vpn, bluetooth, volume, clipboard, battery, alerts, calendarPage]
                .find(page => page.name === sizePanel) ?? volume
            readonly property real cornerRadius: 22
            readonly property real edgeInset: 10 + cornerRadius
            readonly property real leftShift: 16
            readonly property real rightInset: edgeInset + leftShift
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
            margins.top: Theme.barHeight
            implicitHeight: heightLimit

            onSelectedPanelChanged: {
                if (selectedPanel === "") return
                if (frame.progress > 0 && selectedPanel !== lastPanel) {
                    contentBounce.restart()
                } else if (frame.progress === 0) {
                    contentBounce.stop()
                    frame.contentDeformation = 0
                }
                lastPanel = selectedPanel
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
            Component.onDestruction: root.setPanelHovered(win, false)

            Item {
                id: frame

                property real progress: 0
                property real contentDeformation: 0
                readonly property real targetWidth: Math.min(win.sizePage.pageWidth,
                    Math.max(0, parent.width - win.edgeInset - win.rightInset))
                readonly property real minCenterX: win.edgeInset + targetWidth / 2
                readonly property real maxCenterX: parent.width - win.rightInset - targetWidth / 2
                readonly property real centerX: Math.max(minCenterX,
                    Math.min(maxCenterX, win.sizePage.centerX - win.leftShift))
                readonly property real availableWidth: Math.max(0, 2 * Math.min(
                    centerX - win.edgeInset, parent.width - win.rightInset - centerX))

                property real contentWidth: targetWidth
                property real contentHeight: win.sizePage.panelHeight
                readonly property real shoulderRadius: Math.min(win.cornerRadius * progress, height)

                x: centerX - width / 2
                width: Math.min(contentWidth, availableWidth) * (0.55 + 0.45 * progress)
                height: contentHeight * progress

                HoverHandler {
                    enabled: win.selectedPanel !== ""
                    blocking: false
                    onHoveredChanged: root.setPanelHovered(win, hovered)
                }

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

                SequentialAnimation {
                    id: contentBounce

                    NumberAnimation {
                        target: frame
                        property: "contentDeformation"
                        to: 0.028
                        duration: 85
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: frame
                        property: "contentDeformation"
                        to: -0.009
                        duration: 95
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        target: frame
                        property: "contentDeformation"
                        to: 0
                        duration: 100
                        easing.type: Easing.OutCubic
                    }
                }

                DropReveal {
                    target: frame
                    open: win.selectedPanel !== ""
                    openMs: 320
                    closeMs: 220
                }

                Shape {
                    id: background
                    readonly property real shoulder: frame.shoulderRadius
                    readonly property real bottomRadius: Math.min(win.cornerRadius * frame.progress,
                        frame.width / 2, frame.height / 2)
                    x: -shoulder
                    width: frame.width + 2 * shoulder
                    height: frame.height
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        fillColor: Theme.bgShell
                        strokeWidth: 0
                        startX: 0; startY: 0
                        PathLine { x: background.width; y: 0 }
                        PathArc {
                            x: background.width - background.shoulder; y: background.shoulder
                            radiusX: background.shoulder; radiusY: background.shoulder
                            direction: PathArc.Counterclockwise
                        }
                        PathLine { x: background.width - background.shoulder; y: background.height - background.bottomRadius }
                        PathArc {
                            x: background.width - background.shoulder - background.bottomRadius; y: background.height
                            radiusX: background.bottomRadius; radiusY: background.bottomRadius
                            direction: PathArc.Clockwise
                        }
                        PathLine { x: background.shoulder + background.bottomRadius; y: background.height }
                        PathArc {
                            x: background.shoulder; y: background.height - background.bottomRadius
                            radiusX: background.bottomRadius; radiusY: background.bottomRadius
                            direction: PathArc.Clockwise
                        }
                        PathLine { x: background.shoulder; y: background.shoulder }
                        PathArc {
                            x: 0; y: 0
                            radiusX: background.shoulder; radiusY: background.shoulder
                            direction: PathArc.Counterclockwise
                        }
                    }
                }

                Item {
                    anchors.fill: parent
                    clip: true
                    opacity: Math.max(0, (frame.progress - 0.3) / 0.7)

                    Page {
                        id: wifi
                        name: "wifi"
                        pageWidth: 280
                        panelState: WifiPanelState
                        sourceComponent: WifiPanel {}
                    }

                    Page {
                        id: vpn
                        name: "vpn"
                        pageWidth: 280
                        centerX: VpnPanelState.iconX + VpnPanelState.iconW / 2 + win.leftShift
                        panelState: VpnPanelState
                        sourceComponent: VpnPanel {}
                    }

                    Page {
                        id: bluetooth
                        name: "bluetooth"
                        pageWidth: 280
                        panelState: BluetoothPanelState
                        sourceComponent: BluetoothPanel {}
                    }

                    Page {
                        id: volume
                        name: "volume"
                        centerX: VolumePanelState.iconX + VolumePanelState.iconW / 2 + win.leftShift
                        panelState: VolumePanelState
                        sourceComponent: VolumePanel {}
                    }

                    Page {
                        id: clipboard
                        name: "clipboard"
                        pageWidth: 340
                        panelHeight: Math.min(400, win.heightLimit)
                        height: Math.max(0, panelHeight - win.padding * 2)
                        sourceComponent: ClipboardPanel {}
                    }

                    Page {
                        id: battery
                        name: "battery"
                        centerX: BatteryPanelState.batX + BatteryPanelState.batW / 2 + win.leftShift
                        panelState: BatteryPanelState
                        sourceComponent: BatteryPanel {}
                    }

                    Page {
                        id: alerts
                        name: "alerts"
                        pageWidth: 350
                        centerX: AlertCenter.capsuleCX || win.width / 2
                        sourceComponent: AlertPanel { heightLimit: win.heightLimit }
                    }

                    Page {
                        id: calendarPage
                        name: "calendar"
                        readonly property real calendarWidth: (item as CalendarPopup)?.calendarWidth ?? 300

                        pageWidth: (item as CalendarPopup)?.implicitWidth ?? calendarWidth
                        centerX: win.width / 2 + win.leftShift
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
                property real pageWidth: 320
                property real centerX: win.width
                readonly property bool current: win.sizePanel === name
                property real panelHeight: Math.min(win.heightLimit, implicitHeight + win.padding * 2)

                // El calendario conserva su posición al cambiar de altura;
                // el espacio adicional se despliega solo hacia abajo.
                y: name === "calendar" ? win.padding : (parent.height - height) / 2
                x: (parent.width - width) / 2
                width: pageWidth - win.padding * 2
                opacity: current ? 1 : 0
                visible: current || opacity > 0
                enabled: win.selectedPanel === name
                z: current ? 1 : 0

                transform: Scale {
                    origin.x: page.width / 2
                    origin.y: page.height / 2
                    xScale: 1 + frame.contentDeformation
                    yScale: 1 - frame.contentDeformation
                }

                Behavior on opacity {
                    enabled: frame.progress > 0
                    NumberAnimation {
                        duration: page.current ? 300 : 200
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: page.current
                            ? [0.34, 0.88, 0.34, 1, 1, 1]
                            : [0.34, 0.8, 0.34, 1, 1, 1]
                    }
                }

                Binding { target: page.panelState; when: page.panelState !== null; property: "panelX"; value: win.modelData.width - page.pageWidth - win.rightInset }
                Binding { target: page.panelState; when: page.panelState !== null; property: "panelTop"; value: win.margins.top }
                Binding { target: page.panelState; when: page.panelState !== null; property: "panelW"; value: page.pageWidth }
                Binding { target: page.panelState; when: page.panelState !== null; property: "panelH"; value: page.panelHeight }
            }
        }
    }
}
