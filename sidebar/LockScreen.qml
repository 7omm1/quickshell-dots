import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"

// Bloqueo de sesión integrado. La superficie completa queda transparente para
// que Hyprland desenfoque el escritorio; encima se dibuja una tarjeta del
// tamaño de una ventana, centrada y con márgenes amplios.
Scope {
    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: win
            required property var modelData

            readonly property bool primary: UIState.realScreens.length === 0
                || UIState.realScreens[0].name === modelData.name

            screen: modelData
            visible: LockState.locked
            color: "transparent"
            WlrLayershell.namespace: "qs-lock"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: win.primary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true

            onVisibleChanged: {
                if (visible && win.primary)
                    Qt.callLater(function() { passField.forceActiveFocus() })
            }

            // Velo muy tenue fuera de la tarjeta: el blur del compositor hace el resto.
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0.035, 0.030, 0.055, 0.20)
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                z: 1
            }

            // ── Tarjeta de bloqueo (tamaño ventana, no pantalla completa) ──
            Rectangle {
                id: card
                visible: win.primary
                anchors.centerIn: parent
                width: Math.min(parent.width - 140, Math.round(parent.width * 0.70))
                height: Math.min(parent.height - 120, Math.round(parent.height * 0.78))
                radius: 30
                clip: true
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.10)
                z: 2

                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: Qt.rgba(0.078, 0.071, 0.114, 0.86) }
                    GradientStop { position: 0.55; color: Qt.rgba(0.055, 0.047, 0.086, 0.90) }
                    GradientStop { position: 1.0; color: Qt.rgba(0.035, 0.030, 0.055, 0.93) }
                }

                ColumnLayout {
                    id: cardBody
                    anchors.centerIn: parent
                    width: Math.min(card.width - 160, 420)
                    spacing: 12

                    property real shakeX: 0
                    transform: Translate { x: cardBody.shakeX }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Clock.time
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 58
                        font.weight: Font.Light
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Clock.dayShort
                        color: Theme.fgDim
                        font.family: Theme.font
                        font.pixelSize: 12
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        width: 42
                        height: 2
                        radius: 1
                        color: Theme.accent
                        opacity: 0.85
                    }

                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 8
                        width: 82
                        height: 82

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                            border.width: 1.5
                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                        }

                        Text {
                            anchors.centerIn: parent
                            text: String(System.username || "?").charAt(0).toUpperCase()
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 30
                            font.bold: true
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: System.username
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 16
                        font.bold: true
                    }

                    Rectangle {
                        id: passBox
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 4
                        width: cardBody.width
                        height: 44
                        radius: 14
                        color: Theme.bgInput
                        border.width: 1
                        border.color: LockState.errorText !== "" ? Theme.rose : Theme.borderCard
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 12
                            spacing: 9

                            Text {
                                text: "󰌾"
                                color: LockState.errorText !== "" ? Theme.rose : Theme.fgMute
                                font.family: Theme.font
                                font.pixelSize: 16
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                TextInput {
                                    id: passField
                                    anchors.fill: parent
                                    focus: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    echoMode: TextInput.Password
                                    passwordCharacter: "●"
                                    color: Theme.fg
                                    selectionColor: Theme.accent
                                    selectedTextColor: "#0a0a0f"
                                    font.family: Theme.font
                                    font.pixelSize: 13
                                    clip: true
                                    enabled: !LockState.authenticating

                                    onAccepted: LockState.attempt()
                                    onTextChanged: {
                                        if (LockState.password !== text)
                                            LockState.password = text
                                        if (LockState.errorText !== "")
                                            LockState.errorText = ""
                                    }
                                    Keys.onEscapePressed: {
                                        text = ""
                                        LockState.password = ""
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Contraseña"
                                    color: Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 12
                                    visible: passField.text === "" && !passField.activeFocus
                                }
                            }

                            Text {
                                visible: LockState.authenticating
                                text: "…"
                                color: Theme.fgMute
                                font.family: Theme.font
                                font.pixelSize: 16
                            }
                        }
                    }

                    Rectangle {
                        id: unlockBtn
                        property bool hovered: false
                        property bool down: false
                        Layout.alignment: Qt.AlignHCenter
                        width: cardBody.width
                        height: 42
                        radius: 21
                        color: unlockBtn.hovered ? Qt.lighter(Theme.accent, 1.06) : Theme.accent
                        opacity: LockState.authenticating ? 0.65 : 1.0
                        scale: unlockBtn.down ? 0.98 : 1.0
                        Behavior on color { ColorAnimation { duration: 130 } }
                        Behavior on scale { NumberAnimation { duration: 120 } }

                        HoverHandler {
                            id: unlockHover
                            cursorShape: Qt.PointingHandCursor
                            onHoveredChanged: unlockBtn.hovered = hovered
                        }

                        TapHandler {
                            id: unlockTap
                            acceptedButtons: Qt.LeftButton
                            enabled: !LockState.authenticating
                            onPressedChanged: unlockBtn.down = pressed
                            onTapped: LockState.attempt()
                        }

                        Text {
                            anchors.centerIn: parent
                            text: LockState.authenticating ? "Verificando..." : "Desbloquear"
                            color: "#0a0a0f"
                            font.family: Theme.font
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    Text {
                        visible: LockState.errorText !== ""
                        Layout.alignment: Qt.AlignHCenter
                        Layout.maximumWidth: cardBody.width
                        text: LockState.errorText
                        color: Theme.rose
                        font.family: Theme.font
                        font.pixelSize: 10
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                    }
                }
            }

            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: cardBody; property: "shakeX"; to: -10; duration: 45 }
                NumberAnimation { target: cardBody; property: "shakeX"; to: 10;  duration: 55 }
                NumberAnimation { target: cardBody; property: "shakeX"; to: -8;  duration: 55 }
                NumberAnimation { target: cardBody; property: "shakeX"; to: 8;   duration: 55 }
                NumberAnimation { target: cardBody; property: "shakeX"; to: -4;  duration: 50 }
                NumberAnimation { target: cardBody; property: "shakeX"; to: 0;   duration: 60 }
            }

            Connections {
                target: LockState

                function onPasswordChanged() {
                    if (passField.text !== LockState.password)
                        passField.text = LockState.password
                }

                function onFailCountChanged() {
                    shakeAnim.restart()
                    Qt.callLater(function() { passField.forceActiveFocus() })
                }

                function onLockedChanged() {
                    if (LockState.locked && win.primary)
                        Qt.callLater(function() { passField.forceActiveFocus() })
                    else if (!LockState.locked)
                        passField.text = ""
                }
            }

            // Reintenta hasta que la superficie reciba el foco del compositor
            // (el primer forceActiveFocus puede ocurrir antes de mapear).
            Timer {
                interval: 250
                running: win.visible && win.primary
                repeat: true
                onTriggered: {
                    if (!passField.activeFocus) passField.forceActiveFocus()
                }
            }
        }
    }
}
