import QtQuick
import QtQuick.Layouts
import "../services"

ColumnLayout {
    spacing: 10

    // ── Cabecera ──────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            width: 40; height: 40; radius: 13
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
            border.width: 1
            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28)

            Text {
                anchors.centerIn: parent
                text: Audio.volumeIcon(Audio.outputVolume, Audio.outputMuted)
                color: Audio.outputMuted ? Theme.rose : Theme.accent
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
                accent: Theme.accent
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
                            // Margen para que el pequeño rebote
                            // del hover no recorte los bordes
                            // contra el Flickable.
                            Layout.leftMargin: 4
                            Layout.rightMargin: 4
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
                                    color: active || outRowMa.containsMouse ? Theme.accent : Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 13
                                }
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
                                    visible: active
                                    text: "󰄬"
                                    color: Theme.accent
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
                            Layout.leftMargin: 4
                            Layout.rightMargin: 4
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
                                    color: profRowMa.containsMouse ? Theme.accent : Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 13
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.label
                                    color: Theme.fgDim
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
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
                accent: Theme.accent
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
                            Layout.leftMargin: 4
                            Layout.rightMargin: 4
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
                                    color: active || inRowMa.containsMouse ? Theme.accent : Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 13
                                }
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
                                    visible: active
                                    text: "󰄬"
                                    color: Theme.accent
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
