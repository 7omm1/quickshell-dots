import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Window 2.15
import SddmComponents 2.0

Rectangle {
    id: root

    width: Screen.width
    height: Screen.height
    color: root.bgBase
    clip: true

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
    readonly property color lineStrong:  Qt.rgba(fg.r, fg.g, fg.b, 0.20)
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

    // Saludo según la hora del día.
    readonly property string greeting: {
        const h = root.now.getHours()
        if (h >= 6 && h < 12) return "Buenos días"
        if (h >= 12 && h < 20) return "Buenas tardes"
        return "Buenas noches"
    }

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
        introAnim.start()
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
    // Zoom lento y continuo (Ken Burns) para que el fondo no se sienta
    // estático mientras esperas en el login.
    Image {
        id: bgImage
        anchors.fill: parent
        source: config.background ? config.background : "background.jpg"
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        scale: 1.04
        transformOrigin: Item.Center

        NumberAnimation on scale {
            from: 1.04
            to: 1.10
            duration: 42000
            loops: Animation.Infinite
            easing.type: Easing.InOutSine
            running: true
        }
    }

    // Tinte suave del color base: unifica sin “pintar” la foto.
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(root.bgBase.r, root.bgBase.g, root.bgBase.b, 0.22)
    }

    // ── Aurora ambiental (respira detrás de la tarjeta) ─────────────
    Item {
        anchors.fill: parent

        // Resplandor inferior izquierdo.
        Item {
            width: 720
            height: 720
            x: root.width * 0.16 - width / 2
            y: root.height * 0.72 - height / 2

            Rectangle {
                anchors.centerIn: parent
                width: 720; height: 720; radius: 360
                color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.035)
            }
            Rectangle {
                anchors.centerIn: parent
                width: 480; height: 480; radius: 240
                color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.045)
            }
            Rectangle {
                anchors.centerIn: parent
                width: 260; height: 260; radius: 130
                color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.055)
            }

            transform: Translate { id: blobA }
            SequentialAnimation {
                loops: Animation.Infinite
                running: true
                NumberAnimation { target: blobA; property: "x"; to: 70;  duration: 16000; easing.type: Easing.InOutSine }
                NumberAnimation { target: blobA; property: "x"; to: 0;   duration: 16000; easing.type: Easing.InOutSine }
            }
        }

        // Resplandor superior derecho.
        Item {
            width: 640
            height: 640
            x: root.width * 0.82 - width / 2
            y: root.height * 0.18 - height / 2

            Rectangle {
                anchors.centerIn: parent
                width: 640; height: 640; radius: 320
                color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.025)
            }
            Rectangle {
                anchors.centerIn: parent
                width: 380; height: 380; radius: 190
                color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.035)
            }

            transform: Translate { id: blobB }
            SequentialAnimation {
                loops: Animation.Infinite
                running: true
                NumberAnimation { target: blobB; property: "y"; to: -60; duration: 19000; easing.type: Easing.InOutSine }
                NumberAnimation { target: blobB; property: "y"; to: 0;   duration: 19000; easing.type: Easing.InOutSine }
            }
        }
    }

    // Viñeta oscura neutra para dar contraste al reloj y a la tarjeta.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0;  color: Qt.rgba(0, 0, 0, 0.58) }
            GradientStop { position: 0.42; color: Qt.rgba(0, 0, 0, 0.12) }
            GradientStop { position: 1.0;  color: Qt.rgba(0, 0, 0, 0.52) }
        }
    }

    // ── Bloque informativo (reloj + saludo) ─────────────────────────
    Column {
        id: infoColumn

        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 64
        spacing: 0
        opacity: 0
        visible: root.width >= 1150

        Row {
            spacing: 10

            Text {
                id: clockMain
                text: Qt.formatTime(root.now, "HH:mm")
                color: root.fg
                font.family: root.fontFamily
                font.pixelSize: 82
                font.weight: Font.Light
            }

            Item {
                width: ssText.width
                height: clockMain.height

                Text {
                    id: ssText
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 10
                    text: Qt.formatTime(root.now, "ss")
                    color: root.accent
                    font.family: root.fontFamily
                    font.pixelSize: 22
                    font.weight: Font.Medium
                    opacity: 0.9
                }
            }
        }

        Rectangle {
            width: 56
            height: 2
            radius: 1
            color: root.accent
            opacity: 0.85
            // Pequeño late al cambiar el segundo.
            SequentialAnimation on opacity {
                loops: Animation.Infinite
                running: true
                NumberAnimation { to: 0.45; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.9;  duration: 900; easing.type: Easing.InOutSine }
            }
        }

        Item { width: 1; height: 16 }

        Text {
            text: root.greeting
            color: root.fg
            font.family: root.fontFamily
            font.pixelSize: 22
            font.weight: Font.DemiBold
        }

        Text {
            text: Qt.locale("es_AR").toString(root.now, "dddd, d 'de' MMMM 'de' yyyy")
            color: root.fgDim
            font.family: root.fontFamily
            font.pixelSize: 14
        }

        Item { width: 1; height: 18 }

        RowLayout {
            spacing: 8

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                width: 7
                height: 7
                radius: 4
                color: root.accent

                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    running: true
                    NumberAnimation { to: 0.35; duration: 1100; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0;  duration: 1100; easing.type: Easing.InOutSine }
                }
            }

            Text {
                text: sddm.hostName ? sddm.hostName : "NixOS"
                color: root.fgMute
                font.family: root.fontFamily
                font.pixelSize: 12
                Layout.alignment: Qt.AlignVCenter
            }
        }
    }

    // ── Sombra + halo de la tarjeta ─────────────────────────────────
    Rectangle {
        anchors.centerIn: parent
        width: card.width + 64
        height: card.height + 64
        radius: card.radius + 32
        color: Qt.rgba(0, 0, 0, 0.10)
        opacity: 0.6

        SequentialAnimation on scale {
            loops: Animation.Infinite
            running: true
            NumberAnimation { to: 1.03; duration: 5200; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0;  duration: 5200; easing.type: Easing.InOutSine }
        }
    }

    Rectangle {
        anchors.centerIn: parent
        width: card.width + 26
        height: card.height + 26
        radius: card.radius + 13
        color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.06)
    }

    Rectangle {
        anchors.centerIn: parent
        width: card.width + 10
        height: card.height + 18
        radius: card.radius + 5
        color: Qt.rgba(0, 0, 0, 0.22)
    }

    // ── Tarjeta de login ─────────────────────────────────────────────
    Rectangle {
        id: card

        anchors.centerIn: parent
        width: 400
        height: 520
        radius: 28
        color: Qt.rgba(root.bgCard.r, root.bgCard.g, root.bgCard.b, 0.94)
        border.width: 1
        border.color: root.failed ? Qt.rgba(root.rose.r, root.rose.g, root.rose.b, 0.65)
                                  : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.30)
        opacity: 0

        // Degradado sutil para dar volumen al vidrio.
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Qt.lighter(root.bgCard, 1.06).r, Qt.lighter(root.bgCard, 1.06).g, Qt.lighter(root.bgCard, 1.06).b, 0.95) }
            GradientStop { position: 0.55; color: Qt.rgba(root.bgCard.r, root.bgCard.g, root.bgCard.b, 0.93) }
            GradientStop { position: 1.0; color: Qt.rgba(Qt.darker(root.bgCard, 1.08).r, Qt.darker(root.bgCard, 1.08).g, Qt.darker(root.bgCard, 1.08).b, 0.95) }
        }

        property real shakeX: 0
        property real cardScale: 1
        property real enterY: 26

        scale: cardScale
        transform: [
            Translate { x: card.shakeX },
            Translate { y: card.enterY }
        ]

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

        // Entrada: la tarjeta y la info aparecen con un leve deslizamiento.
        ParallelAnimation {
            id: introAnim
            NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: 560; easing.type: Easing.OutCubic }
            NumberAnimation { target: card; property: "enterY"; from: 26; to: 0; duration: 760; easing.type: Easing.OutCubic }
            NumberAnimation { target: infoColumn; property: "opacity"; from: 0; to: 1; duration: 900; easing.type: Easing.OutCubic }
        }

        // Filo de acento superior.
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.horizontalCenter: parent.horizontalCenter
            width: 72
            height: 3
            radius: 2
            color: root.accent
            opacity: 0.9
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 28
            spacing: 12

            // Avatar con anillo orbital
            Item {
                Layout.alignment: Qt.AlignHCenter
                width: 96
                height: 96

                Rectangle {
                    anchors.centerIn: parent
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

                Rectangle {
                    anchors.centerIn: parent
                    width: 92
                    height: 92
                    radius: 46
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.08)
                }

                Item {
                    anchors.centerIn: parent
                    width: 96
                    height: 96

                    Rectangle {
                        width: 6
                        height: 6
                        radius: 3
                        color: root.accent
                        x: parent.width / 2 - 3
                        y: -1
                    }

                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        duration: 14000
                        loops: Animation.Infinite
                        running: true
                    }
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

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -4
                    radius: parent.radius + 4
                    color: "transparent"
                    border.width: 1
                    border.color: root.accentLine
                    opacity: userInput.activeFocus ? 0.9 : 0
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                }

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

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -4
                    radius: parent.radius + 4
                    color: "transparent"
                    border.width: 1
                    border.color: root.failed ? root.rose : root.accentLine
                    opacity: (passInput.activeFocus || root.failed) ? 0.9 : 0
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                }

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
                clip: true
                color: loginMouse.pressed ? Qt.darker(root.accent, 1.15)
                       : (loginMouse.containsMouse ? Qt.lighter(root.accent, 1.06) : root.accent)
                opacity: root.busy ? 0.65 : 1.0
                scale: loginMouse.pressed ? 0.97 : (loginMouse.containsMouse ? 1.01 : 1.0)

                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on opacity { NumberAnimation { duration: 150 } }
                Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }

                // Brillo que barre el botón al pasar el ratón.
                Rectangle {
                    id: shine
                    width: 70
                    height: parent.height * 2
                    y: -parent.height / 2
                    rotation: 18
                    color: Qt.rgba(1, 1, 1, 0.18)
                    opacity: loginMouse.containsMouse ? 1 : 0
                    x: -width
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    SequentialAnimation {
                        running: loginMouse.containsMouse
                        loops: Animation.Infinite
                        NumberAnimation { target: shine; property: "x"; from: -shine.width; to: loginBtn.width + shine.width; duration: 1400; easing.type: Easing.InOutQuad }
                        PauseAnimation { duration: 900 }
                    }
                }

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
            label: "Suspender"
            icon: "󰒲"
            fg: root.fg
            fgMute: root.fgMute
            accent: root.accent
            onClicked: sddm.suspend()
        }

        PowerButton {
            visible: sddm.canHibernate
            label: "Hibernar"
            icon: "󰤄"
            fg: root.fg
            fgMute: root.fgMute
            accent: root.accent
            onClicked: sddm.hibernate()
        }

        PowerButton {
            visible: sddm.canReboot
            label: "Reiniciar"
            icon: "󰜉"
            fg: root.fg
            fgMute: root.fgMute
            accent: root.accent
            onClicked: sddm.reboot()
        }

        PowerButton {
            visible: sddm.canPowerOff
            label: "Apagar"
            icon: "󰐥"
            fg: root.fg
            fgMute: root.fgMute
            accent: root.accent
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
