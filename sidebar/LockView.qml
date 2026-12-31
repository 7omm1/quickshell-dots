pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell.Services.Mpris
import "../services"

FocusScope {
    id: view

    required property bool secure
    readonly property bool wide: width >= 740
    readonly property bool narrow: width < 480
    readonly property bool compact: height < 650
    readonly property bool ready: secure && !LockState.authenticating && !LockState.unlocking
    readonly property color accent: "#c9b5ff"
    property bool revealPassword: false
    property string notice: ""
    property var networkHistory: Array(25).fill(0)
    readonly property int networkInterval: 6000
    readonly property var week: {
        const monday = new Date(Clock.now)
        monday.setDate(monday.getDate() - (monday.getDay() + 6) % 7)
        return Array.from({ length: 7 }, (_, index) => {
            const day = new Date(monday)
            day.setDate(monday.getDate() + index)
            return day
        })
    }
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
        revealPassword = false
        passwordField.clear()
        LockState.attempt()
        passwordField.forceActiveFocus()
    }

    Rectangle { anchors.fill: parent; color: "#40101422" }

    Canvas {
        anchors.fill: parent
        opacity: 0.62
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const ink = ctx.createLinearGradient(0, 0, width, height)
            ink.addColorStop(0, "#709b8b")
            ink.addColorStop(0.5, "#445372")
            ink.addColorStop(1, "#9671be")
            ctx.strokeStyle = ink
            ctx.lineWidth = 0.7
            for (let line = 0; line < 26; line++) {
                ctx.beginPath()
                for (let x = 0; x <= width + 8; x += 8) {
                    const y = height * 0.17 + line * height * 0.025
                        + Math.sin(x / 165 + line * 0.16) * height * 0.071 + x * 0.12
                    if (x === 0) ctx.moveTo(x, y)
                    else ctx.lineTo(x, y)
                }
                ctx.stroke()
            }
        }
    }

    Flickable {
        id: viewport
        anchors.fill: parent
        anchors.topMargin: 64
        anchors.bottomMargin: 64
        contentWidth: width
        contentHeight: Math.max(height, panel.implicitHeight + 32)
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Rectangle {
            id: panel
            anchors.centerIn: parent
            width: Math.min(parent.width - 32, view.wide ? 1040 : 680)
            implicitHeight: layout.implicitHeight + (view.narrow ? 28 : 40)
            radius: 28
            color: "#f2121624"
            border.color: "#40374d"
            clip: true

            opacity: view.entered && !LockState.unlocking ? 1 : 0
            scale: view.entered && !LockState.unlocking ? 1 : 0.97
            Behavior on scale { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

            GridLayout {
                id: layout
                anchors.centerIn: parent
                width: parent.width - (view.narrow ? 28 : 40)
                columns: view.wide ? 3 : view.narrow ? 1 : 2
                columnSpacing: 12
                rowSpacing: 12

                RowLayout {
                    Layout.row: 0
                    Layout.column: 0
                    Layout.columnSpan: layout.columns
                    Layout.fillWidth: true
                    Text { text: "PANEL DE SESIÓN"; color: view.accent; font.letterSpacing: 2 }
                    Item { Layout.fillWidth: true }
                    Text { text: "01 / LOCAL"; color: "#c1b8cb"; font.letterSpacing: 2 }
                }

                GridLayout {
                    Layout.row: 1
                    Layout.column: 0
                    Layout.columnSpan: view.wide ? 3 : view.narrow ? 1 : 2
                    Layout.fillWidth: true
                    columns: view.narrow ? 2 : 3
                    columnSpacing: 12
                    rowSpacing: 12

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 185
                        Layout.column: 0
                        Layout.row: 0
                        Layout.columnSpan: 1
                        implicitHeight: 145
                        radius: 20
                        color: "#161a29"
                        border.color: "#303444"
                        Column {
                            anchors.fill: parent
                            anchors.margins: view.narrow ? 10 : 17
                            spacing: 8
                            Row {
                                spacing: 8
                                Text { text: "󰥔"; color: view.accent; font.family: Theme.font; font.pixelSize: 13 }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "HORA LOCAL"
                                    color: "#c1c7db"
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                    font.bold: true
                                    font.letterSpacing: 1.4
                                }
                            }
                            Text { text: Clock.time; color: "#f4edf9"; font.family: Theme.font; font.pixelSize: view.narrow ? 34 : 49; font.weight: Font.Medium; font.letterSpacing: -2 }
                            Text { text: Clock.day.charAt(0).toUpperCase() + Clock.day.slice(1); color: "#c1b8cb"; font.family: Theme.font; font.pixelSize: 14 }
                        }
                    }
                    Rectangle {

                        Layout.fillWidth: true
                        Layout.preferredWidth: 560
                        Layout.column: view.narrow ? 0 : 1
                        Layout.row: view.narrow ? 1 : 0
                        Layout.columnSpan: view.narrow ? 2 : 1
                        implicitHeight: 145
                        radius: 20
                        color: "#161a29"
                        border.color: "#303444"
                        Column {
                            anchors.fill: parent
                            anchors.margins: view.narrow ? 10 : 17
                            spacing: 9
                            Row {
                                spacing: 8
                                Text { text: "󰃭"; color: view.accent; font.family: Theme.font; font.pixelSize: 13 }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "CALENDARIO"
                                    color: "#c1c7db"
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                    font.bold: true
                                    font.letterSpacing: 1.4
                                }
                            }
                            Text { text: Clock.now.getDate() + " De " + Qt.locale("es_ES").monthName(Clock.now.getMonth()).replace(/^./, ch => ch.toUpperCase()); color: "#f4edf9"; font.family: Theme.font; font.pixelSize: 16; font.bold: true }
                            Row {
                                id: calendarWeek
                                width: parent.width
                                spacing: 3
                                Repeater {
                                    model: view.week
                                    delegate: Rectangle {
                                        required property date modelData
                                        readonly property bool today: modelData.getDate() === Clock.now.getDate()
                                        width: (calendarWeek.width - 6 * calendarWeek.spacing) / 7
                                        height: 43
                                        radius: 8
                                        color: today ? view.accent : "transparent"
                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 5
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: "DLMXJVS"[parent.parent.modelData.getDay()]
                                                color: parent.parent.today ? "#211631" : "#c1b8cb"
                                                font.pixelSize: 10
                                            }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: parent.parent.modelData.getDate()
                                                color: parent.parent.today ? "#211631" : "#f4edf9"
                                                font.pixelSize: 13
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 185
                        Layout.column: view.narrow ? 1 : 2
                        Layout.row: 0
                        Layout.columnSpan: 1
                        implicitHeight: 145
                        radius: 20
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#161a29" }
                            GradientStop { position: 0.4; color: "#161a29" }
                            GradientStop { position: 1; color: "#292641" }
                        }
                        border.color: "#303444"
                        Column {
                            anchors.fill: parent
                            anchors.margins: view.narrow ? 10 : 17
                            spacing: 8
                            Row {
                                spacing: 8
                                Text { text: "󰖕"; color: view.accent; font.family: Theme.font; font.pixelSize: 13 }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "CLIMA"
                                    color: "#c1c7db"
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                    font.bold: true
                                    font.letterSpacing: 1.4
                                }
                            }
                            RowLayout {
                                width: parent.width
                                spacing: 3
                                Text {
                                    Layout.fillWidth: true
                                    text: Weather.temp.replace(/C$/, "")
                                    color: "#f4edf9"
                                    font.family: Theme.font
                                    font.pixelSize: view.narrow ? 33 : 46
                                    font.weight: Font.Light
                                    font.letterSpacing: -2
                                }
                                Text {
                                    text: "󰖕"
                                    color: view.accent
                                    font.family: Theme.font
                                    font.pixelSize: view.narrow ? 22 : 31
                                }
                            }
                            Text { width: parent.width; text: Weather.cityLabel || Weather.desc; color: "#c1b8cb"; font.family: Theme.font; font.pixelSize: 13; elide: Text.ElideRight }
                        }
                    }
                }

                Rectangle {
                    id: card
                    Layout.row: 2
                    Layout.column: view.wide ? 1 : 0
                    Layout.columnSpan: view.wide || view.narrow ? 1 : 2
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillHeight: view.wide
                    Layout.preferredWidth: view.wide ? 560 : layout.width
                    Layout.fillWidth: true
                    implicitHeight: Math.max(408, credentials.implicitHeight + 72)
                    radius: 21
                    clip: true
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#222036" }
                        GradientStop { position: 0.61; color: "#17182a" }
                        GradientStop { position: 1; color: "#1e192f" }
                    }
                    border.color: "#554468"

                    transform: Translate {
                        y: LockState.unlocking ? -16 : view.entered ? 0 : 24
                        Behavior on y { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                    }

                    Canvas {
                        id: lockRings
                        anchors.top: parent.top
                        width: parent.width
                        height: 180
                        property double startedAt: 0

                        Timer {
                            interval: 66
                            repeat: true
                            running: !System.displaysOff && view.visible && view.entered && !LockState.unlocking
                            onRunningChanged: if (running) lockRings.startedAt = Date.now()
                            onTriggered: lockRings.requestPaint()
                        }
                        opacity: 0.85
                        onWidthChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.reset()
                            const x = width / 2
                            const y = 58
                            const light = ctx.createRadialGradient(x, y, 0, x, y, 130)
                            light.addColorStop(0, "rgba(111, 85, 164, 0.36)")
                            light.addColorStop(1, "rgba(111, 85, 164, 0)")
                            ctx.fillStyle = light
                            ctx.fillRect(1, 1, width - 2, height - 2)
                            ctx.strokeStyle = "#514668"
                            ctx.lineWidth = 0.75
                            for (const radius of [44, 62, 80, 103, 129]) {
                                ctx.setLineDash(radius === 62 || radius === 103 ? [2, 4] : [])
                                ctx.beginPath()
                                ctx.arc(x, y, radius, 0, Math.PI * 2)
                                ctx.stroke()
                            }
                            ctx.setLineDash([2, 5])
                            ctx.beginPath()
                            ctx.moveTo(10, y)
                            ctx.lineTo(width - 10, y)
                            ctx.moveTo(x, 7)
                            ctx.lineTo(x, 162)
                            ctx.stroke()
                            ctx.setLineDash([])
                            ctx.lineCap = "round"
                            const seconds = startedAt > 0 ? (Date.now() - startedAt) / 1000 : 0
                            const radii = [44, 62, 80, 103, 129]
                            radii.forEach((radius, index) => {
                                const direction = index % 2 === 0 ? 1 : -1
                                const angle = direction * seconds * 2 * Math.PI / (6 + index * 1.4) + index * 1.7
                                ctx.strokeStyle = "rgba(170, 144, 221, 0.46)"
                                ctx.lineWidth = 1.25
                                ctx.beginPath()
                                ctx.arc(x, y, radius, angle - direction * 0.55, angle, direction < 0)
                                ctx.stroke()
                                ctx.fillStyle = "#ac94dc"
                                ctx.beginPath()
                                ctx.arc(x + Math.cos(angle) * radius, y + Math.sin(angle) * radius, 1.9, 0, Math.PI * 2)
                                ctx.fill()
                            })
                        }
                    }

                    ColumnLayout {
                        id: credentials
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 57
                        width: parent.width - (view.narrow ? 36 : 48)
                        spacing: 10
                        transform: Translate { id: shake }

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.bottomMargin: 6
                            implicitWidth: 66
                            implicitHeight: 66
                            radius: 22
                            color: "#372953"
                            border.color: "#8874aa"
                            rotation: view.entered ? 0 : -25
                            Behavior on rotation { NumberAnimation { duration: 700; easing.type: Easing.OutBack } }
                            Text { anchors.centerIn: parent; text: "󰌾"; color: view.accent; font.family: Theme.font; font.pixelSize: 28 }
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Desbloquear"
                            color: "#f4edf9"
                            font.family: Theme.font
                            font.pixelSize: 34
                            font.bold: true
                            Layout.bottomMargin: 10
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 58
                            radius: 13
                            color: "#121424"
                            border.color: LockState.errorText ? "#ff8278"
                                : "#4c4263"
                            Behavior on border.color { ColorAnimation { duration: 220 } }
                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰌾"
                                color: "#cbb8ef"
                                font.family: Theme.font
                                font.pixelSize: 15
                            }

                            ListView {
                                id: neonDots
                                anchors.fill: passwordField
                                anchors.leftMargin: -3
                                visible: !view.revealPassword
                                orientation: ListView.Horizontal
                                interactive: false
                                clip: true
                                spacing: 0
                                model: ListModel { id: dotModel }
                                function followCursor() {
                                    if (count > 0)
                                        positionViewAtIndex(Math.min(passwordField.cursorPosition, count - 1), ListView.Contain)
                                }
                                delegate: Item {
                                    width: 39
                                    height: neonDots.height
                                    Canvas {
                                        anchors.centerIn: parent
                                        width: 45
                                        height: 45
                                        onPaint: {
                                            const ctx = getContext("2d")
                                            ctx.reset()
                                            const x = width / 2
                                            const y = height / 2
                                            const light = ctx.createRadialGradient(x, y, 0, x, y, x)
                                            light.addColorStop(0, "rgba(247, 216, 255, 0.94)")
                                            light.addColorStop(0.17, "rgba(236, 177, 255, 0.79)")
                                            light.addColorStop(0.33, "rgba(218, 130, 255, 0.51)")
                                            light.addColorStop(0.52, "rgba(182, 83, 255, 0.27)")
                                            light.addColorStop(0.73, "rgba(155, 67, 255, 0.10)")
                                            light.addColorStop(1, "rgba(155, 67, 255, 0)")
                                            ctx.fillStyle = light
                                            ctx.fillRect(0, 0, width, height)
                                        }
                                    }
                                }
                                add: Transition {
                                    ParallelAnimation {
                                        SequentialAnimation {
                                            NumberAnimation { property: "y"; from: -25; to: 4; duration: 155; easing.type: Easing.InQuad }
                                            NumberAnimation { property: "y"; to: 0; duration: 240; easing.type: Easing.OutElastic }
                                        }
                                        NumberAnimation { property: "scale"; from: 0.55; to: 1; duration: 290; easing.type: Easing.OutBack }
                                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 130 }
                                    }
                                }
                                remove: Transition {
                                    ParallelAnimation {
                                        NumberAnimation { property: "y"; to: 24; duration: 210; easing.type: Easing.InQuad }
                                        NumberAnimation { property: "scale"; to: 0.45; duration: 210 }
                                        NumberAnimation { property: "opacity"; to: 0; duration: 210 }
                                    }
                                }
                                displaced: Transition {
                                    NumberAnimation { properties: "x"; duration: 230; easing.type: Easing.OutCubic }
                                }
                            }

                            TextInput {
                                id: passwordField
                                anchors.fill: parent
                                anchors.leftMargin: 38
                                anchors.rightMargin: 44
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true
                                focus: true
                                readOnly: LockState.authenticating || LockState.unlocking
                                echoMode: view.revealPassword ? TextInput.Normal : TextInput.Password
                                passwordMaskDelay: 0
                                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                                selectionColor: view.accent
                                color: view.revealPassword ? "#f4edf9" : "transparent"
                                selectedTextColor: color
                                cursorVisible: false
                                cursorDelegate: Item { width: 0 }
                                onActiveFocusChanged: if (!activeFocus) view.revealPassword = false
                                font.family: Theme.font
                                font.pixelSize: 16
                                Accessible.name: "Contraseña"
                                onAccepted: view.submit()
                                onLengthChanged: if (length === 0) dotModel.clear()
                                onCursorPositionChanged: neonDots.followCursor()
                                onTextEdited: {
                                    LockState.errorText = ""
                                    const delta = length - dotModel.count
                                    if (delta < 0)
                                        dotModel.remove(Math.min(cursorPosition, length), -delta)
                                    for (let index = 0; index < delta; index++)
                                        dotModel.insert(Math.max(0, cursorPosition - delta) + index, {})
                                    neonDots.followCursor()
                                }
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
                                color: "#c1b8cb"
                                font.family: Theme.font
                                font.pixelSize: 13
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: view.revealPassword ? "󰈉" : "󰈈"
                                color: view.accent
                                font.family: Theme.font
                                font.pixelSize: 20
                                Accessible.role: Accessible.Button
                                Accessible.name: view.revealPassword ? "Ocultar contraseña" : "Mostrar contraseña"
                                Accessible.onPressAction: view.revealPassword = !view.revealPassword
                                TapHandler { onTapped: view.revealPassword = !view.revealPassword }
                            }
                        }

                        Rectangle {
                            id: unlockButton
                            Layout.fillWidth: true
                            Layout.preferredHeight: 44
                            radius: 11
                            color: "#c4affb"
                            opacity: view.ready ? 1 : 0.68
                            scale: unlockTap.pressed ? 0.94 : unlockHover.hovered && view.ready ? 1.025 : 1
                            Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutBack } }
                            Behavior on opacity { NumberAnimation { duration: 160 } }
                            Accessible.role: Accessible.Button
                            Accessible.name: unlockLabel.text
                            Accessible.onPressAction: view.submit()

                            Text {
                                id: unlockLabel
                                anchors.centerIn: parent
                                text: LockState.unlocking ? "Desbloqueado"
                                    : LockState.authenticating ? "Verificando…" : "Desbloquear →"
                                color: "#211631"
                                font.family: Theme.font
                                font.pixelSize: 14
                                font.bold: true
                            }

                            HoverHandler { id: unlockHover; cursorShape: view.ready ? Qt.PointingHandCursor : Qt.ArrowCursor }
                            TapHandler {
                                id: unlockTap
                                enabled: view.ready
                                onTapped: view.submit()
                            }
                        }


                        Text {
                            Layout.fillWidth: true
                            visible: LockState.errorText !== ""
                            Layout.preferredHeight: visible ? 28 : 0
                            text: LockState.errorText
                            color: "#f4edf9"
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            wrapMode: Text.WordWrap
                            font.family: Theme.font
                            font.pixelSize: 11
                        }
                    }
                }

                Rectangle {
                    id: media
                    Layout.row: view.wide ? 2 : 3
                    Layout.column: view.wide || view.narrow ? 0 : 1
                    Layout.fillWidth: true
                    Layout.fillHeight: view.wide
                    Layout.preferredWidth: 185
                    Layout.minimumWidth: 0
                    implicitHeight: view.wide ? 408 : 210
                    radius: 20
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#252b42" }
                        GradientStop { position: 1; color: "#161927" }
                    }
                    border.color: "#3a4056"

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 10

                        Text {
                            text: "♫  SONIDO"
                            color: "#c1b8cb"
                            font.family: Theme.font
                            font.pixelSize: 11
                            font.letterSpacing: 2
                        }

                        Rectangle {
                            id: cover
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 50
                            radius: 12
                            clip: true
                            color: "#302640"
                            border.color: "#554468"

                            Canvas {
                                id: spiral
                                anchors.fill: parent
                                z: 1
                                property double animationStart: 0

                                Timer {
                                    interval: 66
                                    repeat: true
                                    running: !System.displaysOff && view.visible && view.entered && !LockState.unlocking
                                    onRunningChanged: if (running) spiral.animationStart = Date.now()
                                    onTriggered: spiral.requestPaint()
                                }

                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()
                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.reset()
                                    ctx.translate(width / 2, height / 2)
                                    ctx.lineCap = "round"
                                    const span = Math.min(width, height)
                                    const turn = 2 * Math.PI
                                    const seconds = animationStart > 0 ? (Date.now() - animationStart) / 1000 : 0

                                    for (let ring = 0; ring < 18; ring++) {
                                        const rx = span * 0.30 + ring * 4
                                        const ry = span * 0.08 + ring * 2
                                        ctx.rotate(0.22)
                                        ctx.strokeStyle = "#aa8fe8"
                                        ctx.globalAlpha = 0.42
                                        ctx.lineWidth = 1
                                        ctx.beginPath()
                                        ctx.ellipse(-rx, -ry, rx * 2, ry * 2)
                                        ctx.stroke()

                                        const head = ((seconds / (4 + ring * 0.27) + ring * 0.137) % 1) * turn
                                        ctx.strokeStyle = "#e0c6ff"
                                        ctx.lineWidth = 1.45
                                        for (let segment = 0; segment < 12; segment++) {
                                            const start = head - (12 - segment) * 0.085
                                            const end = start + 0.085
                                            ctx.globalAlpha = 0.06 + segment * 0.054
                                            ctx.beginPath()
                                            ctx.moveTo(rx * Math.cos(start), ry * Math.sin(start))
                                            ctx.lineTo(rx * Math.cos(end), ry * Math.sin(end))
                                            ctx.stroke()
                                        }
                                    }
                                }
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
                                radius: cover.radius
                                visible: false
                            }

                            OpacityMask {
                                anchors.fill: parent
                                source: art
                                maskSource: mask
                                visible: art.status === Image.Ready
                                opacity: 0.22
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 4

                            Text {
                                Layout.fillWidth: true
                                text: view.player?.trackTitle || "Frecuencia polar"
                                color: "#f4edf9"
                                font.family: Theme.font
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: view.player?.trackArtist || (view.player ? "" : "Ambient · 01")
                                visible: text !== ""
                                color: "#c1b8cb"
                                font.family: Theme.font
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.topMargin: 6
                                implicitHeight: 4
                                radius: 2
                                color: "#443953"

                                Rectangle {
                                    width: parent.width * view.mediaProgress
                                    height: parent.height
                                    radius: 2
                                    color: view.accent
                                    Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                                }
                            }
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 44
                            Layout.preferredHeight: 44
                            radius: 16
                            opacity: view.player?.canTogglePlaying ? 1 : 0.45
                            color: mediaHover.hovered ? "#dbcaff" : view.accent
                            scale: mediaTap.pressed ? 0.84 : 1
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Accessible.role: Accessible.Button
                            Accessible.name: view.playing ? "Pausar" : "Reproducir"
                            Accessible.onPressAction: view.player?.togglePlaying()

                            Text {
                                anchors.centerIn: parent
                                text: view.playing ? "Ⅱ" : "▶"
                                color: "#211631"
                                font.pixelSize: 14
                            }

                            HoverHandler { id: mediaHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { id: mediaTap; enabled: view.player?.canTogglePlaying ?? false; onTapped: view.player?.togglePlaying() }
                        }
                    }
                }

                Rectangle {
                    Layout.row: view.wide ? 2 : view.narrow ? 4 : 3
                    Layout.column: view.wide ? 2 : 0
                    Layout.fillWidth: true
                    Layout.fillHeight: view.wide
                    Layout.preferredWidth: 185
                    implicitHeight: view.wide ? 408 : 260
                    radius: 20
                    color: "#161a29"
                    border.color: "#303444"

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 10

                        Text {
                            text: "⌁ SISTEMA"
                            color: "#c1b8cb"
                            font.family: Theme.font
                            font.pixelSize: 11
                            font.letterSpacing: 2
                        }

                        RowLayout {
                            Layout.topMargin: 7
                            spacing: 10
                            Text { Layout.alignment: Qt.AlignTop; text: "󰤨"; color: "#91e1d6"; font.family: Theme.font }
                            Column {
                                spacing: 3
                                Text { text: "Conexión"; color: "#f0effa"; font.pixelSize: 14; font.weight: Font.DemiBold }
                                Text { text: System.netType === "offline" ? "Sin conexión" : "En línea"; color: "#b7bdd2"; font.pixelSize: 14 }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#303444" }

                        RowLayout {
                            spacing: 10
                            Text { Layout.alignment: Qt.AlignTop; text: "󰁹"; color: "#91e1d6"; font.family: Theme.font }
                            Column {
                                spacing: 3
                                Text { text: "Batería"; color: "#f0effa"; font.pixelSize: 14; font.weight: Font.DemiBold }
                                Text {
                                    text: System.hasBattery ? System.batPercent + "%" + (System.batCharging ? " · Cargando" : "") : "Sin batería"
                                    color: "#b7bdd2"
                                    font.pixelSize: 14
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 4
                            radius: 2
                            color: "#303444"
                            Rectangle {
                                width: System.hasBattery ? parent.width * System.batPercent / 100 : 0
                                height: parent.height
                                radius: 2
                                color: "#91e1d6"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            Repeater {
                                model: ["CPU", "GPU", "RAM"]
                                delegate: Item {
                                    id: resource
                                    required property string modelData
                                    readonly property bool available: modelData !== "GPU" || System.hasGpu
                                    readonly property int usage: modelData === "CPU" ? System.cpu
                                        : modelData === "GPU" ? System.gpu : System.ram
                                    Layout.fillWidth: true
                                    implicitHeight: 21
                                    RowLayout {
                                        anchors.fill: parent
                                        Text { text: resource.modelData; color: "#b7bdd2"; font.pixelSize: 11 }
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 3
                                            radius: 2
                                            color: "#303444"
                                            Rectangle {
                                                width: resource.available ? parent.width * resource.usage / 100 : 0
                                                height: parent.height
                                                radius: 2
                                                color: "#b9a6ef"
                                                Behavior on width { NumberAnimation { duration: 850; easing.type: Easing.InOutCubic } }
                                            }
                                        }
                                        Text {
                                            Layout.preferredWidth: 29
                                            horizontalAlignment: Text.AlignRight
                                            text: resource.available ? resource.usage + "%" : "—"
                                            color: "#f0effa"
                                            font.pixelSize: 11
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Canvas {
                            id: activityChart
                            Layout.fillWidth: true
                            Layout.preferredHeight: 54
                            property real phase: 0
                            property real ceiling: Math.max(32, ...view.networkHistory)
                            Behavior on ceiling { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }
                            onCeilingChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPhaseChanged: requestPaint()
                            NumberAnimation on phase {
                                id: networkScroll
                                from: 0
                                to: 1
                                duration: view.networkInterval
                                running: false
                            }
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()
                                ctx.strokeStyle = "#394256"
                                ctx.setLineDash([2, 4])
                                for (let row = 1; row <= 3; row++) {
                                    const y = height * row / 4
                                    ctx.beginPath()
                                    ctx.moveTo(0, y)
                                    ctx.lineTo(width, y)
                                    ctx.stroke()
                                }
                                ctx.setLineDash([])
                                ctx.beginPath()
                                view.networkHistory.forEach((value, index) => {
                                    const x = width * (index - phase) / (view.networkHistory.length - 2)
                                    const y = height - 3 - value / ceiling * (height - 6)
                                    if (index === 0) ctx.moveTo(x, y)
                                    else ctx.lineTo(x, y)
                                })
                                ctx.strokeStyle = "#91e1d6"
                                ctx.stroke()
                                ctx.lineTo(width * 1.05, height)
                                ctx.lineTo(-width * 0.05, height)
                                ctx.closePath()
                                ctx.fillStyle = "rgba(145, 225, 214, 0.10)"
                                ctx.fill()
                            }
                        }
                        Text {
                            text: "RED ↓ " + (System.netType === "offline" ? "0 KB/s" : System.netSpeed)
                            color: "#b7bdd2"
                            font.family: "monospace"
                            font.pixelSize: 10
                            font.letterSpacing: 1
                        }
                    }
                }
            }
        }
    }

    Text {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 22
        text: "✦  ESPACIO PERSONAL"
        color: view.accent
        font.letterSpacing: 2
    }

    Text {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 22
        text: "SESIÓN BLOQUEADA"
        color: "#d0c7dc"
        font.pixelSize: 10
        font.letterSpacing: 1
    }

    Row {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: 20
        spacing: 16
        Repeater {
            model: [
                { label: "Acerca de", message: "Espacio personal · Panel de sesión local" },
                { label: "?", message: "Ingresa la contraseña de tu cuenta y pulsa Intro." }
            ]
            delegate: Text {
                id: footerButton
                required property var modelData
                text: modelData.label
                color: view.accent
                Accessible.role: Accessible.Button
                Accessible.name: text === "?" ? "Ayuda" : text
                function toggleNotice() {
                    view.notice = view.notice === modelData.message ? "" : modelData.message
                }
                Accessible.onPressAction: toggleNotice()
                TapHandler { onTapped: footerButton.toggleNotice() }
            }
        }
    }

    Rectangle {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 20
        anchors.bottomMargin: 49
        width: Math.min(parent.width - 40, noticeText.implicitWidth + 24)
        height: noticeText.implicitHeight + 20
        radius: 8
        visible: view.notice !== ""
        color: "#262032"
        border.color: view.accent
        Text {
            id: noticeText
            anchors.fill: parent
            anchors.margins: 10
            text: view.notice
            color: "#f1eaf9"
            wrapMode: Text.WordWrap
        }
        TapHandler { onTapped: view.notice = "" }
    }

    Timer {
        interval: view.networkInterval
        running: !System.displaysOff && view.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const rate = System.netType === "offline" ? 0 : System.downloadKiBps
            view.networkHistory = view.networkHistory.slice(1).concat(rate)
            networkScroll.restart()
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
        running: !System.displaysOff && view.playing
        repeat: true
        onTriggered: view.player?.positionChanged()
    }
}
