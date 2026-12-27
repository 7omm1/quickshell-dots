pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Effects
import QtQml.Models

Rectangle {
    id: root

    width: Screen.width
    height: Screen.height
    color: "#140e21"

    readonly property color fg: "#f6eeff"
    readonly property color muted: "#c8b8db"
    readonly property color accent: "#caa4ff"
    readonly property color line: "#66547c"
    property date now: new Date()
    property var stats: ({})
    property bool busy: false
    property bool revealed: false
    property string message: ""
    property string loginName: userModel.lastUser || (userModel.count > 0 ? accounts.currentText : "")
    readonly property bool wide: width >= 900
    readonly property bool compact: height < 690
    readonly property int inset: width < 700 ? 16 : 36
    readonly property url profilePhoto: "/var/lib/quickshell-sddm/avatar"
    readonly property string customBackground: "/var/lib/quickshell-sddm/wallpaper"

    function login() {
        if (busy || !loginName || !password.length || sessions.currentIndex < 0)
            return
        busy = true
        message = ""
        sddm.login(loginName, password.text, sessions.currentIndex)
    }

    function sessionKind(index) {
        if (index < 0 || index >= sessionEntries.count)
            return ""
        const entry = sessionEntries.items.get(index).model
        if (entry.type === 2 || /\/wayland-sessions$/.test(entry.directory))
            return "Wayland"
        if (entry.type === 1 || /\/xsessions$/.test(entry.directory))
            return "X11"
        return ""
    }

    function preferredSession() {
        const last = sessionModel.lastIndex
        let hyprland = -1
        for (let i = 0; i < sessionEntries.count; ++i) {
            if (sessionKind(i) !== "Wayland")
                continue
            const file = String(sessionEntries.items.get(i).model.file).split("/").pop()
            if (i === last && /^hyprland(?:-uwsm)?\.desktop$/i.test(file))
                return i
            if (/^hyprland(?:-uwsm)?\.desktop$/i.test(file) && (hyprland < 0 || file === "hyprland.desktop"))
                hyprland = i
        }
        if (last >= 0 && last < sessionEntries.count &&
                (hyprland < 0 || sessionKind(last) === "Wayland"))
            return last
        return hyprland >= 0 ? hyprland : sessionEntries.count > 0 ? 0 : -1
    }

    DelegateModel {
        id: sessionEntries
        model: sessionModel
        delegate: Item {}
    }

    function readStatus() {
        const request = new XMLHttpRequest()
        request.open("GET", "file:///run/quickshell-sddm/status.json")
        request.onload = function() {
            try { root.stats = JSON.parse(request.responseText) }
            catch (_) { root.stats = ({}) }
        }
        request.send()
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.readStatus()
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            root.busy = false
            root.message = "No se pudo iniciar sesión"
            password.clear()
            password.forceActiveFocus()
        }

        function onInformationMessage(message) {
            root.message = message
        }
    }

    Item {
        id: backdrop
        anchors.fill: parent

        Image {
            anchors.fill: parent
            source: config.background ? Qt.resolvedUrl(config.background) : "background.jpg"
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: Math.min(root.width, 2560)
            asynchronous: true
        }

        Image {
            anchors.fill: parent
            source: customAnimation.status === AnimatedImage.Ready ? "" : root.customBackground
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: Math.min(root.width, 2560)
            asynchronous: true
        }

        AnimatedImage {
            id: customAnimation
            anchors.fill: parent
            source: root.customBackground
            visible: status === AnimatedImage.Ready
            fillMode: Image.PreserveAspectCrop
            cache: false
            asynchronous: true
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#d0140e21" }
                GradientStop { position: 0.55; color: "#541d102f" }
                GradientStop { position: 1; color: "#b0140e21" }
            }
        }
    }

    RowLayout {
        id: connectionStatus
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: root.inset
        spacing: 8
        visible: !root.compact && !osk.visible

        Repeater {
            model: [
                { icon: root.stats.network === "Ethernet" ? "desktop" : "wifi", text: root.stats.network || "" },
                { icon: "battery", text: root.stats.battery || "" }
            ]
            delegate: Rectangle {
                id: statusChip
                required property var modelData
                visible: !!modelData.text
                implicitWidth: statusContent.implicitWidth + 22
                implicitHeight: 34
                radius: 17
                color: "#df191126"
                border.color: root.line

                RowLayout {
                    id: statusContent
                    anchors.centerIn: parent
                    Image {
                        source: "icons/" + statusChip.modelData.icon + ".svg"
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                    }
                    Label { text: statusChip.modelData.text; color: root.fg }
                }
            }
        }
    }

    readonly property real sideInset: wide ? Math.max(inset, width * 0.075) : inset
    readonly property real contentWidth: width - 2 * sideInset

    Flickable {
        id: viewport
        anchors.top: parent.top
        anchors.topMargin: connectionStatus.visible && connectionStatus.implicitWidth > 0 ? root.inset + 42 : 0
        anchors.bottom: osk.visible ? osk.top : footer.top
        anchors.bottomMargin: 8
        width: parent.width
        contentWidth: width
        contentHeight: main.height
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ScrollIndicator.vertical: ScrollIndicator {}

        Item {
            id: main
            width: viewport.width
            readonly property real sectionHeight: root.wide ? card.height : overview.height + 14 + card.height
            readonly property real sectionTop: Math.round((height - sectionHeight) / 2)
            height: Math.max(viewport.height, sectionHeight + 24)

            ColumnLayout {
                id: overview
                x: root.wide ? root.sideInset : (main.width - width) / 2
                y: main.sectionTop
                width: root.wide ? Math.min(640, root.contentWidth - card.width - 28) : card.width
                spacing: root.compact ? 7 : 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        Layout.alignment: Qt.AlignBaseline
                        text: Qt.formatTime(root.now, "HH:mm")
                        color: root.fg
                        renderType: Text.CurveRendering
                        font.pixelSize: Math.floor(root.wide ? Math.min(172, overview.width * 0.30)
                                                            : Math.min(root.compact ? 70 : 88, overview.width * 0.25))
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                    }
                    Text {
                        id: seconds
                        Layout.alignment: Qt.AlignBaseline
                        text: Qt.formatTime(root.now, "ss")
                        color: root.accent
                        renderType: Text.CurveRendering
                        font.pixelSize: Math.floor(root.wide ? Math.min(40, overview.width * 0.09) : 20)
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                        onTextChanged: tick.restart()

                        NumberAnimation {
                            id: tick
                            target: seconds
                            property: "opacity"
                            from: 0.56
                            to: 1
                            duration: 480
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Label {
                    Layout.fillWidth: true
                    text: Qt.locale("es_PE").toString(root.now, "dddd, d 'de' MMMM")
                    color: root.muted
                    font.pixelSize: root.wide ? 26 : 18
                    elide: Text.ElideRight
                }

                WeatherCard { Layout.fillWidth: true }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: root.compact ? 0 : 5
                    spacing: 7

                    Repeater {
                        model: ["CPU", "GPU", "RAM"]
                        delegate: MetricCard {
                            id: metric
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.preferredWidth: 1
                            label: modelData
                            detail: root.stats[metric.modelData.toLowerCase()] || ""
                            usage: (root.stats.usage || {})[metric.modelData.toLowerCase()]
                            accent: ["#caa4ff", "#8ce0e1", "#f6a9ce"][["CPU", "GPU", "RAM"].indexOf(modelData)]
                        }
                    }
                }
            }

            Rectangle {
                id: card
                width: root.wide ? Math.min(560, root.contentWidth * 0.48) : Math.min(500, root.contentWidth)
                height: Math.max(form.implicitHeight + 2 * form.anchors.margins, root.wide ? overview.height : 0)
                x: root.wide ? main.width - root.sideInset - width : (root.width - width) / 2
                y: main.sectionTop + (root.wide ? 0 : overview.height + 14)
                radius: 28
                antialiasing: true
                color: "#d91c132b"
                border.color: root.line

                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowOpacity: 0.38
                    shadowBlur: 0.8
                    shadowVerticalOffset: 6
                }

                ShaderEffectSource {
                    id: cardBackdrop
                    anchors.fill: parent
                    sourceItem: backdrop
                    sourceRect: Qt.rect(card.x, viewport.y + card.y - viewport.contentY, card.width, card.height)
                    textureSize: Qt.size(Math.ceil(card.width / 3), Math.ceil(card.height / 3))
                    visible: false
                }

                MultiEffect {
                    anchors.fill: parent
                    anchors.margins: 1
                    source: cardBackdrop
                    blurEnabled: true
                    blur: 0.8
                    autoPaddingEnabled: false
                    maskEnabled: true
                    maskSource: cardMask

                    Rectangle {
                        id: cardMask
                        anchors.fill: parent
                        radius: card.radius - 1
                        layer.enabled: true
                        visible: false
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: card.radius - 1
                        color: "#c91c132b"
                    }
                }

                SessionEdgeLight {
                    anchors.fill: parent
                    cornerRadius: card.radius
                }

                ColumnLayout {
                    id: form
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: root.compact ? 20 : 32
                    spacing: root.compact ? 9 : 14

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: root.compact ? 74 : 128
                        implicitHeight: implicitWidth
                        radius: width / 2
                        color: "#39284e"
                        border.color: root.line
                        visible: !osk.visible || root.height > 740

                        Label {
                            anchors.centerIn: parent
                            visible: avatar.status !== AnimatedImage.Ready && stillAvatar.status !== Image.Ready
                            text: root.loginName.charAt(0).toUpperCase()
                            color: root.accent
                            font.pixelSize: 28
                        }

                        Image {
                            anchors.centerIn: parent
                            width: 24
                            height: 24
                            source: "icons/user.svg"
                            visible: !root.loginName && avatar.status !== AnimatedImage.Ready && stillAvatar.status !== Image.Ready
                        }

                        Image {
                            id: stillAvatar
                            anchors.fill: avatar
                            source: avatar.status === AnimatedImage.Ready ? "" : avatar.source
                            fillMode: Image.PreserveAspectCrop
                            mipmap: true
                            smooth: true
                            asynchronous: true
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: avatarMask
                            }
                        }

                        AnimatedImage {
                            id: avatar
                            anchors.fill: parent
                            anchors.margins: 3
                            source: root.profilePhoto
                            fillMode: Image.PreserveAspectCrop
                            cache: false
                            smooth: true
                            mipmap: true
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: avatarMask
                            }
                        }

                        Rectangle {
                            id: avatarMask
                            anchors.fill: avatar
                            radius: width / 2
                            visible: false
                            layer.enabled: true
                        }
                    }

                    GreeterCombo {
                        id: accounts
                        Layout.fillWidth: true
                        model: userModel
                        textRole: "name"
                        currentIndex: userModel.lastIndex
                        visible: count > 1
                        onActivated: {
                            root.loginName = currentText
                            password.clear()
                            password.forceActiveFocus()
                        }
                        leadingIcon: "user"
                    }

                    Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        visible: !accounts.visible
                        text: root.loginName
                        color: root.fg
                        font.pixelSize: root.compact ? 27 : 32
                        font.weight: Font.DemiBold
                    }

                    RowLayout {
                        Image {
                            source: "icons/lock.svg"
                            Layout.preferredWidth: 15
                            Layout.preferredHeight: 15
                        }
                        Label { text: "Contraseña"; color: root.muted }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        TextField {
                            id: password
                            Layout.fillWidth: true
                            implicitHeight: root.compact ? 46 : 54
                            font.pixelSize: 17
                            focus: true
                            color: root.fg
                            echoMode: root.revealed ? TextInput.Normal : TextInput.Password
                            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                            enabled: !root.busy
                            onAccepted: root.login()
                            onTextEdited: root.message = ""
                            Keys.onEscapePressed: osk.visible = false
                            background: Rectangle {
                                radius: 10
                                color: "#171020"
                                border.color: password.activeFocus ? root.accent : root.line
                            }
                        }

                        GreeterButton {
                            symbol: root.revealed ? "eye-off" : "eye"
                            Accessible.name: root.revealed ? "Ocultar contraseña" : "Mostrar contraseña"
                            ToolTip.visible: hovered
                            ToolTip.text: Accessible.name
                            Layout.preferredWidth: password.implicitHeight
                            Layout.preferredHeight: password.implicitHeight
                            onClicked: {
                                root.revealed = !root.revealed
                                password.forceActiveFocus()
                            }
                        }
                    }

                    Label {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: root.message || (keyboard.capsLock ? "Bloq Mayús activado" : "")
                        color: root.accent
                        wrapMode: Text.Wrap
                    }

                    GreeterButton {
                        Layout.fillWidth: true
                        primary: true
                        Layout.preferredHeight: password.implicitHeight
                        font.pixelSize: 16
                        text: root.busy ? "Iniciando…" : "Iniciar sesión"
                        symbol: "arrow"
                        enabled: !root.busy && password.length > 0 && !!root.loginName && sessions.currentIndex >= 0
                        onClicked: root.login()
                    }

                    Label { text: "Sesión"; color: root.muted }

                    GreeterCombo {
                        id: sessions
                        Layout.fillWidth: true
                        model: sessionModel
                        textRole: "name"
                        currentIndex: root.preferredSession()
                        displayText: currentIndex >= 0 ? currentText : "Sin sesiones disponibles"
                        subtitle: root.sessionKind(currentIndex)
                        describe: function(index) { return root.sessionKind(index) }
                        leadingIcon: "desktop"
                        rowHeight: root.compact ? 55 : 62
                        Layout.preferredHeight: rowHeight
                        popupLimit: Math.min(340, root.height - 24)
                        Accessible.name: "Sesión de escritorio"
                        onActivated: password.forceActiveFocus()
                    }
                }
            }
        }
    }

    VirtualKeyboard {
        id: osk
        anchors.bottom: footer.top
        anchors.bottomMargin: 10
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(root.width - 2 * root.inset, 760)
        visible: false
        physicalLayout: layouts.currentText
        onInsertText: function(value) {
            if (root.busy) return
            password.remove(password.selectionStart, password.selectionEnd)
            password.insert(password.cursorPosition, value)
            root.message = ""
        }
        onErase: {
            if (root.busy) return
            if (password.selectedText)
                password.remove(password.selectionStart, password.selectionEnd)
            else if (password.cursorPosition > 0)
                password.remove(password.cursorPosition - 1, password.cursorPosition)
        }
        onVisibleChanged: {
            if (visible) {
                Qt.callLater(function() {
                    if (osk.visible)
                        viewport.contentY = Math.min(viewport.contentHeight - viewport.height, card.y)
                })
            } else {
                viewport.contentY = 0
            }
        }
        onSubmit: root.login()
    }

    Rectangle {
        id: footer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.inset
        height: controls.implicitHeight + 13
        color: "transparent"

        Rectangle { width: parent.width; height: 1; color: root.line }

        GridLayout {
            id: controls
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            columns: width >= 400 ? 6 : 2
            columnSpacing: 7
            rowSpacing: 6

            GreeterButton {
                text: controls.width >= 620 ? "Teclado virtual" : ""
                symbol: "keyboard"
                primary: osk.visible
                Accessible.name: "Teclado virtual"
                ToolTip.visible: hovered
                ToolTip.text: Accessible.name
                onClicked: {
                    osk.visible = !osk.visible
                    password.forceActiveFocus()
                }
            }

            GreeterCombo {
                id: layouts
                model: keyboard.layouts
                textRole: "longName"
                currentIndex: keyboard.currentLayout
                Accessible.name: "Idioma del teclado"
                Layout.fillWidth: controls.columns < 6
                Layout.preferredWidth: Math.min(182, controls.width * 0.36)
                Layout.minimumWidth: 0
                onActivated: {
                    keyboard.currentLayout = currentIndex
                    password.forceActiveFocus()
                }
            }

            Item { visible: controls.columns === 6; Layout.fillWidth: true }

            Repeater {
                model: [
                    { name: "Suspender", icon: "moon", enabled: sddm.canSuspend, action: function() { sddm.suspend() } },
                    { name: "Reiniciar", icon: "restart", enabled: sddm.canReboot, action: function() { sddm.reboot() } },
                    { name: "Apagar", icon: "power", enabled: sddm.canPowerOff, action: function() { sddm.powerOff() } }
                ]
                delegate: GreeterButton {
                    required property var modelData
                    visible: modelData.enabled
                    text: controls.width >= 620 ? modelData.name : ""
                    symbol: modelData.icon
                    Accessible.name: modelData.name
                    ToolTip.visible: hovered
                    ToolTip.text: modelData.name
                    onClicked: modelData.action()
                }
            }
        }
    }

    ParallelAnimation {
        running: true
        NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: 310; easing.type: Easing.OutCubic }
        NumberAnimation { target: overview; property: "opacity"; from: 0; to: 1; duration: 420; easing.type: Easing.OutCubic }
    }

    Component.onCompleted: password.forceActiveFocus()
}
