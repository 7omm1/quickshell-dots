import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Window 2.15
import SddmComponents 2.0

Rectangle {
    id: root

    width: Screen.width
    height: Screen.height
    color: root.bgBase

    // ── Paleta (se lee de theme.conf; fallback Aubergine/Amber) ──────
    readonly property color bgBase:  config.bg       ? config.bg       : "#2B1C33"
    readonly property color bgCard:  Qt.lighter(root.bgBase, 1.25)
    readonly property color bgInput: Qt.lighter(root.bgBase, 1.12)
    readonly property color fg:      config.fg       ? config.fg       : "#D9D3CC"
    readonly property color fgDim:   config.fgDim    ? config.fgDim    : Qt.rgba(fg.r, fg.g, fg.b, 0.72)
    readonly property color fgMute:  config.fgMute   ? config.fgMute   : Qt.rgba(fg.r, fg.g, fg.b, 0.52)
    readonly property color accent:  config.accent   ? config.accent   : "#FF8C12"
    readonly property color accentFg: config.accentFg ? config.accentFg : root.bgBase
    readonly property color foam:    root.accent
    readonly property color iris:    root.accent
    readonly property color gold:    root.accent
    readonly property color rose:    root.accent

    // Tintes del secundario para bordes y estados (sin blancos/negros).
    readonly property color line:        Qt.rgba(fg.r, fg.g, fg.b, 0.10)
    readonly property color tintHover:   Qt.rgba(fg.r, fg.g, fg.b, 0.10)
    readonly property color accentSoft:  Qt.rgba(accent.r, accent.g, accent.b, 0.15)
    readonly property color accentLine:  Qt.rgba(accent.r, accent.g, accent.b, 0.42)

    readonly property string fontFamily: "JetBrainsMono Nerd Font"

    property date now: new Date()
    property bool showPass: false
    property bool failed: false
    property bool busy: false
    property string infoMessage: ""
    property bool capsOn: keyboard.capsLock

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    // El campo de contraseña recibe el foco al arrancar el greeter, sin que
    // haga falta pulsar antes sobre la tarjeta.
    Component.onCompleted: {
        Qt.callLater(function() { passInput.forceActiveFocus() })
        focusTimer.start()
    }

    Timer {
        id: focusTimer
        interval: 450
        repeat: false
        onTriggered: {
            if (!userInput.activeFocus && !passInput.activeFocus)
                passInput.forceActiveFocus()
        }
    }

    function doLogin() {
        if (root.busy) return
        if (passInput.text.length === 0) {
            root.infoMessage = "Introduce tu contraseña"
            passInput.forceActiveFocus()
            return
        }
        root.busy = true
        root.failed = false
        root.infoMessage = ""
        sddm.login(userInput.text, passInput.text, sessionBox.index)
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            root.busy = false
            root.failed = true
            root.infoMessage = ""
            passInput.text = ""
            passInput.forceActiveFocus()
            shakeAnim.restart()
            jellyAnim.restart()
        }

        function onLoginSucceeded() {
            root.busy = false
            root.failed = false
            root.infoMessage = ""
        }

        function onInformationMessage(message) {
            root.busy = false
            root.failed = true
            root.infoMessage = message
            passInput.forceActiveFocus()
            shakeAnim.restart()
            jellyAnim.restart()
        }
    }

    // ── Fondo ────────────────────────────────────────────────────────
    Image {
        anchors.fill: parent
        source: config.background ? config.background : "background.jpg"
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
    }

    // Tinte suave del color base: unifica sin “pintar” la foto.
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(root.bgBase.r, root.bgBase.g, root.bgBase.b, 0.18)
    }

    // Viñeta oscura neutra para dar contraste al reloj y a la tarjeta.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0;  color: Qt.rgba(0, 0, 0, 0.55) }
            GradientStop { position: 0.42; color: Qt.rgba(0, 0, 0, 0.12) }
            GradientStop { position: 1.0;  color: Qt.rgba(0, 0, 0, 0.50) }
        }
    }

    // ── Reloj ────────────────────────────────────────────────────────
    Column {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: 56
        spacing: 2

        Text {
            text: Qt.formatTime(root.now, "HH:mm")
            color: root.fg
            font.family: root.fontFamily
            font.pixelSize: 62
            font.weight: Font.Light
        }

        Text {
            text: Qt.locale("es_AR").toString(root.now, "dddd, d 'de' MMMM 'de' yyyy")
            color: root.fgDim
            font.family: root.fontFamily
            font.pixelSize: 15
        }

        Rectangle {
            width: 46
            height: 2
            radius: 1
            color: root.accent
            opacity: 0.85
        }
    }

    // ── Hostname ─────────────────────────────────────────────────────
    Row {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 56
        spacing: 8

        Rectangle {
            width: 7
            height: 7
            radius: 4
            color: root.foam
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            text: sddm.hostName ? sddm.hostName : "NixOS"
            color: root.fgDim
            font.family: root.fontFamily
            font.pixelSize: 13
        }
    }

    // ── Tarjeta de login ─────────────────────────────────────────────
    Rectangle {
        id: card

        anchors.centerIn: parent
        width: 400
        height: 500
        radius: 28
        color: Qt.rgba(root.bgCard.r, root.bgCard.g, root.bgCard.b, 0.94)
        border.width: 1
        border.color: root.failed ? Qt.rgba(root.rose.r, root.rose.g, root.rose.b, 0.65)
                                  : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.30)

        property real shakeX: 0
        property real cardScale: 1

        scale: cardScale
        transform: Translate { x: card.shakeX }

        Behavior on border.color { ColorAnimation { duration: 160 } }

        SequentialAnimation {
            id: shakeAnim
            NumberAnimation { target: card; property: "shakeX"; to: -9; duration: 45 }
            NumberAnimation { target: card; property: "shakeX"; to: 9;  duration: 55 }
            NumberAnimation { target: card; property: "shakeX"; to: -7; duration: 55 }
            NumberAnimation { target: card; property: "shakeX"; to: 7;  duration: 55 }
            NumberAnimation { target: card; property: "shakeX"; to: -3; duration: 50 }
            NumberAnimation { target: card; property: "shakeX"; to: 0;  duration: 60 }
        }

        SequentialAnimation {
            id: jellyAnim
            NumberAnimation { target: card; property: "cardScale"; to: 1.035; duration: 90; easing.type: Easing.OutQuad }
            NumberAnimation { target: card; property: "cardScale"; to: 0.985; duration: 110; easing.type: Easing.OutQuad }
            NumberAnimation { target: card; property: "cardScale"; to: 1.0;   duration: 340; easing.type: Easing.OutElastic }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 28
            spacing: 14

            // Avatar
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                width: 76
                height: 76
                radius: 38
                color: root.accentSoft
                border.width: 1.5
                border.color: root.accentLine

                Text {
                    anchors.centerIn: parent
                    text: userInput.text.length > 0 ? userInput.text.charAt(0).toUpperCase() : "?"
                    color: root.accent
                    font.family: root.fontFamily
                    font.pixelSize: 30
                    font.bold: true
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Bienvenido de nuevo"
                color: root.fg
                font.family: root.fontFamily
                font.pixelSize: 18
                font.bold: true
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Inicia sesión para continuar"
                color: root.fgMute
                font.family: root.fontFamily
                font.pixelSize: 11
            }

            // Usuario
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 6
                implicitHeight: 46
                radius: 14
                color: root.bgInput
                border.width: 1
                border.color: userInput.activeFocus ? root.accent : root.line
                Behavior on border.color { ColorAnimation { duration: 150 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 10

                    Text {
                        text: "󰀄"
                        color: userInput.activeFocus ? root.accent : root.fgMute
                        font.family: root.fontFamily
                        font.pixelSize: 16
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        TextInput {
                            id: userInput
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            text: userModel.lastUser ? userModel.lastUser : ""
                            color: root.fg
                            selectionColor: root.accent
                            selectedTextColor: root.accentFg
                            font.family: root.fontFamily
                            font.pixelSize: 13
                            clip: true
                            KeyNavigation.tab: passInput
                            KeyNavigation.backtab: passInput
                            onAccepted: passInput.forceActiveFocus()
                            onTextEdited: root.failed = false
                            Keys.onEscapePressed: root.failed = false
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Usuario"
                            color: root.fgMute
                            font.family: root.fontFamily
                            font.pixelSize: 12
                            visible: userInput.text === "" && !userInput.activeFocus
                        }
                    }
                }
            }

            // Contraseña
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 46
                radius: 14
                color: root.bgInput
                border.width: 1
                border.color: root.failed ? root.rose
                            : (passInput.activeFocus ? root.accent : root.line)
                Behavior on border.color { ColorAnimation { duration: 150 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 8
                    spacing: 10

                    Text {
                        text: "󰌾"
                        color: passInput.activeFocus ? root.accent : root.fgMute
                        font.family: root.fontFamily
                        font.pixelSize: 16
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        TextInput {
                            id: passInput
                            anchors.fill: parent
                            focus: true
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: root.showPass ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "●"
                            color: root.fg
                            selectionColor: root.accent
                            selectedTextColor: root.accentFg
                            font.family: root.fontFamily
                            font.pixelSize: 13
                            clip: true
                            KeyNavigation.tab: loginBtn
                            KeyNavigation.backtab: userInput
                            onAccepted: root.doLogin()
                            onTextEdited: root.failed = false
                            Keys.onEscapePressed: root.failed = false
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Contraseña"
                            color: root.fgMute
                            font.family: root.fontFamily
                            font.pixelSize: 12
                            visible: passInput.text === "" && !passInput.activeFocus
                        }
                    }

                    Text {
                        text: root.showPass ? "󰈈" : "󰈉"
                        color: root.showPass ? root.accent : root.fgMute
                        font.family: root.fontFamily
                        font.pixelSize: 16

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.showPass = !root.showPass
                                passInput.forceActiveFocus()
                            }
                        }
                    }
                }
            }

            // Bloq Mayús
            Text {
                Layout.fillWidth: true
                visible: root.capsOn
                text: "Bloq Mayús activado"
                color: root.gold
                font.family: root.fontFamily
                font.pixelSize: 10
                horizontalAlignment: Text.AlignHCenter
            }

            // Error / información
            Text {
                Layout.fillWidth: true
                text: root.infoMessage !== "" ? root.infoMessage
                      : (root.failed ? "Contraseña incorrecta" : " ")
                color: root.failed ? root.rose : root.gold
                font.family: root.fontFamily
                font.pixelSize: 11
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            // Botón de login
            Rectangle {
                id: loginBtn
                Layout.fillWidth: true
                Layout.topMargin: 2
                implicitHeight: 46
                radius: 14
                color: loginMouse.pressed ? Qt.darker(root.accent, 1.15)
                       : (loginMouse.containsMouse ? Qt.lighter(root.accent, 1.06) : root.accent)
                opacity: root.busy ? 0.65 : 1.0
                scale: loginMouse.pressed ? 0.97 : (loginMouse.containsMouse ? 1.01 : 1.0)

                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on opacity { NumberAnimation { duration: 150 } }
                Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }

                Text {
                    anchors.centerIn: parent
                    text: root.busy ? "Iniciando..." : "Iniciar sesión"
                    color: root.accentFg
                    font.family: root.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }

                MouseArea {
                    id: loginMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.doLogin()
                }
            }

            // Sesión
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                spacing: 8

                Text {
                    text: "󰒓"
                    color: root.fgMute
                    font.family: root.fontFamily
                    font.pixelSize: 13
                }

                ComboBox {
                    id: sessionBox
                    Layout.fillWidth: true
                    height: 34
                    color: root.bgInput
                    borderColor: root.line
                    focusColor: root.accent
                    hoverColor: root.accentLine
                    menuColor: root.bgCard
                    textColor: root.fg
                    arrowColor: "transparent"
                    arrowIcon: Qt.resolvedUrl("arrow-down.svg")
                    font.family: root.fontFamily
                    font.pixelSize: 11
                    model: sessionModel
                    index: sessionModel.lastIndex
                }
            }
        }
    }

    // ── Botones de energía ───────────────────────────────────────────
    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 48
        spacing: 10

        PowerButton {
            visible: sddm.canSuspend
            icon: "󰒲"
            fg: root.fg
            fgMute: root.fgMute
            onClicked: sddm.suspend()
        }

        PowerButton {
            visible: sddm.canHibernate
            icon: "󰤄"
            fg: root.fg
            fgMute: root.fgMute
            onClicked: sddm.hibernate()
        }

        PowerButton {
            visible: sddm.canReboot
            icon: "󰜉"
            fg: root.fg
            fgMute: root.fgMute
            onClicked: sddm.reboot()
        }

        PowerButton {
            visible: sddm.canPowerOff
            icon: "󰐥"
            fg: root.fg
            fgMute: root.fgMute
            onClicked: sddm.powerOff()
        }
    }

    Text {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 48
        text: "Quickshell · SDDM"
        color: root.fgMute
        font.family: root.fontFamily
        font.pixelSize: 10
        opacity: 0.7
    }
}
