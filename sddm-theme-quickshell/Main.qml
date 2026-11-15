import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Window 2.15
import SddmComponents 2.0

Rectangle {
    id: root

    width: Screen.width
    height: Screen.height
    color: "#14121d"

    // ── Paleta Rosé Pine ─────────────────────────────────────────────
    readonly property color bgBase:  "#14121d"
    readonly property color bgCard:  "#1f1d2e"
    readonly property color fg:      "#e0def4"
    readonly property color fgDim:   "#908caa"
    readonly property color fgMute:  "#6e6a86"
    readonly property color accent:  "#c4a7e7"
    readonly property color foam:    "#9ccfd8"
    readonly property color iris:    "#ebbcba"
    readonly property color gold:    "#f6c177"
    readonly property color rose:    "#eb6f92"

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

    Rectangle {
        anchors.fill: parent
        color: "#5c0b0a12"
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0;  color: "#d90b0a12" }
            GradientStop { position: 0.42; color: "#330b0a12" }
            GradientStop { position: 1.0;  color: "#b30b0a12" }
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
        color: Qt.rgba(0.122, 0.114, 0.180, 0.90)
        border.width: 1
        border.color: root.failed ? Qt.rgba(0.922, 0.435, 0.573, 0.65)
                                  : Qt.rgba(0.769, 0.655, 0.906, 0.30)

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
                color: Qt.rgba(0.769, 0.655, 0.906, 0.15)
                border.width: 1.5
                border.color: Qt.rgba(0.769, 0.655, 0.906, 0.45)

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
                color: root.bgBase
                border.width: 1
                border.color: userInput.activeFocus ? root.accent : Qt.rgba(1, 1, 1, 0.08)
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
                            selectedTextColor: root.bgBase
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
                color: root.bgBase
                border.width: 1
                border.color: root.failed ? root.rose
                            : (passInput.activeFocus ? root.accent : Qt.rgba(1, 1, 1, 0.08))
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
                            selectedTextColor: root.bgBase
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
                    color: root.bgBase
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
                    color: root.bgBase
                    borderColor: Qt.rgba(1, 1, 1, 0.08)
                    focusColor: root.accent
                    hoverColor: Qt.rgba(0.769, 0.655, 0.906, 0.35)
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
