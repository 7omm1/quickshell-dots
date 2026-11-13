import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"
import "../sidebar"

// Módulo de audio: volumen de salida, selector de dispositivo de salida,
// volumen del micrófono y selector de dispositivo de entrada. Se despliega
// desde la barra al pasar el cursor sobre el control de volumen; misma forma
// y animación que el resto de paneles.
Scope {
    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: VolumePanelState.open || panel.progress > 0.001
            color: "transparent"
            WlrLayershell.namespace: "qs-volume-panel"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors.top: true; anchors.bottom: true; anchors.left: true; anchors.right: true

            MouseArea {
                id: backdrop
                anchors.fill: parent
                onClicked: (mouse) => {
                    // El panel overlay cubre la barra entera: si el clic cae
                    // sobre el icono de volumen, redirigir al mute en vez de
                    // cerrar (el hover reabriría el panel y tragaria todos
                    // los clics del icono).
                    const s = VolumePanelState
                    if (mouse.x >= s.iconX - s.iconPadX && mouse.x <= s.iconX + s.iconW + s.iconPadX &&
                        mouse.y >= s.iconY - s.iconPadY && mouse.y <= s.iconY + s.iconH + s.iconPadY) {
                        System.toggleMute()
                        return
                    }
                    VolumePanelState.hide()
                }
                z: -1
            }

            DropReveal {
                target: panel
                open: VolumePanelState.open
                closeMs: 90
            }

            Item {
                id: panel

                readonly property real cr: 22
                readonly property real rightGap: 10
                readonly property real baseW: 340
                readonly property real fullH: contentCol.implicitHeight + 28

                property real progress: 0
                property bool outputExpanded: false
                property bool inputExpanded: false

                x: parent.width - width - rightGap
                y: 0
                width: baseW * (0.55 + 0.45 * progress)
                height: Math.max(0, fullH * progress)

                // Suaviza el cambio de altura al desplegar/plegar las listas
                // de dispositivos, sin interferir con la animación de apertura.
                Behavior on height {
                    enabled: panel.progress === 1
                    NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
                }

                Connections {
                    target: VolumePanelState
                    function onOpenChanged() {
                        if (!VolumePanelState.open) {
                            panel.outputExpanded = false
                            panel.inputExpanded = false
                        }
                    }
                }

                Binding {
                    target: VolumePanelState
                    property: "panelX"
                    value: panel.parent.width - panel.baseW - panel.rightGap
                }
                Binding {
                    target: VolumePanelState
                    property: "panelTop"
                    value: 60
                }
                Binding {
                    target: VolumePanelState
                    property: "panelW"
                    value: panel.baseW
                }
                Binding {
                    target: VolumePanelState
                    property: "panelH"
                    value: panel.fullH
                }

                ConcaveCorner {
                    x: -r
                    y: 0
                    r: Math.min(panel.cr * panel.progress, panel.height)
                    color: Theme.bgShell
                }

                Item {
                    id: body
                    anchors.fill: parent
                    clip: true

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.bgShell
                        topLeftRadius: 0
                        topRightRadius: 0
                        bottomLeftRadius: panel.cr * panel.progress
                        bottomRightRadius: panel.cr * panel.progress
                    }

                    ColumnLayout {
                        id: contentCol
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 14
                        anchors.rightMargin: 14
                        width: panel.baseW - 28
                        spacing: 10
                        opacity: Math.max(0, Math.min(1, (panel.progress - 0.3) / 0.7))

                        // ── Cabecera ──────────────────────────────────────
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                width: 40; height: 40; radius: 13
                                color: Qt.rgba(Theme.foam.r, Theme.foam.g, Theme.foam.b, 0.14)
                                border.width: 1
                                border.color: Qt.rgba(Theme.foam.r, Theme.foam.g, Theme.foam.b, 0.28)

                                Text {
                                    anchors.centerIn: parent
                                    text: Audio.volumeIcon(Audio.outputVolume, Audio.outputMuted)
                                    color: Audio.outputMuted ? Theme.rose : Theme.foam
                                    font.family: Theme.font
                                    font.pixelSize: 19
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    text: "Audio"
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: Audio.outputName
                                    color: Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        // ── Salida ────────────────────────────────────────
                        Text {
                            text: "SALIDA"
                            color: Theme.fgMute
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.bold: true
                            font.letterSpacing: 1
                            Layout.topMargin: 2
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: outCol.implicitHeight + 20
                            radius: Theme.radiusMd
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderCard

                            ColumnLayout {
                                id: outCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 10
                                spacing: 8

                                AudioSlider {
                                    Layout.fillWidth: true
                                    value: Audio.outputVolume
                                    muted: Audio.outputMuted
                                    accent: Theme.foam
                                    icon: Audio.volumeIcon(Audio.outputVolume, false)
                                    onMoved: (v) => System.setVolume(v)
                                    onMutePressed: System.toggleMute()
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 1
                                    color: Theme.borderSep
                                }

                                Text {
                                    text: "DISPOSITIVO DE SALIDA"
                                    color: Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 0.5
                                }

                                Item {
                                    Layout.fillWidth: true
                                    implicitHeight: 26

                                    RowLayout {
                                        anchors.fill: parent
                                        spacing: 8

                                        Text {
                                            text: Audio.iconFor(Audio.output)
                                            color: Theme.foam
                                            font.family: Theme.font
                                            font.pixelSize: 14
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: Audio.outputName
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: panel.outputExpanded ? "󰅃" : "󰅀"
                                            color: Theme.fgMute
                                            font.family: Theme.font
                                            font.pixelSize: 12
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: panel.outputExpanded = !panel.outputExpanded
                                    }
                                }

                                Text {
                                    visible: Audio.outputs.length === 0
                                    Layout.fillWidth: true
                                    wrapMode: Text.WordWrap
                                    text: "No se encontraron dispositivos de salida."
                                    color: Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                }

                                Flickable {
                                    id: outScroll
                                    visible: panel.outputExpanded && Audio.outputs.length > 0
                                    Layout.fillWidth: true
                                    implicitHeight: Math.min(190, outList.implicitHeight + 2)
                                    contentWidth: width
                                    contentHeight: outList.implicitHeight
                                    boundsBehavior: Flickable.StopAtBounds
                                    clip: true

                                    ColumnLayout {
                                        id: outList
                                        width: outScroll.width
                                        spacing: 1

                                        Repeater {
                                            model: Audio.outputs

                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool active: Audio.isDefaultOutput(modelData)

                                                Layout.fillWidth: true
                                                implicitHeight: 30
                                                radius: Theme.radiusSm
                                                color: outRowMa.containsMouse ? Theme.bgCardHover
                                                    : (active ? Theme.bgSurface : "transparent")

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 7
                                                    anchors.rightMargin: 7
                                                    spacing: 8

                                                    Text {
                                                        text: Audio.iconFor(modelData)
                                                        color: parent.parent.active ? Theme.foam : Theme.fgMute
                                                        font.family: Theme.font
                                                        font.pixelSize: 13
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: Audio.displayName(modelData)
                                                        color: parent.parent.active ? Theme.fg : Theme.fgDim
                                                        font.family: Theme.font
                                                        font.pixelSize: 11
                                                        font.bold: parent.parent.active
                                                        elide: Text.ElideRight
                                                    }
                                                    Text {
                                                        visible: parent.parent.active
                                                        text: "󰄬"
                                                        color: Theme.foam
                                                        font.family: Theme.font
                                                        font.pixelSize: 12
                                                    }
                                                }

                                                MouseArea {
                                                    id: outRowMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Audio.setDefaultOutput(modelData)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── Entrada ───────────────────────────────────────
                        Text {
                            text: "ENTRADA"
                            color: Theme.fgMute
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.bold: true
                            font.letterSpacing: 1
                            Layout.topMargin: 2
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: inCol.implicitHeight + 20
                            radius: Theme.radiusMd
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderCard

                            ColumnLayout {
                                id: inCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 10
                                spacing: 8

                                AudioSlider {
                                    Layout.fillWidth: true
                                    value: Audio.inputVolume
                                    muted: Audio.inputMuted
                                    accent: Theme.iris
                                    icon: Audio.microphoneIcon(false)
                                    onMoved: (v) => System.setMicVolume(v)
                                    onMutePressed: System.toggleMicMute()
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 1
                                    color: Theme.borderSep
                                }

                                Text {
                                    text: "DISPOSITIVO DE ENTRADA"
                                    color: Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 0.5
                                }

                                Item {
                                    Layout.fillWidth: true
                                    implicitHeight: 26

                                    RowLayout {
                                        anchors.fill: parent
                                        spacing: 8

                                        Text {
                                            text: Audio.microphoneIcon(false)
                                            color: Theme.iris
                                            font.family: Theme.font
                                            font.pixelSize: 14
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: Audio.inputName
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: panel.inputExpanded ? "󰅃" : "󰅀"
                                            color: Theme.fgMute
                                            font.family: Theme.font
                                            font.pixelSize: 12
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: panel.inputExpanded = !panel.inputExpanded
                                    }
                                }

                                Text {
                                    visible: Audio.inputs.length === 0
                                    Layout.fillWidth: true
                                    wrapMode: Text.WordWrap
                                    text: "No se encontraron micrófonos."
                                    color: Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                }

                                Flickable {
                                    id: inScroll
                                    visible: panel.inputExpanded && Audio.inputs.length > 0
                                    Layout.fillWidth: true
                                    implicitHeight: Math.min(190, inList.implicitHeight + 2)
                                    contentWidth: width
                                    contentHeight: inList.implicitHeight
                                    boundsBehavior: Flickable.StopAtBounds
                                    clip: true

                                    ColumnLayout {
                                        id: inList
                                        width: inScroll.width
                                        spacing: 1

                                        Repeater {
                                            model: Audio.inputs

                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool active: Audio.isDefaultInput(modelData)

                                                Layout.fillWidth: true
                                                implicitHeight: 30
                                                radius: Theme.radiusSm
                                                color: inRowMa.containsMouse ? Theme.bgCardHover
                                                    : (active ? Theme.bgSurface : "transparent")

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 7
                                                    anchors.rightMargin: 7
                                                    spacing: 8

                                                    Text {
                                                        text: "󰍬"
                                                        color: parent.parent.active ? Theme.iris : Theme.fgMute
                                                        font.family: Theme.font
                                                        font.pixelSize: 13
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: Audio.displayName(modelData)
                                                        color: parent.parent.active ? Theme.fg : Theme.fgDim
                                                        font.family: Theme.font
                                                        font.pixelSize: 11
                                                        font.bold: parent.parent.active
                                                        elide: Text.ElideRight
                                                    }
                                                    Text {
                                                        visible: parent.parent.active
                                                        text: "󰄬"
                                                        color: Theme.iris
                                                        font.family: Theme.font
                                                        font.pixelSize: 12
                                                    }
                                                }

                                                MouseArea {
                                                    id: inRowMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Audio.setDefaultInput(modelData)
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
        }
    }
}
