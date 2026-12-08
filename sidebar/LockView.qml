pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Qt5Compat.GraphicalEffects
import Quickshell.Services.Mpris
import "../services"

FocusScope {
    id: view

    required property bool secure
    readonly property bool wide: width >= 920
    readonly property bool compact: height < 650
    readonly property bool ready: secure && !LockState.authenticating && !LockState.unlocking
    readonly property color glass: Qt.alpha(Theme.primary, 0.82)
    readonly property var player: {
        const players = Mpris.players.values
        return players.find(p => p.playbackState === MprisPlaybackState.Playing)
            ?? players.find(p => p.trackTitle) ?? players[0] ?? null
    }
    readonly property bool playing: player?.playbackState === MprisPlaybackState.Playing
    readonly property real mediaProgress: player?.length > 0
        ? Math.max(0, Math.min(1, player.position / player.length)) : 0
    property bool entered: false

    focus: true
    Component.onCompleted: {
        passwordField.forceActiveFocus()
        entered = true
    }

    function submit() {
        if (!ready) return
        LockState.password = passwordField.text
        passwordField.clear()
        LockState.attempt()
        passwordField.forceActiveFocus()
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(Theme.primary, 0.64) }
            GradientStop { position: 0.48; color: Qt.alpha(Theme.primary, 0.36) }
            GradientStop { position: 1; color: Qt.alpha(Theme.primary, 0.72) }
        }
    }

    Flickable {
        id: viewport
        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(height, layout.implicitHeight + 48)
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        GridLayout {
            id: layout
            anchors.centerIn: parent
            width: Math.min(parent.width - 32, view.wide ? 1120 : 500)
            columns: view.wide ? 3 : 2
            columnSpacing: view.wide ? 24 : 10
            rowSpacing: 14
            opacity: view.entered && !LockState.unlocking ? 1 : 0

            Behavior on opacity {
                SequentialAnimation {
                    PauseAnimation { duration: LockState.unlocking ? 120 : 0 }
                    NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                }
            }

            Rectangle {
                id: card
                Layout.row: 0
                Layout.column: view.wide ? 1 : 0
                Layout.columnSpan: view.wide ? 1 : 2
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                Layout.preferredWidth: view.wide ? 368 : layout.width
                implicitHeight: credentials.implicitHeight + 48
                radius: 24
                color: view.glass
                border.color: Theme.borderCard

                transform: Translate {
                    y: LockState.unlocking ? -16 : view.entered ? 0 : 24
                    Behavior on y { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                }

                ColumnLayout {
                    id: credentials
                    anchors.fill: parent
                    anchors.margins: 24
                    spacing: view.compact ? 8 : 13
                    transform: Translate { id: shake }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "SESIÓN BLOQUEADA"
                        color: Theme.fgDim
                        font.family: Theme.font
                        font.pixelSize: 11
                        font.letterSpacing: 2
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Clock.time
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: view.compact ? 56 : 78
                        font.weight: Font.Light
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Clock.day + " · " + Clock.date
                        color: Theme.fgDim
                        font.family: Theme.font
                        font.pixelSize: 13
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 4
                        implicitWidth: 48
                        implicitHeight: 48
                        radius: 24
                        color: Theme.accentSoft
                        border.color: Theme.accentLine
                        visible: !view.compact

                        Text {
                            anchors.centerIn: parent
                            text: String(System.username || "?").charAt(0).toUpperCase()
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 23
                            font.bold: true
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 4
                        text: System.username
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 14
                        font.bold: true
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 48
                        radius: 13
                        color: Theme.bgInput
                        border.color: LockState.errorText ? "#ff8278"
                            : passwordField.activeFocus ? Theme.accent : Theme.borderCard
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        TextInput {
                            id: passwordField
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            focus: true
                            readOnly: LockState.authenticating || LockState.unlocking
                            echoMode: TextInput.Password
                            passwordMaskDelay: 0
                            inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                            selectionColor: Theme.accent
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 16
                            Accessible.name: "Contraseña"
                            onAccepted: view.submit()
                            onTextEdited: LockState.errorText = ""
                            Keys.onPressed: event => {
                                if (event.matches(StandardKey.Paste))
                                    event.accepted = true
                            }
                        }

                        Text {
                            anchors.left: passwordField.left
                            anchors.verticalCenter: parent.verticalCenter
                            visible: passwordField.length === 0 && !passwordField.inputMethodComposing
                            text: "Contraseña"
                            color: Theme.fgDim
                            font.family: Theme.font
                            font.pixelSize: 13
                        }
                    }

                    Rectangle {
                        id: unlockButton
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        radius: height / 2
                        color: Theme.accent
                        opacity: view.ready ? 1 : 0.68
                        scale: unlockTap.pressed ? 0.96 : 1
                        Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutBack } }
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                        Accessible.role: Accessible.Button
                        Accessible.name: unlockLabel.text
                        Accessible.onPressAction: view.submit()

                        Text {
                            id: unlockLabel
                            anchors.centerIn: parent
                            text: LockState.unlocking ? "Desbloqueado"
                                : LockState.authenticating ? "Verificando…" : "Desbloquear"
                            color: Theme.onAccent
                            font.family: Theme.font
                            font.pixelSize: 13
                            font.bold: true
                        }

                        HoverHandler { cursorShape: view.ready ? Qt.PointingHandCursor : Qt.ArrowCursor }
                        TapHandler {
                            id: unlockTap
                            enabled: view.ready
                            onTapped: view.submit()
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        text: LockState.errorText || "Intro para desbloquear"
                        color: LockState.errorText ? Theme.fg : Theme.fgDim
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        wrapMode: Text.WordWrap
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                }
            }

            ColumnLayout {
                Layout.row: view.wide ? 0 : 1
                Layout.column: 0
                Layout.fillWidth: true
                Layout.preferredWidth: 300
                Layout.minimumWidth: 0
                spacing: 12
                opacity: view.entered ? 1 : 0
                transform: Translate {
                    x: view.entered ? 0 : -28
                    Behavior on x {
                        SequentialAnimation {
                            PauseAnimation { duration: 75 }
                            NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
                        }
                    }
                }
                Behavior on opacity { NumberAnimation { duration: 480 } }

                Rectangle {
                    id: media
                    Layout.fillWidth: true
                    implicitHeight: 104
                    radius: 28
                    color: view.glass
                    border.color: Theme.borderCard

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        Rectangle {
                            id: cover
                            Layout.preferredWidth: view.wide ? 58 : 36
                            Layout.preferredHeight: width
                            visible: media.width >= 160
                            radius: width / 2
                            color: Theme.accentSoft
                            border.color: Theme.accentLine

                            Text {
                                anchors.centerIn: parent
                                text: "♪"
                                color: Theme.accent
                                font.pixelSize: 23
                                visible: art.status !== Image.Ready
                            }

                            Image {
                                id: art
                                anchors.fill: parent
                                source: view.player?.trackArtUrl || ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                visible: false
                            }

                            Rectangle {
                                id: mask
                                anchors.fill: parent
                                radius: width / 2
                                visible: false
                            }

                            OpacityMask {
                                anchors.fill: parent
                                source: art
                                maskSource: mask
                                visible: art.status === Image.Ready
                                RotationAnimation on rotation {
                                    running: view.playing && art.status === Image.Ready
                                    from: 0
                                    to: 360
                                    duration: 22000
                                    loops: Animation.Infinite
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 4

                            Text {
                                Layout.fillWidth: true
                                text: view.player?.trackTitle || "Sin reproducción"
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: view.player?.trackArtist || ""
                                visible: text !== ""
                                color: Theme.fgDim
                                font.family: Theme.font
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.topMargin: 6
                                implicitHeight: 4
                                radius: 2
                                color: Theme.track

                                Rectangle {
                                    width: parent.width * view.mediaProgress
                                    height: parent.height
                                    radius: 2
                                    color: Theme.accent
                                    Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            radius: 16
                            visible: view.player?.canTogglePlaying ?? false
                            color: mediaHover.hovered ? Theme.accentMedium : Theme.accentSoft
                            scale: mediaTap.pressed ? 0.84 : 1
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Accessible.role: Accessible.Button
                            Accessible.name: view.playing ? "Pausar" : "Reproducir"
                            Accessible.onPressAction: view.player?.togglePlaying()

                            Text {
                                anchors.centerIn: parent
                                text: view.playing ? "Ⅱ" : "▶"
                                color: Theme.accent
                                font.pixelSize: 14
                            }

                            HoverHandler { id: mediaHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { id: mediaTap; onTapped: view.player?.togglePlaying() }
                        }
                    }
                }

                LockInfoCard {
                    Layout.fillWidth: true
                    icon: "󰂚"
                    label: "Notificaciones"
                    value: UIState.unreadCount ? UIState.unreadCount + " sin leer" : "Todo al día"
                    pulse: UIState.unreadCount > 0
                }

                LockInfoCard {
                    Layout.fillWidth: true
                    icon: Weather.emoji
                    label: "Clima"
                    value: Weather.temp + "  " + Weather.desc
                    sub: Weather.cityLabel
                }
            }

            ColumnLayout {
                Layout.row: view.wide ? 0 : 1
                Layout.column: view.wide ? 2 : 1
                Layout.fillWidth: true
                Layout.preferredWidth: 300
                Layout.minimumWidth: 0
                spacing: 12
                opacity: view.entered ? 1 : 0
                transform: Translate {
                    x: view.entered ? 0 : 28
                    Behavior on x {
                        SequentialAnimation {
                            PauseAnimation { duration: 150 }
                            NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
                        }
                    }
                }
                Behavior on opacity { NumberAnimation { duration: 540 } }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: view.wide ? 14 : 6

                    Repeater {
                        model: [
                            { label: "CPU", value: System.cpu },
                            { label: "RAM", value: System.ram }
                        ]

                        delegate: Item {
                            id: meter
                            required property var modelData
                            property real sweep: Math.max(0, Math.min(100, Number(modelData.value) || 0)) * 3.6
                            implicitWidth: view.wide ? 96 : Math.max(49, Math.min(78, (layout.width - 44) / 4))
                            implicitHeight: implicitWidth
                            Behavior on sweep { NumberAnimation { duration: 550; easing.type: Easing.OutCubic } }

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: view.glass
                                border.color: Theme.borderCard
                            }

                            Shape {
                                anchors.fill: parent
                                preferredRendererType: Shape.CurveRenderer

                                ShapePath {
                                    fillColor: "transparent"
                                    strokeColor: Theme.track
                                    strokeWidth: 3

                                    PathAngleArc {
                                        centerX: meter.width / 2
                                        centerY: meter.height / 2
                                        radiusX: centerX - 5
                                        radiusY: radiusX
                                        startAngle: -90
                                        sweepAngle: 360
                                    }
                                }

                                ShapePath {
                                    fillColor: "transparent"
                                    strokeColor: Theme.accent
                                    strokeWidth: 3
                                    capStyle: ShapePath.RoundCap

                                    PathAngleArc {
                                        centerX: meter.width / 2
                                        centerY: meter.height / 2
                                        radiusX: centerX - 5
                                        radiusY: radiusX
                                        startAngle: -90
                                        sweepAngle: meter.sweep
                                    }
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 2

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: meter.modelData.value + "%"
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: view.wide ? 18 : 12
                                    font.bold: true
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: meter.modelData.label
                                    color: Theme.fgDim
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }
                }

                LockInfoCard {
                    Layout.fillWidth: true
                    icon: System.netType === "wifi" ? "󰤨" : "󰈀"
                    label: "Red"
                    value: System.netType === "offline" ? "Sin conexión" : System.netSsid
                    sub: System.netType === "offline" ? "" : System.netSpeed
                }

                LockInfoCard {
                    Layout.fillWidth: true
                    icon: System.hasBattery ? "󰁹" : "󰍛"
                    label: System.hasBattery ? "Batería" : "Sistema"
                    value: System.hasBattery ? System.batPercent + "%" : System.cpuTemp + " °C"
                    sub: System.hasBattery ? System.batTimeLabel : "Disco " + System.disk + "%"
                    progress: System.hasBattery ? System.batPercent / 100 : -1
                }
            }
        }
    }

    SequentialAnimation {
        id: reject
        NumberAnimation { target: shake; property: "x"; to: -9; duration: 50 }
        NumberAnimation { target: shake; property: "x"; to: 7; duration: 70 }
        NumberAnimation { target: shake; property: "x"; to: -4; duration: 65 }
        NumberAnimation { target: shake; property: "x"; to: 0; duration: 85; easing.type: Easing.OutCubic }
    }

    Connections {
        target: LockState
        function onFailCountChanged() { reject.restart() }
        function onAuthenticatingChanged() {
            if (LockState.authenticating) passwordField.clear()
        }
    }

    Timer {
        interval: 500
        running: view.playing
        repeat: true
        onTriggered: view.player?.positionChanged()
    }
}
