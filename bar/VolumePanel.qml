import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"
import "../sidebar"

// Módulo de audio: volumen de salida, selector de dispositivo de salida,
// volumen del micrófono y selector de dispositivo de entrada. Se despliega
// desde la barra al hacer clic en el control de volumen; misma forma y
// animación que el resto de paneles.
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
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            // Ventana ajustada al panel para no bloquear barra ni otros paneles.
            anchors.top: true; anchors.right: true
            margins.top: 60
            margins.right: 10
            implicitWidth: Math.ceil(panel.baseW * 1.04) + panel.cr
            implicitHeight: win.modelData.height - Theme.barH - 20

            // Al abrirse toma el foco para que ESC funcione de inmediato.
            onVisibleChanged: if (visible) Qt.callLater(function() { panel.forceActiveFocus() })

            DropReveal {
                target: panel
                open: VolumePanelState.open
                closeMs: 90
            }

            Shortcut {
                sequence: "Escape"
                onActivated: VolumePanelState.hide()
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
                readonly property real rightGap: 10
                readonly property real baseW: 340
                readonly property real fullH: Math.min(win.modelData.height - Theme.barH - 20,
                                                         contentCol.implicitHeight + 28)

                property real progress: 0

                x: parent.width - width
                y: 0
                width: baseW * (0.55 + 0.45 * progress)
                height: Math.max(0, fullH * progress)

                // Suaviza el cambio de altura al desplegar/plegar las listas
                // de dispositivos, sin interferir con la animación de apertura.
                Behavior on height {
                    enabled: panel.progress === 1
                    NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
                }

                Binding {
                    target: VolumePanelState
                    property: "panelX"
                    value: modelData.width - panel.baseW - panel.rightGap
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

                                Text {
                                    visible: Audio.outputs.length === 0 && Audio.profileEntries.length === 0
                                    Layout.fillWidth: true
                                    wrapMode: Text.WordWrap
                                    text: "No se encontraron dispositivos de salida."
                                    color: Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                }

                                Flickable {
                                    id: outScroll
                                    visible: Audio.outputs.length > 0 || Audio.profileEntries.length > 0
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

                                        // Sinks reales de PipeWire (todos los que
                                        // estén conectados: HDMI, Bluetooth, etc.)
                                        Repeater {
                                            model: Audio.outputs

                                            delegate: Rectangle {
                                                property real jellyX: 1
                                                property real jellyY: 1
                                                id: outRow
                                                required property var modelData
                                                readonly property bool active: Audio.isDefaultOutput(modelData)

                                                Layout.fillWidth: true
                                                implicitHeight: 38
                                                radius: Theme.radiusSm
                                                color: outRowMa.containsMouse ? Theme.bgCardHover
                                                    : (active ? Theme.bgSurface : "transparent")

                                                transform: Scale {
                                                    origin.x: outRow.width / 2
                                                    origin.y: outRow.height / 2
                                                    xScale: outRow.jellyX
                                                    yScale: outRow.jellyY
                                                }

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 7
                                                    anchors.rightMargin: 7
                                                    spacing: 8

                                                    Text {
                                                        text: Audio.iconFor(modelData)
                                                        color: active ? Theme.foam : Theme.fgMute
                                                        font.family: Theme.font
                                                        font.pixelSize: 13
                                                    }
                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 0

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: Audio.displayName(modelData)
                                                            color: active ? Theme.fg : Theme.fgDim
                                                            font.family: Theme.font
                                                            font.pixelSize: 11
                                                            font.bold: active
                                                            elide: Text.ElideRight
                                                        }
                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: modelData.name || ""
                                                            color: Theme.fgMute
                                                            font.family: Theme.font
                                                            font.pixelSize: 9
                                                            elide: Text.ElideRight
                                                        }
                                                    }
                                                    Text {
                                                        visible: active
                                                        text: "󰄬"
                                                        color: Theme.foam
                                                        font.family: Theme.font
                                                        font.pixelSize: 12
                                                    }
                                                }

                                                GummyMouseArea {
                                                    id: outRowMa
                                                    anchors.fill: parent
                                                    intensity: 0.55
                                                    onClicked: Audio.setDefaultOutput(modelData)
                                                }
                                            }
                                        }

                                        // Salidas que existen en otro perfil de la
                                        // tarjeta (ej. parlantes en laptops SOF donde
                                        // audífonos y parlantes son perfiles
                                        // excluyentes). Se listan como un dispositivo
                                        // más: al elegirlas se cambia el perfil y
                                        // quedan como sink normal de la lista.
                                        Repeater {
                                            model: Audio.profileEntries

                                            delegate: Rectangle {
                                                property real jellyX: 1
                                                property real jellyY: 1
                                                id: profRow
                                                required property var modelData

                                                Layout.fillWidth: true
                                                implicitHeight: 38
                                                radius: Theme.radiusSm
                                                color: profRowMa.containsMouse ? Theme.bgCardHover : "transparent"

                                                transform: Scale {
                                                    origin.x: profRow.width / 2
                                                    origin.y: profRow.height / 2
                                                    xScale: profRow.jellyX
                                                    yScale: profRow.jellyY
                                                }

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 7
                                                    anchors.rightMargin: 7
                                                    spacing: 8

                                                    Text {
                                                        text: Audio.iconFor({ properties: {}, description: modelData.label, name: "", isSink: true })
                                                        color: Theme.fgMute
                                                        font.family: Theme.font
                                                        font.pixelSize: 13
                                                    }
                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 0

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: modelData.label
                                                            color: Theme.fgDim
                                                            font.family: Theme.font
                                                            font.pixelSize: 11
                                                            elide: Text.ElideRight
                                                        }
                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: modelData.profile
                                                            color: Theme.fgMute
                                                            font.family: Theme.font
                                                            font.pixelSize: 9
                                                            elide: Text.ElideRight
                                                        }
                                                    }
                                                }

                                                GummyMouseArea {
                                                    id: profRowMa
                                                    anchors.fill: parent
                                                    intensity: 0.55
                                                    onClicked: Audio.setCardProfile(modelData)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── Mezclador por aplicación ─────────────────────
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: "APLICACIONES"
                                color: Theme.fgMute
                                font.family: Theme.font
                                font.pixelSize: 9
                                font.bold: true
                                font.letterSpacing: 1
                            }

                            Text {
                                text: Audio.appStreams.length
                                color: Theme.fgSubtle
                                font.family: Theme.font
                                font.pixelSize: 9
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: appsCol.implicitHeight + 20
                            radius: Theme.radiusMd
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderCard

                            ColumnLayout {
                                id: appsCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 10
                                spacing: 6

                                Text {
                                    visible: Audio.appStreams.length === 0
                                    Layout.fillWidth: true
                                    wrapMode: Text.WordWrap
                                    text: "Ninguna aplicación está reproduciendo audio."
                                    color: Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                }

                                Flickable {
                                    id: appsScroll
                                    visible: Audio.appStreams.length > 0
                                    Layout.fillWidth: true
                                    implicitHeight: Math.min(160, appsList.implicitHeight + 2)
                                    contentWidth: width
                                    contentHeight: appsList.implicitHeight
                                    boundsBehavior: Flickable.StopAtBounds
                                    clip: true

                                    ColumnLayout {
                                        id: appsList
                                        width: appsScroll.width
                                        spacing: 2

                                        Repeater {
                                            model: Audio.appStreams

                                            delegate: AppVolumeRow {
                                                required property var modelData
                                                Layout.fillWidth: true
                                                stream: modelData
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
                                    visible: Audio.inputs.length > 0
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
                                                property real jellyX: 1
                                                property real jellyY: 1
                                                id: inRow
                                                required property var modelData
                                                readonly property bool active: Audio.isDefaultInput(modelData)

                                                Layout.fillWidth: true
                                                implicitHeight: 38
                                                radius: Theme.radiusSm
                                                color: inRowMa.containsMouse ? Theme.bgCardHover
                                                    : (active ? Theme.bgSurface : "transparent")

                                                transform: Scale {
                                                    origin.x: inRow.width / 2
                                                    origin.y: inRow.height / 2
                                                    xScale: inRow.jellyX
                                                    yScale: inRow.jellyY
                                                }

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 7
                                                    anchors.rightMargin: 7
                                                    spacing: 8

                                                    Text {
                                                        text: "󰍬"
                                                        color: active ? Theme.iris : Theme.fgMute
                                                        font.family: Theme.font
                                                        font.pixelSize: 13
                                                    }
                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 0

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: Audio.displayName(modelData)
                                                            color: active ? Theme.fg : Theme.fgDim
                                                            font.family: Theme.font
                                                            font.pixelSize: 11
                                                            font.bold: active
                                                            elide: Text.ElideRight
                                                        }
                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: modelData.name || ""
                                                            color: Theme.fgMute
                                                            font.family: Theme.font
                                                            font.pixelSize: 9
                                                            elide: Text.ElideRight
                                                        }
                                                    }
                                                    Text {
                                                        visible: active
                                                        text: "󰄬"
                                                        color: Theme.iris
                                                        font.family: Theme.font
                                                        font.pixelSize: 12
                                                    }
                                                }

                                                GummyMouseArea {
                                                    id: inRowMa
                                                    anchors.fill: parent
                                                    intensity: 0.55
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
