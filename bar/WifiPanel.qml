import QtQuick
import QtQuick.Layouts
import "../services"

ColumnLayout {
    spacing: 10

    id: panel

    property string pwdSsid: ""
    readonly property color wifiColor: System.netType === "offline" ? Theme.fgMute : Theme.accent

    onPwdSsidChanged: {
        if (pwdSsid !== "") Qt.callLater(function() {
            if (WifiPanelState.open && panel.pwdSsid !== "") pwdInput.forceActiveFocus()
        })
    }

    Connections {
        target: WifiPanelState
        function onOpenChanged() {
            if (!WifiPanelState.open) panel.pwdSsid = ""
        }
    }

    Timer {
        interval: 5000
        running: WifiPanelState.open
        repeat: true
        triggeredOnStart: true
        onTriggered: System.scanWifi()
    }

    // ── Cabecera ──────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            width: 40; height: 40; radius: 13
            color: Qt.rgba(panel.wifiColor.r, panel.wifiColor.g, panel.wifiColor.b, 0.14)
            border.width: 1
            border.color: Qt.rgba(panel.wifiColor.r, panel.wifiColor.g, panel.wifiColor.b, 0.28)

            Text {
                anchors.centerIn: parent
                text: System.netType === "ethernet" ? "󰈀"
                    : (System.netType === "wifi" ? "󰤨" : "󰤭")
                color: panel.wifiColor
                font.family: Theme.font
                font.pixelSize: 19
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            Text {
                text: System.netType === "ethernet" ? "Ethernet" : "Wi-Fi"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 14
                font.bold: true
            }
            Text {
                Layout.fillWidth: true
                text: System.netSsid
                color: Theme.fgMute
                font.family: Theme.font
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }

        // Interruptor de radio Wi-Fi
        Rectangle {
            property real jellyX: 1
            property real jellyY: 1
            id: wifiToggle
            visible: System.wifiAvailable
            width: 42; height: 22; radius: 11
            color: System.wifiEnabled ? Theme.accent : Theme.bgInput
            border.color: System.wifiEnabled ? Theme.accent : Theme.borderFocus
            border.width: 1

            transform: Scale {
                origin.x: wifiToggle.width / 2
                origin.y: wifiToggle.height / 2
                xScale: wifiToggle.jellyX
                yScale: wifiToggle.jellyY
            }

            Rectangle {
                width: 16; height: 16; radius: 8
                anchors.verticalCenter: parent.verticalCenter
                x: System.wifiEnabled ? (parent.width - width - 3) : 3
                color: System.wifiEnabled ? Theme.onAccent : Theme.fgMute
                Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
            }

            GummyMouseArea {
                id: wifiToggleMa
                anchors.fill: parent
                onClicked: System.toggleWifiPower()
            }
        }
    }

    // ── Lista de redes ────────────────────────────────
    RowLayout {
        visible: System.wifiAvailable && panel.pwdSsid === ""
        Layout.fillWidth: true
        spacing: 6

        Text {
            Layout.fillWidth: true
            text: System.wifiStatus !== "" ? System.wifiStatus : "Redes Wi-Fi"
            color: Theme.fgDim
            font.family: Theme.font
            font.pixelSize: 10
            font.bold: true
            elide: Text.ElideRight
        }

        Text {
            property real jellyX: 1
            property real jellyY: 1
            id: wifiScanIcon
            text: "󰑐"
            color: wifiScanMa.containsMouse ? Theme.accent : Theme.fgMute
            font.family: Theme.font
            font.pixelSize: 14

            transform: Scale {
                origin.x: wifiScanIcon.width / 2
                origin.y: wifiScanIcon.height / 2
                xScale: wifiScanIcon.jellyX
                yScale: wifiScanIcon.jellyY
            }

            GummyMouseArea {
                id: wifiScanMa
                anchors.fill: parent
                anchors.margins: -4
                onClicked: System.scanWifi()
            }
        }
    }

    Text {
        visible: System.wifiAvailable && panel.pwdSsid === "" && System.wifiList.length === 0
        Layout.fillWidth: true
        Layout.topMargin: 2
        wrapMode: Text.WordWrap
        text: !System.wifiEnabled
            ? "Wi-Fi apagado. Enciéndelo con el interruptor de arriba."
            : "Buscando redes disponibles..."
        color: Theme.fgMute
        font.family: Theme.font
        font.pixelSize: 10
    }

    Flickable {
        id: wifiScroll
        visible: System.wifiAvailable && panel.pwdSsid === "" && System.wifiList.length > 0
        Layout.fillWidth: true
        implicitHeight: Math.min(220, Math.max(40, wifiCol.implicitHeight + 2))
        contentWidth: width
        contentHeight: wifiCol.implicitHeight
        boundsBehavior: Flickable.DragAndOvershootBounds
        clip: true

        ColumnLayout {
            id: wifiCol
            width: wifiScroll.width
            spacing: 5

            Repeater {
                model: System.wifiList

                delegate: Rectangle {
                    id: netRow
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: Theme.radiusSm
                    color: (netHover.containsMouse || wifiBtnMouse.containsMouse)
                        ? Theme.bgCardHover
                        : (modelData.active ? Theme.bgSurface : "transparent")

                    MouseArea {
                        id: netHover
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                    }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 6 }
                        spacing: 6

                        Text {
                            text: modelData.active ? "󰤨" : (modelData.secure ? "󰌾" : "󰤨")
                            color: modelData.active || netHover.containsMouse || wifiBtnMouse.containsMouse ? Theme.accent : Theme.fgMute
                            font.family: Theme.font; font.pixelSize: 12
                        }
                        Text {
                            text: modelData.ssid
                            color: modelData.active ? Theme.fg : Theme.fgDim
                            font.family: Theme.font; font.pixelSize: 11
                            font.bold: modelData.active
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            visible: !System.wifiDemo && System.savedWifi[modelData.ssid] !== undefined
                            text: "󰌋"
                            color: Theme.accent
                            opacity: 0.75
                            font.family: Theme.font; font.pixelSize: 10
                        }

                        Rectangle {
                            property real jellyX: 1
                            property real jellyY: 1
                            id: wifiBtn
                            width: 26; height: 26; radius: 13
                            color: modelData.active
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)
                                : (wifiBtnMouse.containsMouse ? Theme.bgSurface : "transparent")
                            border.width: 1
                            border.color: modelData.active
                                ? Theme.accent
                                : (wifiBtnMouse.containsMouse ? Theme.fgMute : Theme.borderSep)

                            Behavior on color { ColorAnimation { duration: 160 } }
                            Behavior on border.color { ColorAnimation { duration: 160 } }

                            transform: Scale {
                                origin.x: wifiBtn.width / 2
                                origin.y: wifiBtn.height / 2
                                xScale: wifiBtn.jellyX
                                yScale: wifiBtn.jellyY
                            }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.active ? "󰄬" : (modelData.secure ? "󰌾" : "󰤨")
                                color: modelData.active || wifiBtnMouse.containsMouse ? Theme.accent : Theme.fgMute
                                font.family: Theme.font; font.pixelSize: 14
                                Behavior on color { ColorAnimation { duration: 160 } }
                            }

                            GummyMouseArea {
                                id: wifiBtnMouse
                                anchors.fill: parent
                                onClicked: {
                                    if (modelData.active) {
                                        System.disconnectWifi(modelData.ssid)
                                    } else if (!modelData.secure) {
                                        System.connectWifiWithPassword(modelData.ssid, "", true)
                                    } else {
                                        const saved = System.getWifiPassword(modelData.ssid)
                                        if (saved !== "") {
                                            System.connectWifiWithPassword(modelData.ssid, saved, true)
                                        } else {
                                            pwdInput.text = ""
                                            pwdModal.remember = true
                                            panel.pwdSsid = modelData.ssid
                                            pwdOpenAnim.restart()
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

    // ── Vista de contraseña ───────────────────────────
    Rectangle {
        id: pwdModal
        visible: System.wifiAvailable && panel.pwdSsid !== ""
        Layout.fillWidth: true
        Layout.preferredHeight: 242
        radius: Theme.radiusLg
        color: Theme.bgInput
        border.color: pwdModal.hasError ? Theme.rose : Theme.borderFocus
        border.width: pwdModal.hasError ? 2 : 1

        property bool showPass: false
        property bool hasError: false
        property bool busy: false
        property bool remember: true
        property real shakeX: 0
        property real scaleX: 1.0
        property real scaleY: 1.0

        transform: [
            Scale {
                origin.x: pwdModal.width / 2
                origin.y: pwdModal.height / 2
                xScale: pwdModal.scaleX
                yScale: pwdModal.scaleY
            },
            Translate { x: pwdModal.shakeX }
        ]

        Behavior on border.color { ColorAnimation { duration: 150 } }

        function submitPassword() {
            if (pwdModal.busy || panel.pwdSsid === "") return
            if (pwdInput.text.trim().length < 8) {
                pwdModal.hasError = true
                jellyErrorAnim.restart()
                pwdInput.forceActiveFocus()
                return
            }
            pwdModal.hasError = false
            pwdModal.busy = true
            System.connectWifiWithPassword(panel.pwdSsid, pwdInput.text, pwdModal.remember)
        }

        Connections {
            target: System
            function onWifiAuthResult(ok) {
                if (!WifiPanelState.open) return
                // La contraseña guardada falló: pedirla de nuevo.
                if (!ok && panel.pwdSsid === "" && System.lastWifiSsid !== "") {
                    pwdInput.text = ""
                    pwdModal.remember = true
                    panel.pwdSsid = System.lastWifiSsid
                    pwdOpenAnim.restart()
                    return
                }
                if (panel.pwdSsid === "") return
                pwdModal.busy = false
                if (ok) {
                    panel.pwdSsid = ""
                    pwdInput.text = ""
                    pwdModal.hasError = false
                } else {
                    pwdModal.hasError = true
                    pwdInput.text = ""
                    jellyErrorAnim.restart()
                    pwdInput.forceActiveFocus()
                }
            }
        }

        // Apertura elástica
        ParallelAnimation {
            id: pwdOpenAnim
            ScriptAction { script: { pwdModal.hasError = false; pwdModal.busy = false; pwdModal.showPass = false; pwdModal.remember = true } }
            NumberAnimation { target: pwdModal; property: "scaleX"; from: 0.84; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.45 }
            NumberAnimation { target: pwdModal; property: "scaleY"; from: 0.84; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.45 }
        }

        // Salto y deformación de gelatina cuando falla la contraseña
        ParallelAnimation {
            id: jellyErrorAnim
            SequentialAnimation {
                NumberAnimation { target: pwdModal; property: "shakeX"; to: -10; duration: 45 }
                NumberAnimation { target: pwdModal; property: "shakeX"; to: 10;  duration: 55 }
                NumberAnimation { target: pwdModal; property: "shakeX"; to: -8;  duration: 55 }
                NumberAnimation { target: pwdModal; property: "shakeX"; to: 8;   duration: 55 }
                NumberAnimation { target: pwdModal; property: "shakeX"; to: -4;  duration: 50 }
                NumberAnimation { target: pwdModal; property: "shakeX"; to: 0;   duration: 60 }
            }
            SequentialAnimation {
                ParallelAnimation {
                    NumberAnimation { target: pwdModal; property: "scaleX"; to: 1.12; duration: 80 }
                    NumberAnimation { target: pwdModal; property: "scaleY"; to: 0.86; duration: 80 }
                }
                ParallelAnimation {
                    NumberAnimation { target: pwdModal; property: "scaleX"; to: 0.92; duration: 95 }
                    NumberAnimation { target: pwdModal; property: "scaleY"; to: 1.10; duration: 95 }
                }
                ParallelAnimation {
                    NumberAnimation { target: pwdModal; property: "scaleX"; to: 1.0; duration: 320; easing.type: Easing.OutElastic }
                    NumberAnimation { target: pwdModal; property: "scaleY"; to: 1.0; duration: 320; easing.type: Easing.OutElastic }
                }
            }
        }

        ColumnLayout {
            anchors { fill: parent; margins: 12 }
            spacing: 6

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: pwdModal.hasError ? "󰌿" : "󰌾"
                font.family: Theme.font
                font.pixelSize: 26
                color: pwdModal.hasError ? Theme.rose : Theme.fg
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: pwdModal.busy ? "Conectando..."
                    : (pwdModal.hasError ? "Contraseña incorrecta" : "Contraseña de la red")
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true
                color: pwdModal.hasError ? Theme.rose : Theme.fg
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                text: panel.pwdSsid
                font.family: Theme.font
                font.pixelSize: 10
                color: Theme.fgMute
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
            }

            // Caja de contraseña + botón del ojito
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 34
                radius: Theme.radiusSm
                color: Theme.bgCard
                border.color: pwdModal.hasError
                    ? Theme.rose
                    : (pwdInput.activeFocus ? Theme.accent : Theme.borderSep)
                border.width: pwdModal.hasError ? 1.5 : 1

                RowLayout {
                    anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                    spacing: 6

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        TextInput {
                            id: pwdInput
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            color: pwdModal.hasError ? Theme.rose : Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 12
                            echoMode: pwdModal.showPass ? TextInput.Normal : TextInput.Password
                            clip: true
                            enabled: !pwdModal.busy
                            onTextEdited: if (pwdModal.hasError) pwdModal.hasError = false
                            Keys.onEscapePressed: panel.pwdSsid = ""
                            onAccepted: pwdModal.submitPassword()
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: pwdModal.hasError ? "Intenta de nuevo..." : "Password"
                            color: pwdModal.hasError ? Theme.rose : Theme.fgSubtle
                            font.family: Theme.font
                            font.pixelSize: 11
                            visible: pwdInput.text === "" && !pwdInput.activeFocus
                        }
                    }

                    Text {
                        property real jellyX: 1
                        property real jellyY: 1
                        id: pwdEye
                        text: pwdModal.showPass ? "󰈈" : "󰈉"
                        font.family: Theme.font
                        font.pixelSize: 15
                        color: pwdModal.showPass ? Theme.accent : Theme.fgMute

                        transform: Scale {
                            origin.x: pwdEye.width / 2
                            origin.y: pwdEye.height / 2
                            xScale: pwdEye.jellyX
                            yScale: pwdEye.jellyY
                        }

                        GummyMouseArea {
                            id: pwdEyeMa
                            anchors.fill: parent
                            anchors.margins: -4
                            onClicked: {
                                pwdModal.showPass = !pwdModal.showPass
                                pwdInput.forceActiveFocus()
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 7

                Rectangle {
                    property real jellyX: 1
                    property real jellyY: 1
                    id: rememberBox
                    width: 15; height: 15; radius: 4
                    color: pwdModal.remember ? Theme.accent : "transparent"
                    border.width: 1.5
                    border.color: Theme.borderFocus
                    Behavior on color { ColorAnimation { duration: 150 } }

                    transform: Scale {
                        origin.x: rememberBox.width / 2
                        origin.y: rememberBox.height / 2
                        xScale: rememberBox.jellyX
                        yScale: rememberBox.jellyY
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: pwdModal.remember
                        text: "󰄬"
                        color: Theme.onAccent
                        font.family: Theme.font; font.pixelSize: 9
                    }
                    GummyMouseArea {
                        id: rememberMa
                        anchors.fill: parent
                        onClicked: pwdModal.remember = !pwdModal.remember
                    }
                }
                Text {
                    property real jellyX: 1
                    property real jellyY: 1
                    id: rememberLabel
                    text: "Recordar contraseña"
                    color: Theme.fgDim
                    font.family: Theme.font; font.pixelSize: 10
                    Layout.fillWidth: true

                    transform: Scale {
                        origin.x: rememberLabel.width / 2
                        origin.y: rememberLabel.height / 2
                        xScale: rememberLabel.jellyX
                        yScale: rememberLabel.jellyY
                    }

                    GummyMouseArea {
                        id: rememberLabelMa
                        anchors.fill: parent
                        intensity: 0.6
                        onClicked: pwdModal.remember = !pwdModal.remember
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    property real jellyX: 1
                    property real jellyY: 1
                    id: pwdCancel
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: 15
                    color: Theme.bgSurface

                    transform: Scale {
                        origin.x: pwdCancel.width / 2
                        origin.y: pwdCancel.height / 2
                        xScale: pwdCancel.jellyX
                        yScale: pwdCancel.jellyY
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "Cancelar"
                        color: Theme.fgDim
                        font.family: Theme.font; font.pixelSize: 11
                    }
                    GummyMouseArea {
                        id: pwdCancelMa
                        anchors.fill: parent
                        onClicked: {
                            pwdModal.busy = false
                            pwdModal.hasError = false
                            panel.pwdSsid = ""
                        }
                    }
                }

                Rectangle {
                    property real jellyX: 1
                    property real jellyY: 1
                    id: pwdConnect
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: 15
                    color: pwdModal.hasError ? Theme.rose : Theme.accent
                    opacity: pwdModal.busy ? 0.6 : 1.0
                    Behavior on color { ColorAnimation { duration: 150 } }

                    transform: Scale {
                        origin.x: pwdConnect.width / 2
                        origin.y: pwdConnect.height / 2
                        xScale: pwdConnect.jellyX
                        yScale: pwdConnect.jellyY
                    }

                    Text {
                        anchors.centerIn: parent
                        text: pwdModal.busy ? "..." : "Conectar"
                        color: Theme.onAccent
                        font.family: Theme.font; font.pixelSize: 11; font.bold: true
                    }
                    GummyMouseArea {
                        id: pwdConnectMa
                        anchors.fill: parent
                        enabled: !pwdModal.busy
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: pwdModal.submitPassword()
                    }
                }
            }
        }
    }
}
