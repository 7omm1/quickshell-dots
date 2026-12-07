import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../services"

// Bloqueo de sesión integrado. La superficie completa queda transparente para
// que Hyprland desenfoque el escritorio; encima se anima una tarjeta central
// con el reloj, el formulario PAM y un panel de widgets en vivo.
Scope {
    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: win
            required property var modelData

            readonly property bool primary: UIState.realScreens.length === 0
                || UIState.realScreens[0].name === modelData.name
            readonly property bool wide: card.width >= 820

            // Reproductor que se muestra en el widget: primero el que está
            // sonando y luego cualquiera con una pista cargada.
            readonly property var lockMedia: {
                const ps = Mpris.players.values
                for (let i = 0; i < ps.length; i++)
                    if (ps[i].playbackState === MprisPlaybackState.Playing && ps[i].trackTitle) return ps[i]
                for (let i = 0; i < ps.length; i++)
                    if (ps[i].playbackState === MprisPlaybackState.Playing) return ps[i]
                for (let i = 0; i < ps.length; i++)
                    if (ps[i].trackTitle) return ps[i]
                return ps.length > 0 ? ps[0] : null
            }
            readonly property bool mediaPlaying: lockMedia?.playbackState === MprisPlaybackState.Playing
            readonly property string mediaTitle: lockMedia?.trackTitle || ""
            readonly property string mediaArtist: lockMedia?.trackArtist || ""
            readonly property string mediaArt: lockMedia?.trackArtUrl || ""
            readonly property bool mediaArtReady: mediaArtImg.status === Image.Ready && win.mediaArt !== ""
            readonly property real mediaProgress: {
                const l = lockMedia?.length || 0
                return l > 0 ? Math.max(0, Math.min(1, (lockMedia.position || 0) / l)) : 0
            }

            readonly property var latestNotif: UIState.notifHistory.length > 0
                ? UIState.notifHistory[0] : null

            screen: modelData
            property bool winVisible: LockState.locked
            visible: winVisible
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

            Component.onCompleted: {
                if (LockState.locked) {
                    win.winVisible = true
                    entrance.restart()
                }
            }

            // ── Velo de fondo: el blur del compositor hace el resto ──────
            Rectangle {
                id: backdrop
                anchors.fill: parent
                opacity: 0
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.42) }
                    GradientStop { position: 0.55; color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.30) }
                    GradientStop { position: 1.0; color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.52) }
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                z: 1
            }

            // ── Tarjeta de bloqueo ─────────────────────────────────────────
            Rectangle {
                id: card
                visible: win.primary
                anchors.centerIn: parent
                width: Math.max(420, Math.min(parent.width - 96, 1000))
                height: Math.max(440, Math.min(parent.height - 96, 760))
                radius: 30
                clip: true
                border.width: 1
                border.color: Theme.borderCard
                z: 2
                opacity: 0
                scale: 0.92
                transformOrigin: Item.Center
                transform: Translate { id: cardLift; y: 26 }

                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: Theme.bgShell }
                    GradientStop { position: 0.55; color: Theme.bgCard }
                    GradientStop { position: 1.0; color: Theme.bgInput }
                }

                // Orbes de color muy suaves en movimiento: dan vida al fondo
                // sin competir con la tarjeta de desbloqueo.
                Rectangle {
                    id: orbA
                    width: 460; height: 460; radius: 230
                    x: -170; y: -190
                    color: Theme.accent
                    opacity: 0.055

                    SequentialAnimation on x {
                        loops: Animation.Infinite
                        NumberAnimation { to: 60; duration: 16000; easing.type: Easing.InOutSine }
                        NumberAnimation { to: -170; duration: 16000; easing.type: Easing.InOutSine }
                    }
                    SequentialAnimation on y {
                        loops: Animation.Infinite
                        NumberAnimation { to: -80; duration: 19000; easing.type: Easing.InOutSine }
                        NumberAnimation { to: -190; duration: 19000; easing.type: Easing.InOutSine }
                    }
                }

                Rectangle {
                    id: orbB
                    width: 520; height: 520; radius: 260
                    x: parent.width - 330; y: parent.height - 300
                    color: Theme.accent
                    opacity: 0.035

                    SequentialAnimation on x {
                        loops: Animation.Infinite
                        NumberAnimation { to: card.width - 420; duration: 21000; easing.type: Easing.InOutSine }
                        NumberAnimation { to: card.width - 330; duration: 21000; easing.type: Easing.InOutSine }
                    }
                    SequentialAnimation on y {
                        loops: Animation.Infinite
                        NumberAnimation { to: card.height - 410; duration: 17000; easing.type: Easing.InOutSine }
                        NumberAnimation { to: card.height - 300; duration: 17000; easing.type: Easing.InOutSine }
                    }
                }

                // Cruce diagonal de luz que recorre la tarjeta lentamente.
                Rectangle {
                    width: 160
                    height: card.height * 2
                    rotation: 24
                    x: -260
                    color: Theme.fg
                    opacity: 0.018

                    SequentialAnimation on x {
                        loops: Animation.Infinite
                        PauseAnimation { duration: 2400 }
                        NumberAnimation { to: card.width + 160; duration: 7000; easing.type: Easing.InOutSine }
                        PauseAnimation { duration: 1800 }
                    }
                }

                // ── Contenido ──────────────────────────────────────────────
                RowLayout {
                    id: cardContent
                    anchors.fill: parent
                    anchors.margins: 34
                    spacing: 28
                    transform: Translate { id: contentShake }

                    // Espaciadores para centrar la columna izquierda cuando la
                    // tarjeta es estrecha y el panel de widgets está oculto.
                    Item { Layout.fillWidth: true; visible: !win.wide }

                    // ── Columna izquierda: identidad + desbloqueo ──────────
                    ColumnLayout {
                        id: leftCol
                        Layout.preferredWidth: 320
                        Layout.maximumWidth: 340
                        Layout.fillHeight: true
                        spacing: 9

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 7

                            Rectangle {
                                width: 6; height: 6; radius: 3
                                color: LockState.unlocking ? Theme.accent : Theme.fgMute
                                SequentialAnimation on opacity {
                                    running: !LockState.unlocking
                                    loops: Animation.Infinite
                                    NumberAnimation { to: 0.3; duration: 1100; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1.0; duration: 1100; easing.type: Easing.InOutSine }
                                }
                            }

                            Text {
                                text: LockState.unlocking ? "BIENVENIDO" : "SESIÓN BLOQUEADA"
                                color: LockState.unlocking ? Theme.accent : Theme.fgMute
                                font.family: Theme.font
                                font.pixelSize: 9
                                font.letterSpacing: 1.2
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: Clock.greeting
                            color: Theme.fgDim
                            font.family: Theme.font
                            font.pixelSize: 11
                        }

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 5

                            Text {
                                text: Clock.time
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 58
                                font.weight: Font.Light
                            }

                            Text {
                                Layout.alignment: Qt.AlignTop
                                Layout.topMargin: 12
                                text: Clock.timeFull.substring(6, 8)
                                color: Theme.accent
                                font.family: Theme.font
                                font.pixelSize: 13
                                font.bold: true
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: Clock.day + " · " + Clock.date
                            color: Theme.fgMute
                            font.family: Theme.font
                            font.pixelSize: 10
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.topMargin: 3
                            width: 44
                            height: 2
                            radius: 1
                            color: Theme.accent
                            opacity: 0.85
                        }

                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.topMargin: 6
                            width: 78
                            height: 78

                            Rectangle {
                                anchors.centerIn: parent
                                width: 66; height: 66; radius: 33
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                                border.width: 1.5
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                            }

                            // Anillo de guiones girando lentamente.
                            Item {
                                anchors.fill: parent

                                Repeater {
                                    model: 22
                                    delegate: Item {
                                        required property int index
                                        anchors.fill: parent
                                        rotation: index * (360 / 22)

                                        Rectangle {
                                            x: 37
                                            y: 2
                                            width: 5
                                            height: 2
                                            radius: 1
                                            color: Theme.accent
                                            opacity: 0.85
                                        }
                                    }
                                }

                                SequentialAnimation on rotation {
                                    loops: Animation.Infinite
                                    NumberAnimation { from: 0; to: 360; duration: 16000; easing.type: Easing.Linear }
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: LockState.unlocking
                                    ? "󰌾"
                                    : String(System.username || "?").charAt(0).toUpperCase()
                                color: Theme.accent
                                font.family: Theme.font
                                font.pixelSize: LockState.unlocking ? 24 : 28
                                font.bold: true

                                Behavior on font.pixelSize { NumberAnimation { duration: 180 } }
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: System.username
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 15
                            font.bold: true
                        }

                        // ── Campo de contraseña ────────────────────────────
                        Rectangle {
                            id: passBox
                            Layout.fillWidth: true
                            Layout.topMargin: 3
                            Layout.preferredHeight: 46
                            radius: 14
                            color: Theme.bgInput
                            border.width: 1
                            border.color: LockState.errorText !== ""
                                ? Theme.rose
                                : (passField.activeFocus ? Theme.borderFocus : Theme.borderCard)
                            Behavior on border.color { ColorAnimation { duration: 150 } }

                            // Halo que pulsa al escribir. Vive dentro de la caja
                            // para que el ColumnLayout no intente posicionarlo.
                            Rectangle {
                                id: fieldGlow
                                anchors.fill: parent
                                anchors.margins: -3
                                radius: parent.radius + 3
                                color: "transparent"
                                border.width: 1
                                border.color: Theme.accent
                                opacity: 0
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 12
                                spacing: 9

                                Text {
                                    text: LockState.unlocking ? "󰌿" : "󰌾"
                                    color: LockState.errorText !== "" ? Theme.rose : Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 16
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    // Campo real: invisible, conserva selección,
                                    // pegado, teclas y foco. Los puntos visibles
                                    // los dibuja la fila animada de abajo.
                                    TextInput {
                                        id: passField
                                        anchors.fill: parent
                                        focus: true
                                        verticalAlignment: TextInput.AlignVCenter
                                        echoMode: TextInput.Password
                                        passwordCharacter: "●"
                                        color: "transparent"
                                        selectionColor: "transparent"
                                        selectedTextColor: "transparent"
                                        cursorVisible: false
                                        font.family: Theme.font
                                        font.pixelSize: 13
                                        clip: true
                                        enabled: !LockState.authenticating && !LockState.unlocking

                                        onAccepted: LockState.attempt()
                                        onTextChanged: {
                                            if (LockState.password !== text)
                                                LockState.password = text
                                            if (LockState.errorText !== "")
                                                LockState.errorText = ""
                                            if (text.length > 0) {
                                                typePulse.restart()
                                                glowPulse.restart()
                                            }
                                        }
                                        Keys.onEscapePressed: {
                                            text = ""
                                            LockState.password = ""
                                        }
                                    }

                                    // Puntos de contraseña animados.
                                    Row {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 7

                                        Repeater {
                                            model: LockState.password.length

                                            delegate: Rectangle {
                                                id: dot
                                                width: 8
                                                height: 8
                                                radius: 4
                                                color: Theme.fg
                                                scale: 0

                                                Component.onCompleted: dotIn.start()

                                                NumberAnimation {
                                                    id: dotIn
                                                    target: dot
                                                    property: "scale"
                                                    from: 0
                                                    to: 1
                                                    duration: 160
                                                    easing.type: Easing.OutBack
                                                }
                                            }
                                        }

                                        // Cursor de texto propio, parpadeante.
                                        Rectangle {
                                            width: 2
                                            height: 18
                                            radius: 1
                                            color: Theme.accent
                                            visible: passField.activeFocus
                                                && !LockState.authenticating && !LockState.unlocking

                                            SequentialAnimation on opacity {
                                                loops: Animation.Infinite
                                                NumberAnimation { to: 0.15; duration: 520; easing.type: Easing.InOutSine }
                                                NumberAnimation { to: 1.0; duration: 520; easing.type: Easing.InOutSine }
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: 12
                                        text: LockState.authenticating ? "Verificando…" : "Contraseña"
                                        color: Theme.fgMute
                                        font.family: Theme.font
                                        font.pixelSize: 12
                                        visible: passField.text === "" && !LockState.unlocking
                                    }
                                }

                                // Indicador de tres puntos mientras PAM responde.
                                Row {
                                    spacing: 4
                                    visible: LockState.authenticating

                                    Repeater {
                                        model: 3
                                        delegate: Rectangle {
                                            required property int index
                                            width: 4; height: 4; radius: 2
                                            color: Theme.accent
                                            opacity: 0.3

                                            SequentialAnimation on opacity {
                                                running: LockState.authenticating
                                                loops: Animation.Infinite
                                                PauseAnimation { duration: index * 140 }
                                                NumberAnimation { to: 1.0; duration: 260 }
                                                NumberAnimation { to: 0.3; duration: 260 }
                                                PauseAnimation { duration: 420 - index * 140 }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            id: unlockBtn
                            property bool hovered: false
                            property bool down: false

                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            Layout.preferredHeight: 44
                            radius: 22
                            color: LockState.unlocking
                                ? Qt.lighter(Theme.accent, 1.12)
                                : (unlockBtn.hovered ? Qt.lighter(Theme.accent, 1.06) : Theme.accent)
                            opacity: (LockState.authenticating || LockState.unlocking) ? 0.78 : 1.0
                            scale: unlockBtn.down ? 0.985 : 1.0
                            clip: true

                            Behavior on color { ColorAnimation { duration: 130 } }
                            Behavior on scale { NumberAnimation { duration: 110 } }

                            HoverHandler {
                                id: unlockHover
                                cursorShape: Qt.PointingHandCursor
                                onHoveredChanged: unlockBtn.hovered = hovered
                            }

                            TapHandler {
                                id: unlockTap
                                acceptedButtons: Qt.LeftButton
                                enabled: !LockState.authenticating && !LockState.unlocking
                                onPressedChanged: unlockBtn.down = pressed
                                onTapped: LockState.attempt()
                            }

                            Text {
                                anchors.centerIn: parent
                                text: LockState.unlocking
                                    ? "󰌾  Desbloqueado"
                                    : (LockState.authenticating ? "Verificando…" : "Desbloquear")
                                color: Theme.onAccent
                                font.family: Theme.font
                                font.pixelSize: 12
                                font.bold: true
                            }

                            // Barra de progreso indeterminada durante el PAM.
                            Rectangle {
                                visible: LockState.authenticating
                                y: parent.height - 3
                                width: 46
                                height: 2
                                radius: 1
                                color: Theme.onAccent
                                opacity: 0.45

                                SequentialAnimation on x {
                                    running: LockState.authenticating
                                    loops: Animation.Infinite
                                    NumberAnimation { from: 8; to: unlockBtn.width - 54; duration: 850; easing.type: Easing.InOutQuad }
                                    NumberAnimation { to: 8; duration: 850; easing.type: Easing.InOutQuad }
                                }
                            }
                        }

                        Text {
                            visible: LockState.errorText !== ""
                            Layout.alignment: Qt.AlignHCenter
                            Layout.fillWidth: true
                            Layout.maximumWidth: 320
                            text: LockState.errorText
                            color: Theme.rose
                            font.family: Theme.font
                            font.pixelSize: 10
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                        }

                        Item { Layout.fillHeight: true }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "ENTER para desbloquear  ·  SUPER + M bloquea la sesión"
                            color: Theme.fgSubtle
                            font.family: Theme.font
                            font.pixelSize: 8
                        }
                    }

                    // ── Separador ──────────────────────────────────────────
                    Rectangle {
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        color: Theme.line
                        visible: win.wide
                    }

                    // ── Columna derecha: widgets en vivo ───────────────────
                    ColumnLayout {
                        id: rightCol
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 10
                        visible: win.wide
                        opacity: win.wide ? 1 : 0
                        transform: Translate { id: rightLift; x: 0 }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "MIENTRAS ESTÁS FUERA"
                                color: Theme.fgMute
                                font.family: Theme.font
                                font.pixelSize: 9
                                font.letterSpacing: 1.1
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                width: 6; height: 6; radius: 3
                                color: Theme.accent
                                SequentialAnimation on opacity {
                                    loops: Animation.Infinite
                                    NumberAnimation { to: 0.3; duration: 1300; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1.0; duration: 1300; easing.type: Easing.InOutSine }
                                }
                            }

                            Text {
                                text: "EN VIVO"
                                color: Theme.fgSubtle
                                font.family: Theme.font
                                font.pixelSize: 8
                                font.letterSpacing: 0.8
                            }
                        }

                        // ── Widget de música (ancho completo) ──────────────
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 96
                            radius: 16
                            color: Theme.tintSoft
                            border.width: 1
                            border.color: Theme.borderCard
                            clip: true

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                opacity: 0.10
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Theme.accent }
                                    GradientStop { position: 0.8; color: "transparent" }
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 12

                                Item {
                                    Layout.alignment: Qt.AlignVCenter
                                    implicitWidth: 60
                                    implicitHeight: 60

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 13
                                        color: Theme.tint
                                        border.width: 1
                                        border.color: Theme.borderCard
                                        visible: !win.mediaArtReady
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !win.mediaArtReady
                                        text: "󰝚"
                                        color: Theme.fgMute
                                        font.family: Theme.font
                                        font.pixelSize: 24
                                    }

                                    Image {
                                        id: mediaArtImg
                                        anchors.fill: parent
                                        source: win.mediaArt
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        visible: false
                                    }

                                    Rectangle {
                                        id: mediaArtMask
                                        anchors.fill: parent
                                        radius: 13
                                        visible: false
                                    }

                                    OpacityMask {
                                        anchors.fill: parent
                                        source: mediaArtImg
                                        maskSource: mediaArtMask
                                        visible: win.mediaArtReady
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        Layout.fillWidth: true
                                        text: win.mediaTitle !== "" ? win.mediaTitle : "Sin reproducción"
                                        color: Theme.fg
                                        font.family: Theme.font
                                        font.pixelSize: 13
                                        font.bold: true
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: win.mediaArtist !== "" ? win.mediaArtist : "—"
                                        color: Theme.fgDim
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.topMargin: 4
                                        height: 3
                                        radius: 1.5
                                        color: Theme.track

                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            width: parent.width * win.mediaProgress
                                            radius: parent.radius
                                            color: Theme.accent
                                            Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.alignment: Qt.AlignVCenter
                                    width: 38
                                    height: 38
                                    radius: 19
                                    color: mediaHover.hovered ? Theme.accentMedium : Theme.accentSoft
                                    border.width: 1
                                    border.color: Theme.accentLine

                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    HoverHandler {
                                        id: mediaHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    TapHandler {
                                        acceptedButtons: Qt.LeftButton
                                        onTapped: if (win.lockMedia) win.lockMedia.togglePlaying()
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: win.mediaPlaying ? "󰏤" : "󰐊"
                                        color: Theme.accent
                                        font.family: Theme.font
                                        font.pixelSize: 18
                                    }
                                }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: 2
                            columnSpacing: 10
                            rowSpacing: 10

                            LockInfoCard {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 84
                                icon: Weather.emoji
                                label: "Clima"
                                value: Weather.temp + "  " + Weather.desc
                                sub: (Weather.cityLabel !== "" ? Weather.cityLabel + " · " : "") + Weather.minMax
                            }

                            LockInfoCard {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 84
                                icon: System.netType === "wifi" ? "󰤨"
                                    : (System.netType === "ethernet" ? "󰈀" : "󰖪")
                                label: "Red"
                                value: System.netSsid
                                sub: System.netType === "offline"
                                    ? "Sin conexión"
                                    : System.netType + " · " + System.netSpeed
                            }

                            LockInfoCard {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 84
                                icon: !System.hasBattery ? "󰓅"
                                    : (System.batCharging ? "󰂄"
                                        : (System.batPercent > 80 ? "󰂂"
                                            : (System.batPercent > 60 ? "󰂁"
                                                : (System.batPercent > 40 ? "󰂀"
                                                    : (System.batPercent > 20 ? "󰁾" : "󰁻")))))
                                label: System.hasBattery ? "Batería" : "Energía"
                                value: System.hasBattery
                                    ? System.batPercent + "%"
                                    : (System.powerProfile === "power-saver" ? "Ahorro"
                                        : (System.powerProfile === "performance" ? "Rendimiento" : "Equilibrado"))
                                sub: System.hasBattery
                                    ? System.batTimeLabel
                                    : System.distro + " · Sin batería"
                                progress: System.hasBattery ? System.batPercent / 100 : -1
                            }

                            LockInfoCard {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 84
                                icon: "󰍛"
                                label: "Sistema"
                                value: "CPU " + System.cpu + "%   RAM " + System.ram + "%"
                                sub: "Disco " + System.disk + "% · " + System.cpuTemp + "°C"
                                progress: System.cpu / 100
                            }

                            LockInfoCard {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 84
                                icon: System.distroGlyph
                                label: "Sesión"
                                value: System.username + "@" + System.hostname
                                sub: System.distro + " · " + System.uptime
                            }

                            LockInfoCard {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 84
                                icon: UIState.unreadCount > 0 ? "󰂚" : "󰂜"
                                label: "Notificaciones"
                                value: UIState.unreadCount > 0
                                    ? UIState.unreadCount + " sin leer"
                                    : "Todo al día"
                                sub: win.latestNotif
                                    ? win.latestNotif.appName + " · " + win.latestNotif.summary
                                    : "Sin notificaciones recientes"
                            }
                        }
                    }

                    Item { Layout.fillWidth: true; visible: !win.wide }
                }
            }

            // ── Animación de entrada ───────────────────────────────────────
            ParallelAnimation {
                id: entrance

                NumberAnimation {
                    target: backdrop; property: "opacity"
                    from: 0; to: 1; duration: 420; easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: card; property: "opacity"
                    from: 0; to: 1; duration: 420; easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: card; property: "scale"
                    from: 0.90; to: 1; duration: 520; easing.type: Easing.OutBack
                    easing.overshoot: 1.04
                }
                NumberAnimation {
                    target: cardLift; property: "y"
                    from: 26; to: 0; duration: 500; easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: leftCol; property: "opacity"
                    from: 0; to: 1; duration: 380; easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: rightLift; property: "x"
                    from: 20; to: 0; duration: 520; easing.type: Easing.OutCubic
                }
            }

            // ── Animación de salida (desbloqueo) ──────────────────────────
            SequentialAnimation {
                id: exitAnim

                ParallelAnimation {
                    NumberAnimation {
                        target: card; property: "opacity"
                        to: 0; duration: 230; easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: card; property: "scale"
                        to: 1.035; duration: 280; easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: cardLift; property: "y"
                        to: -18; duration: 280; easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: cardContent; property: "opacity"
                        to: 0; duration: 180; easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: backdrop; property: "opacity"
                        to: 0; duration: 300; easing.type: Easing.InOutCubic
                    }
                }

                ScriptAction { script: win.winVisible = false }
            }

            // ── Pulso al escribir ─────────────────────────────────────────
            SequentialAnimation {
                id: typePulse
                NumberAnimation { target: passBox; property: "scale"; to: 1.014; duration: 65; easing.type: Easing.OutCubic }
                NumberAnimation { target: passBox; property: "scale"; to: 1.0; duration: 150; easing.type: Easing.OutBack }
            }

            SequentialAnimation {
                id: glowPulse
                NumberAnimation { target: fieldGlow; property: "opacity"; to: 0.32; duration: 70 }
                NumberAnimation { target: fieldGlow; property: "opacity"; to: 0; duration: 300; easing.type: Easing.OutCubic }
            }

            // Sacudida al fallar.
            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: contentShake; property: "x"; to: -11; duration: 45 }
                NumberAnimation { target: contentShake; property: "x"; to: 11;  duration: 55 }
                NumberAnimation { target: contentShake; property: "x"; to: -8;  duration: 55 }
                NumberAnimation { target: contentShake; property: "x"; to: 8;   duration: 55 }
                NumberAnimation { target: contentShake; property: "x"; to: -4;  duration: 50 }
                NumberAnimation { target: contentShake; property: "x"; to: 0;   duration: 60 }
            }

            Connections {
                target: LockState

                function onLockedChanged() {
                    if (LockState.locked) {
                        exitAnim.stop()
                        win.winVisible = true
                        cardContent.opacity = 1
                        entrance.restart()
                    } else {
                        entrance.stop()
                        exitAnim.restart()
                    }
                }

                function onPasswordChanged() {
                    if (passField.text !== LockState.password)
                        passField.text = LockState.password
                }

                function onFailCountChanged() {
                    shakeAnim.restart()
                    Qt.callLater(function() { passField.forceActiveFocus() })
                }

                function onUnlockingChanged() {
                    if (LockState.unlocking)
                        Qt.callLater(function() { passField.forceActiveFocus() })
                }
            }

            // Reintenta hasta que la superficie reciba el foco del compositor
            // (el primer forceActiveFocus puede ocurrir antes de mapear).
            Timer {
                interval: 250
                running: win.visible && win.primary && !LockState.unlocking
                repeat: true
                onTriggered: {
                    if (!passField.activeFocus) passField.forceActiveFocus()
                }
            }

            // MPRIS no emite position continuamente: se pide mientras hay una
            // pista activa para que la barra del widget avance.
            Timer {
                interval: 500
                running: win.visible && win.mediaPlaying
                repeat: true
                onTriggered: win.lockMedia?.positionChanged()
            }
        }
    }
}
