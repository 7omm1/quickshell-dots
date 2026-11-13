import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "../services"

Scope {
    id: root
    property bool isOpen: RightSidebarState.visible

    Variants {
        model: UIState.realScreens
        PanelWindow {
            id: panelWin
            required property var modelData
            screen: modelData
            visible: false
            color: "transparent"
            WlrLayershell.namespace: "qs-rightsidebar"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors.top: true; anchors.bottom: true; anchors.left: true; anchors.right: true

            Timer {
                id: closeTimer
                interval: 350
                onTriggered: { if (!root.isOpen) panelWin.visible = false }
            }

            Connections {
                target: root
                function onIsOpenChanged() {
                    if (root.isOpen) {
                        panelWin.visible = true
                        closeTimer.stop()
                    } else {
                        closeTimer.restart()
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: RightSidebarState.hide()
                z: -1
            }

            Item {
                id: panel

                readonly property real cr: 22
                readonly property real rightGap: 10
                readonly property real baseW: 410
                readonly property real fullH: Math.min(parent.height - Theme.barH - 20, scroll.contentHeight + 4)

                property real progress: 0

                SequentialAnimation {
                    id: openAnim
                    NumberAnimation { target: panel; property: "progress"; to: 1.06; duration: 260; easing.type: Easing.OutCubic }
                    NumberAnimation { target: panel; property: "progress"; to: 1.0;  duration: 180; easing.type: Easing.InOutQuad }
                }

                NumberAnimation {
                    id: closeAnim
                    target: panel; property: "progress"
                    to: 0; duration: 240; easing.type: Easing.InCubic
                }

                Connections {
                    target: root
                    function onIsOpenChanged() {
                        if (root.isOpen) { closeAnim.stop(); openAnim.restart() }
                        else {
                            openAnim.stop(); closeAnim.restart()
                            // El selector vive dentro del panel: al ocultarse, se cierra
                            UIState.recordDialog = false
                        }
                    }
                }

                x: parent.width - width - rightGap
                y: 0
                width: baseW * (0.55 + 0.45 * progress)
                height: fullH * progress
                HoverHandler {
                    onHoveredChanged: RightSidebarState.panelHover = hovered
                }

                ConcaveCorner {
                    x: -r; y: 0
                    r: Math.min(panel.cr * panel.progress, panel.height)
                    color: Theme.bgShell
                }

                Item {
                    id: body
                    anchors.fill: parent
                    clip: true

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.bgShell
                        topLeftRadius: 0
                        topRightRadius: 0
                        bottomLeftRadius: panel.cr * panel.progress
                        bottomRightRadius: panel.cr * panel.progress
                    }

                    Item {
                        anchors.fill: parent
                        opacity: Math.max(0, Math.min(1, (panel.progress - 0.3) / 0.7))

                        Flickable {
                            id: scroll
                            anchors.top: parent.top
                            anchors.right: parent.right
                            width: panel.baseW
                            height: panel.fullH
                            contentWidth: width
                            contentHeight: col.implicitHeight + 24
                            boundsBehavior: Flickable.StopAtBounds
                            clip: true

                            ColumnLayout {
                                id: col
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.margins: 20
                                anchors.topMargin: 16
                                spacing: 14

                                ProfileCard { Layout.fillWidth: true }

                                // ── Anillos (CPU / GPU / RAM) ──
                                Item {
                                    Layout.fillWidth: true
                                    implicitHeight: 82
                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 20
                                        ResourceRing { value: System.cpu; ringColor: Theme.accent; label: "CPU"; implicitWidth: 76; implicitHeight: 76 }
                                        ResourceRing { value: System.gpu; ringColor: Theme.foam;   label: "GPU"; implicitWidth: 76; implicitHeight: 76 }
                                        ResourceRing { value: System.ram; ringColor: Theme.iris;   label: "RAM"; implicitWidth: 76; implicitHeight: 76 }
                                    }
                                }

                                // ── Panel dividido (Riel vertical con gomita + Vistas) ──
                                Rectangle {
                                    id: splitBox
                                    property int tabIdx: 0
                                    readonly property var tabs: [
                                        { key: "audio", icon: "󰕾", c: Theme.iris },
                                        { key: "ctrl",  icon: "󰒓", c: Theme.gold }
                                    ]
                                    readonly property string tab: tabs[tabIdx].key

                                    function selectTab(idx) {
                                        const next = Math.max(0, Math.min(tabs.length - 1, idx))
                                        if (next === tabIdx) return
                                        tabIdx = next
                                        contentAnim.restart()
                                    }

                                    Layout.fillWidth: true
                                    implicitHeight: 250
                                    radius: Theme.radiusXl
                                    color: Theme.bgCard
                                    border.color: Theme.borderCard
                                    border.width: 1
                                    clip: true

                                    RowLayout {
                                        anchors.fill: parent
                                        spacing: 0

                                        // Riel izquierdo con gomita elástica y soporte de rueda del ratón
                                        Rectangle {
                                            Layout.preferredWidth: 54
                                            Layout.fillHeight: true
                                            radius: Theme.radiusXl
                                            color: Theme.bgInput
                                            border.color: Theme.borderSep
                                            border.width: 1

                                            WheelHandler {
                                                onWheel: (event) => {
                                                    if (event.angleDelta.y < 0) splitBox.selectTab(splitBox.tabIdx + 1)
                                                    else if (event.angleDelta.y > 0) splitBox.selectTab(splitBox.tabIdx - 1)
                                                }
                                            }

                                            Rectangle {
                                                width: 38; height: 38; radius: 19
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                y: 16 + splitBox.tabIdx * 50
                                                color: Qt.rgba(splitBox.tabs[splitBox.tabIdx].c.r,
                                                               splitBox.tabs[splitBox.tabIdx].c.g,
                                                               splitBox.tabs[splitBox.tabIdx].c.b, 0.22)
                                                border.width: 1.5
                                                border.color: splitBox.tabs[splitBox.tabIdx].c

                                                Behavior on y {
                                                    NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.45 }
                                                }
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                                Behavior on border.color { ColorAnimation { duration: 180 } }
                                            }

                                            Column {
                                                anchors { top: parent.top; topMargin: 16; horizontalCenter: parent.horizontalCenter }
                                                spacing: 12

                                                Repeater {
                                                    model: splitBox.tabs
                                                    delegate: Item {
                                                        required property var modelData
                                                        required property int index
                                                        readonly property bool active: splitBox.tabIdx === index
                                                        width: 38; height: 38

                                                        scale: active ? 1.14 : (tabMouse.containsMouse ? 1.06 : 1.0)
                                                        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: modelData.icon
                                                            font.family: Theme.font
                                                            font.pixelSize: 18
                                                            color: active ? modelData.c : Theme.fgMute
                                                        }
                                                        MouseArea {
                                                            id: tabMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: splitBox.selectTab(index)
                                                            onEntered: splitBox.selectTab(index)
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Área derecha
                                        Item {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            clip: true

                                            WheelHandler {
                                                // Con el selector de grabación abierto no cambiamos de
                                                // pestaña con la rueda: la rueda recorre la lista.
                                                enabled: (splitBox.tab === "audio" || splitBox.tab === "ctrl")
                                                         && !UIState.recordDialog
                                                onWheel: (event) => {
                                                    if (event.angleDelta.y < 0) splitBox.selectTab(splitBox.tabIdx + 1)
                                                    else if (event.angleDelta.y > 0) splitBox.selectTab(splitBox.tabIdx - 1)
                                                }
                                            }

                                            Item {
                                                id: tabViewport
                                                anchors.fill: parent
                                                property real slideY: 0
                                                transform: Translate { y: tabViewport.slideY }

                                                SequentialAnimation {
                                                    id: contentAnim
                                                    PropertyAction { target: tabViewport; property: "opacity"; value: 0.15 }
                                                    PropertyAction { target: tabViewport; property: "slideY"; value: 16 }
                                                    ParallelAnimation {
                                                        NumberAnimation { target: tabViewport; property: "opacity"; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
                                                        NumberAnimation { target: tabViewport; property: "slideY"; to: 0; duration: 290; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                                                    }
                                                }

                                                // 1. Vista Audio + Brillo
                                                ColumnLayout {
                                                    anchors { fill: parent; margins: 12 }
                                                    visible: splitBox.tab === "audio"
                                                    spacing: 14
                                                    Text { text: "Brillo"; color: Theme.fgDim; font.family: Theme.font; font.pixelSize: 11; font.bold: true }
                                                    BrightnessSlider { Layout.fillWidth: true }
                                                    Item { Layout.fillHeight: true }
                                                }

                                                // 2. Vista Controles rápidos
                                                GridLayout {
                                                    anchors { fill: parent; margins: 12 }
                                                    visible: splitBox.tab === "ctrl"
                                                    columns: 2
                                                    columnSpacing: 8
                                                    rowSpacing: 8

                                                    TBtn { Layout.fillWidth: true; icon: "󰖔"; lbl: "Noche";    on: UIState.nightLight; onT: UIState.toggleNightLight() }
                                                    TBtn { Layout.fillWidth: true; icon: "󰝟"; lbl: "Silencio"; on: System.muted;     hot: true; onT: System.toggleMute() }
                                                    TBtn { Layout.fillWidth: true; icon: "󰹑"; lbl: "Captura";  onT: { RightSidebarState.hide(); root.run("sleep 0.3 && grim -g \"$(slurp)\" - | swappy -f -") } }
                                                    TBtn {
                                                        id: recBtn
                                                        Layout.fillWidth: true
                                                        icon: UIState.recording ? "󰑋" : "󰑊"
                                                        lbl: UIState.recording ? "Detener" : "Grabar"
                                                        on: UIState.recording; hot: true
                                                        onT: UIState.toggleRecording()
                                                    }
                                                    TBtn { Layout.fillWidth: true; icon: "󰤄"; lbl: "Suspend";  onT: { RightSidebarState.hide(); root.run("systemctl suspend") } }
                                                    TBtn { Layout.fillWidth: true; icon: "󰑓"; lbl: "Recargar"; onT: Quickshell.reload(false) }
                                                }
                                            }
                                        }
                                    }
                                }
                                // ── Selector de grabación: se despliega bajo el botón "Grabar" ──
                                Rectangle {
                                    id: recCard
                                    Layout.fillWidth: true

                                    property real openF: UIState.recordDialog ? 1.0 : 0.0
                                    Behavior on openF { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                                    visible: openF > 0.01
                                    implicitHeight: Math.round((recCol.implicitHeight + 24) * openF)
                                    radius: Theme.radiusXl
                                    color: Theme.bgCard
                                    border.color: Theme.borderFocus
                                    border.width: 1
                                    clip: true

                                    // ═══ Ventanas del compositor (incluye otros workspaces) ═══
                                    property var recWins: []

                                    Timer {
                                        interval: 2000
                                        running: UIState.recordDialog
                                        repeat: true
                                        triggeredOnStart: true
                                        onTriggered: winsFetch.running = true
                                    }

                                    Process {
                                        id: winsFetch
                                        command: ["bash", "-c", "hyprctl -j clients 2>/dev/null"]
                                        stdout: StdioCollector {
                                            onStreamFinished: {
                                                try {
                                                    const arr = JSON.parse(this.text || "[]")
                                                    const res = []
                                                    for (let i = 0; i < arr.length; i++) {
                                                        const m = arr[i]
                                                        if (m.mapped === false) continue
                                                        const cls = (m.class || m.initialClass || "").trim()
                                                        if (cls === "") continue
                                                        const ttl = (m.title || "").trim()
                                                        res.push({
                                                            addr: m.address || "",
                                                            ws: (m.workspace && m.workspace.name)
                                                                ? m.workspace.name
                                                                : ((m.workspace && m.workspace.id !== undefined) ? String(m.workspace.id) : "?"),
                                                            cls: cls,
                                                            title: ttl !== "" ? ttl : (m.initialTitle || cls)
                                                        })
                                                    }
                                                    res.sort(function(a, b) {
                                                        if (a.ws !== b.ws) return a.ws < b.ws ? -1 : 1
                                                        return a.title.toLowerCase() < b.title.toLowerCase() ? -1 : 1
                                                    })
                                                    recCard.recWins = res
                                                } catch (e) {
                                                    // si hyprctl no respondió, conservamos la lista previa
                                                }
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        id: recCol
                                        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 }
                                        spacing: 10

                                        // Cabecera
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text {
                                                Layout.fillWidth: true
                                                text: "Elige qué grabar"
                                                color: Theme.fg
                                                font.family: Theme.font
                                                font.pixelSize: 12
                                                font.bold: true
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                text: "󰅖"
                                                color: recCloseMa.containsMouse ? Theme.rose : Theme.fgMute
                                                font.family: Theme.font
                                                font.pixelSize: 14

                                                MouseArea {
                                                    id: recCloseMa
                                                    anchors.fill: parent
                                                    anchors.margins: -8
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: UIState.recordDialog = false
                                                }
                                            }
                                        }

                                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.borderSep }

                                        // ── Pantalla completa / Región ──
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 8

                                            Repeater {
                                                model: [
                                                    { ico: "󰍹", lbl: "Pantalla completa", act: "screen" },
                                                    { ico: "󰆿", lbl: "Región",            act: "region" }
                                                ]
                                                Rectangle {
                                                    required property var modelData
                                                    id: recTile
                                                    Layout.fillWidth: true
                                                    implicitHeight: 54
                                                    radius: Theme.radiusMd
                                                    color: tileMa.containsMouse ? Theme.bgCardHover : Theme.bgInput
                                                    Behavior on color { ColorAnimation { duration: 150 } }
                                                    border.color: tileMa.containsMouse ? Theme.borderFocus : Theme.borderCard
                                                    border.width: 1

                                                    ColumnLayout {
                                                        anchors.centerIn: parent
                                                        spacing: 2
                                                        Text {
                                                            text: recTile.modelData.ico
                                                            color: Theme.accent
                                                            font.family: Theme.font
                                                            font.pixelSize: 15
                                                            Layout.alignment: Qt.AlignHCenter
                                                        }
                                                        Text {
                                                            text: recTile.modelData.lbl
                                                            color: Theme.fg
                                                            font.family: Theme.font
                                                            font.pixelSize: 9
                                                            font.bold: true
                                                            Layout.alignment: Qt.AlignHCenter
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: tileMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: UIState.startRecording(recTile.modelData.act)
                                                    }
                                                }
                                            }
                                        }

                                        // ── Ventanas ──
                                        Text {
                                            text: recCard.recWins.length + " ventanas · grabación en segundo plano"
                                            color: Theme.fgMute
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                        }

                                        Text {
                                            visible: recCard.recWins.length === 0
                                            text: "No hay ventanas abiertas para grabar"
                                            color: Theme.fgMute
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                            horizontalAlignment: Text.AlignHCenter
                                            Layout.fillWidth: true
                                        }

                                        ListView {
                                            id: winList
                                            visible: recCard.recWins.length > 0
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: Math.min(contentHeight, 220)
                                            clip: true
                                            interactive: true
                                            boundsBehavior: Flickable.StopAtBounds
                                            spacing: 4

                                            model: recCard.recWins

                                            delegate: Rectangle {
                                                id: winRow
                                                required property var modelData
                                                required property int index

                                                readonly property bool isActive: {
                                                    const a = String(Hyprland.activeToplevel?.address || "").toLowerCase()
                                                    const b = String(modelData.addr || "").replace(/^0x/i, "").toLowerCase()
                                                    return a !== "" && a === b
                                                }

                                                width: winList.width
                                                height: 36
                                                radius: Theme.radiusSm
                                                color: winRowMa.containsMouse ? Theme.bgCardHover : Theme.bgInput
                                                Behavior on color { ColorAnimation { duration: 150 } }
                                                border.color: (isActive && !winRowMa.containsMouse) ? Theme.borderFocus : Theme.borderCard
                                                border.width: 1

                                                RowLayout {
                                                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                                    spacing: 10

                                                    Rectangle {
                                                        implicitWidth: 26
                                                        implicitHeight: 22
                                                        radius: 6
                                                        color: winRow.isActive ? Theme.accent : Theme.bgSurface
                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: "W" + winRow.modelData.ws
                                                            color: winRow.isActive ? "#0a0a0f" : Theme.fgMute
                                                            font.family: Theme.font
                                                            font.pixelSize: 9
                                                            font.bold: true
                                                        }
                                                    }

                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 1
                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: winRow.modelData.title
                                                            color: Theme.fg
                                                            font.family: Theme.font
                                                            font.pixelSize: 10
                                                            font.bold: true
                                                            elide: Text.ElideRight
                                                        }
                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: winRow.modelData.cls
                                                            color: Theme.fgMute
                                                            font.family: Theme.font
                                                            font.pixelSize: 9
                                                            elide: Text.ElideRight
                                                        }
                                                    }

                                                    Text {
                                                        visible: winRow.isActive
                                                        text: "●"
                                                        color: Theme.accent
                                                        font.family: Theme.font
                                                        font.pixelSize: 9
                                                    }
                                                }

                                                MouseArea {
                                                    id: winRowMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: UIState.startRecordingWindow(winRow.modelData.addr)
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: "La ventana se graba en segundo plano, aunque esté en otro workspace. No se enfoca ni se mueve."
                                            color: Theme.fgMute
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            opacity: 0.75
                                            wrapMode: Text.WordWrap
                                        }
                                    }
                                }

                                Item { implicitHeight: 4 }
                            }
                        }
                    }
                }
            }
        }
    }

    function run(cmd) {
        Quickshell.execDetached(["bash", "-c", cmd])
    }
}
