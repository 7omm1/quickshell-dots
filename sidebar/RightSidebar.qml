import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import QtCore
import QtQuick
import QtQuick.Layouts
import "../services"

Scope {
    id: root
    property bool isOpen: RightSidebarState.visible
    property bool sessionOpen: false

    readonly property string castHelper: Quickshell.shellDir + "/scripts/cast-helper.sh"

    Settings {
        id: castSettings
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/quickshell-cast.ini"
        property bool audioOnTv: true
        property bool prefer60Fps: true
    }

    Process {
        id: castLauncher
        command: ["bash", root.castHelper, "start",
            castSettings.prefer60Fps ? "60" : "30", castSettings.audioOnTv ? "tv" : "local"]
        stdout: StdioCollector { id: castOutput }

        onExited: function(code) {
            if (code !== 0) {
                Quickshell.execDetached(["notify-send", "Transmitir",
                    castOutput.text.trim() || "No se pudo abrir el selector."])
            }
        }
    }

    Component {
        id: projectionPanel
        ProjectionPanel {}
    }

    Component {
        id: castPanel

        ColumnLayout {
            id: castPanelContent
            spacing: 6
            property bool settingsOpen: false

            RowLayout {
                MiniBtn {
                    Layout.fillWidth: true
                    icon: "󰑮"
                    label: "Transmitir"
                    enabled: !castLauncher.running
                    onAct: {
                        RightSidebarState.hide()
                        castLauncher.running = true
                    }
                }
                MiniBtn {
                    icon: "󰒓"
                    label: "Ajustes"
                    active: castPanelContent.settingsOpen
                    onAct: castPanelContent.settingsOpen = !castPanelContent.settingsOpen
                }
            }
            ColumnLayout {
                visible: castPanelContent.settingsOpen
                Layout.fillWidth: true
                spacing: 6

                MiniBtn {
                    Layout.fillWidth: true
                    icon: "󰕾"
                    label: castSettings.audioOnTv ? "Sonido en la TV" : "Sonido en el equipo"
                    active: castSettings.audioOnTv
                    onAct: {
                        castSettings.audioOnTv = !castSettings.audioOnTv
                        Quickshell.execDetached(["bash", root.castHelper, "audio",
                            castSettings.audioOnTv ? "tv" : "local"])
                    }
                }
                MiniBtn {
                    Layout.fillWidth: true
                    icon: "󰓅"
                    label: castSettings.prefer60Fps ? "Preferir 60 FPS" : "Compatibilidad · 30 FPS"
                    active: castSettings.prefer60Fps
                    onAct: castSettings.prefer60Fps = !castSettings.prefer60Fps
                }
                Text {
                    Layout.fillWidth: true
                    text: "Para aplicar la fluidez, detén la transmisión y vuelve a abrir el selector."
                    color: Theme.fgMute
                    font.family: Theme.font
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }
                MiniBtn {
                    Layout.fillWidth: true
                    icon: "󰓛"
                    label: "Detener transmisión"
                    ink: Theme.rose
                    onAct: Quickshell.execDetached(["bash", root.castHelper, "stop"])
                }
            }
        }
    }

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
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            // Ventana ajustada al panel para no bloquear barra ni otros paneles.
            anchors.top: true; anchors.right: true
            margins.top: 60
            margins.right: 10
            implicitWidth: Math.ceil(panel.baseW * 1.04) + panel.cr
            // Altura fija: evita redimensionar la superficie en cada frame de
            // las animaciones y al abrir/cerrar los desplegables internos.
            implicitHeight: panelWin.modelData.height - Theme.barH - 20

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

            // Cerrar con ESC.
            Shortcut {
                sequence: "Escape"
                onActivated: RightSidebarState.hide()
            }

            // Clic en la zona transparente bajo el panel = cerrar módulos.
            MouseArea {
                x: 0
                y: panel.height
                width: parent.width
                height: Math.max(0, parent.height - panel.height)
                onClicked: UIState.closeAll()
            }

            Item {
                id: panel

                readonly property real cr: 22
                readonly property real rightGap: 10
                readonly property real baseW: 372
                readonly property real fullH: Math.min(panelWin.modelData.height - Theme.barH - 20, scroll.contentHeight + 4)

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
                        if (root.isOpen) {
                            closeAnim.stop(); openAnim.restart()
                            Qt.callLater(function() { panel.forceActiveFocus() })
                        } else {
                            openAnim.stop(); closeAnim.restart()
                            // Los desplegables viven dentro del panel: al ocultarse se cierran
                            UIState.recordDialog = false
                            UIState.captureDialog = false
                            UIState.toolDialog = ""
                            root.sessionOpen = false
                        }
                    }
                }

                x: parent.width - width
                y: 0
                width: baseW * (0.55 + 0.45 * progress)
                height: fullH * progress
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
                                anchors.margins: 16
                                anchors.topMargin: 12
                                anchors.bottomMargin: 10
                                spacing: 10

                                // ── Cabecera de perfil (avatar GIF + anillo giratorio) ──
                                ProfileCard { Layout.fillWidth: true }

                                // ── Anillos: CPU / RAM / GPU / DISCO ──
                                Item {
                                    Layout.fillWidth: true
                                    implicitHeight: 62
                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 10
                                        ResourceRing { value: System.cpu;  ringColor: Theme.foam;   label: "CPU";    implicitWidth: 60; implicitHeight: 60 }
                                        ResourceRing { value: System.ram;  ringColor: Theme.accent; label: "RAM";   implicitWidth: 60; implicitHeight: 60 }
                                        ResourceRing { value: System.gpu;  ringColor: Theme.rose;   label: "GPU";    implicitWidth: 60; implicitHeight: 60 }
                                        ResourceRing { value: System.disk; ringColor: Theme.gold;   label: "DISCO";  implicitWidth: 60; implicitHeight: 60 }
                                    }
                                }

                                // ── Brillo: cápsula gorda arrastrable ──
                                BrightnessCapsule { Layout.fillWidth: true }

                                // ── Modos rápidos: botones cuadrados ──
                                SidebarGroup {
                                    spacing: 8
                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 3
                                        columnSpacing: 8
                                        rowSpacing: 8

                                        SquareBtn {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 68
                                            icon: "󰂛"; label: "No molestar"; ink: Theme.accent
                                            active: UIState.dnd
                                            onAct: UIState.toggleDnd()
                                        }
                                        SquareBtn {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 68
                                            icon: "󰖔"; label: "Noche"; ink: Theme.gold
                                            active: UIState.nightLight
                                            onAct: UIState.toggleNightLight()
                                        }
                                        SquareBtn {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 68
                                            icon: "󰜉"; label: "Reiniciar QS"; ink: Theme.foam
                                            onAct: Quickshell.reload(true)
                                        }
                                    }
                                }

                                // ── Herramientas: rejilla 2x2. El módulo se
                                //    despliega justo debajo de la fila del botón
                                //    pulsado, empujando el resto de botones hacia
                                //    abajo (Impresoras/Accesibilidad → fila 2,
                                //    Proyección/Transmitir → fila 3). ──
                                SidebarGroup {
                                    id: toolsGroup
                                    spacing: 10

                                    readonly property bool topOpen:
                                        UIState.toolDialog === "printers"
                                        || UIState.toolDialog === "accessibility"
                                    readonly property bool bottomOpen:
                                        UIState.toolDialog === "projection"
                                        || UIState.toolDialog === "cast"

                                    // Fila 1
                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 2
                                        columnSpacing: 8
                                        rowSpacing: 8

                                        SquareBtn {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 68
                                            icon: "󰐪"; label: "Impresoras"; ink: Theme.foam
                                            active: UIState.toolDialog === "printers"
                                            onAct: UIState.toggleTool("printers")
                                        }
                                        SquareBtn {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 68
                                            icon: "󰮫"; label: "Accesibilidad"; ink: Theme.accent
                                            active: UIState.toolDialog === "accessibility"
                                            onAct: UIState.toggleTool("accessibility")
                                        }
                                    }

                                    // Módulo de la fila 1 (debajo de Impresoras/Accesibilidad)
                                    Rectangle {
                                        id: topToolBox
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: slotH
                                        visible: slotH > 0.5
                                        clip: true

                                        // Altura objetivo animada. Conservamos la
                                        // última altura conocida para que al cambiar
                                        // entre Impresoras y Accesibilidad no se
                                        // colapse y vuelva a crecer.
                                        property bool open: toolsGroup.topOpen
                                        property real slotH: 0
                                        property real lastInnerH: 0
                                        readonly property real innerH: topToolLoader.item
                                            ? topToolLoader.item.implicitHeight + 20 : 0
                                        onInnerHChanged: if (innerH > 1) lastInnerH = innerH
                                        onLastInnerHChanged: {
                                            if (!open) return
                                            if (Math.abs(slotH - lastInnerH) < 2) return
                                            topHeightClose.stop()
                                            topHeightOpen.restart()
                                        }

                                        // Mantiene la última fuente para que el
                                        // contenido siga visible mientras se cierra.
                                        property string liveSource: ""
                                        readonly property string wantedSource:
                                            UIState.toolDialog === "printers" ? "PrintersPanel.qml"
                                            : (UIState.toolDialog === "accessibility"
                                                ? "AccessibilityPanel.qml" : "")
                                        onWantedSourceChanged: if (wantedSource !== "") liveSource = wantedSource

                                        // Efecto goma: se aplasta un poco y rebota
                                        // al abrir o al cambiar de módulo.
                                        property real popScale: 1
                                        scale: popScale
                                        transformOrigin: Item.Center

                                        onOpenChanged: {
                                            if (open) {
                                                topCloseAnim.stop()
                                                topHeightClose.stop()
                                                topPopAnim.restart()
                                                topHeightOpen.restart()
                                            } else {
                                                topPopAnim.stop()
                                                topHeightOpen.stop()
                                                topCloseAnim.restart()
                                                topHeightClose.restart()
                                            }
                                        }
                                        onLiveSourceChanged: {
                                            if (open) {
                                                topCloseAnim.stop()
                                                topPopAnim.restart()
                                            }
                                        }

                                        SequentialAnimation {
                                            id: topPopAnim
                                            NumberAnimation {
                                                target: topToolBox; property: "popScale"
                                                to: 0.94; duration: 90; easing.type: Easing.OutQuad
                                            }
                                            NumberAnimation {
                                                target: topToolBox; property: "popScale"
                                                to: 1.035; duration: 210
                                                easing.type: Easing.OutBack; easing.overshoot: 2.2
                                            }
                                            NumberAnimation {
                                                target: topToolBox; property: "popScale"
                                                to: 1.0; duration: 140; easing.type: Easing.OutQuad
                                            }
                                        }
                                        NumberAnimation {
                                            id: topCloseAnim
                                            target: topToolBox; property: "popScale"
                                            to: 0.96; duration: 180; easing.type: Easing.OutQuad
                                        }

                                        // Altura: al abrir rebota por encima del
                                        // tamaño final; al cerrar se recoge con
                                        // anticipación (efecto goma).
                                        NumberAnimation {
                                            id: topHeightOpen
                                            target: topToolBox; property: "slotH"
                                            to: topToolBox.lastInnerH
                                            duration: 360
                                            easing.type: Easing.OutBack
                                            easing.overshoot: 1.35
                                        }
                                        NumberAnimation {
                                            id: topHeightClose
                                            target: topToolBox; property: "slotH"
                                            to: 0
                                            duration: 300
                                            easing.type: Easing.InBack
                                            easing.overshoot: 1.2
                                        }

                                        opacity: open ? 1 : 0
                                        Behavior on opacity {
                                            NumberAnimation { duration: 210; easing.type: Easing.OutCubic }
                                        }

                                        radius: Theme.radiusMd
                                        color: Theme.bgInput
                                        border.width: 1
                                        border.color: Theme.borderCard

                                        Loader {
                                            id: topToolLoader
                                            active: toolsGroup.topOpen || topToolBox.slotH > 0.5
                                            source: topToolBox.liveSource
                                            height: item ? item.implicitHeight : 0
                                            anchors {
                                                top: parent.top
                                                left: parent.left
                                                right: parent.right
                                                margins: 10
                                            }
                                        }
                                    }

                                    // Fila 2: se desplaza a la 3 si hay un
                                    // módulo abierto en la fila 1.
                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 2
                                        columnSpacing: 8
                                        rowSpacing: 8

                                        SquareBtn {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 68
                                            icon: "󰍹"; label: "Proyección"; ink: Theme.gold
                                            active: UIState.toolDialog === "projection"
                                            onAct: UIState.toggleTool("projection")
                                        }
                                        SquareBtn {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 68
                                            icon: "󰑮"; label: "Transmitir"; ink: Theme.rose
                                            active: UIState.toolDialog === "cast"
                                            onAct: UIState.toggleTool("cast")
                                        }
                                    }

                                    // Módulo de proyección o ajustes de transmisión
                                    Rectangle {
                                        id: bottomToolBox
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: slotH
                                        visible: slotH > 0.5
                                        clip: true

                                        property bool open: toolsGroup.bottomOpen
                                        property real slotH: 0
                                        property real lastInnerH: 0
                                        readonly property real innerH: bottomToolLoader.item
                                            ? bottomToolLoader.item.implicitHeight + 20 : 0
                                        onInnerHChanged: if (innerH > 1) lastInnerH = innerH
                                        onLastInnerHChanged: {
                                            if (!open) return
                                            if (Math.abs(slotH - lastInnerH) < 2) return
                                            bottomHeightClose.stop()
                                            bottomHeightOpen.restart()
                                        }

                                        property bool showCastPanel: false
                                        Connections {
                                            target: UIState
                                            function onToolDialogChanged() {
                                                if (toolsGroup.bottomOpen)
                                                    bottomToolBox.showCastPanel = UIState.toolDialog === "cast"
                                            }
                                        }

                                        // Efecto goma: se aplasta un poco y rebota
                                        // al abrir o al cambiar de módulo.
                                        property real popScale: 1
                                        scale: popScale
                                        transformOrigin: Item.Center

                                        onOpenChanged: {
                                            if (open) {
                                                bottomCloseAnim.stop()
                                                bottomHeightClose.stop()
                                                bottomPopAnim.restart()
                                                bottomHeightOpen.restart()
                                            } else {
                                                bottomPopAnim.stop()
                                                bottomHeightOpen.stop()
                                                bottomCloseAnim.restart()
                                                bottomHeightClose.restart()
                                            }
                                        }
                                        onShowCastPanelChanged: {
                                            if (open) {
                                                bottomCloseAnim.stop()
                                                bottomPopAnim.restart()
                                            }
                                        }

                                        SequentialAnimation {
                                            id: bottomPopAnim
                                            NumberAnimation {
                                                target: bottomToolBox; property: "popScale"
                                                to: 0.94; duration: 90; easing.type: Easing.OutQuad
                                            }
                                            NumberAnimation {
                                                target: bottomToolBox; property: "popScale"
                                                to: 1.035; duration: 210
                                                easing.type: Easing.OutBack; easing.overshoot: 2.2
                                            }
                                            NumberAnimation {
                                                target: bottomToolBox; property: "popScale"
                                                to: 1.0; duration: 140; easing.type: Easing.OutQuad
                                            }
                                        }
                                        NumberAnimation {
                                            id: bottomCloseAnim
                                            target: bottomToolBox; property: "popScale"
                                            to: 0.96; duration: 180; easing.type: Easing.OutQuad
                                        }

                                        // Altura: rebote al abrir y recogida con
                                        // anticipación al cerrar.
                                        NumberAnimation {
                                            id: bottomHeightOpen
                                            target: bottomToolBox; property: "slotH"
                                            to: bottomToolBox.lastInnerH
                                            duration: 360
                                            easing.type: Easing.OutBack
                                            easing.overshoot: 1.35
                                        }
                                        NumberAnimation {
                                            id: bottomHeightClose
                                            target: bottomToolBox; property: "slotH"
                                            to: 0
                                            duration: 300
                                            easing.type: Easing.InBack
                                            easing.overshoot: 1.2
                                        }

                                        opacity: open ? 1 : 0
                                        Behavior on opacity {
                                            NumberAnimation { duration: 210; easing.type: Easing.OutCubic }
                                        }

                                        radius: Theme.radiusMd
                                        color: Theme.bgInput
                                        border.width: 1
                                        border.color: Theme.borderCard

                                        Loader {
                                            id: bottomToolLoader
                                            active: toolsGroup.bottomOpen || bottomToolBox.slotH > 0.5
                                            sourceComponent: bottomToolBox.showCastPanel ? castPanel : projectionPanel
                                            height: item ? item.implicitHeight : 0
                                            anchors {
                                                top: parent.top
                                                left: parent.left
                                                right: parent.right
                                                margins: 10
                                            }
                                        }
                                    }
                                }

                                // ── Captura y grabación: dos botones 1x1 ──
                                SidebarGroup {
                                    spacing: 10

                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 2
                                        columnSpacing: 8
                                        rowSpacing: 8

                                        SquareBtn {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 66
                                            icon: "󰹑"; label: "Captura"; ink: Theme.foam
                                            active: UIState.captureDialog
                                            onAct: UIState.toggleCaptureDialog()
                                        }
                                        SquareBtn {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 66
                                            icon: UIState.recording ? "󰑋" : "󰑊"
                                            label: UIState.recording ? "Detener" : "Grabar"
                                            ink: Theme.rose
                                            active: UIState.recording || UIState.recordDialog
                                            onAct: UIState.toggleRecording()
                                        }
                                    }

                                    // Opciones de captura
                                    Rectangle {
                                        Layout.fillWidth: true
                                        visible: UIState.captureDialog
                                        implicitHeight: capBody.implicitHeight + 20
                                        radius: Theme.radiusMd
                                        color: Theme.bgInput
                                        border.width: 1
                                        border.color: Theme.borderCard

                                        ColumnLayout {
                                            id: capBody
                                            anchors {
                                                top: parent.top
                                                left: parent.left
                                                right: parent.right
                                                margins: 10
                                            }
                                            spacing: 8

                                            GridLayout {
                                                Layout.fillWidth: true
                                                columns: 3
                                                columnSpacing: 8
                                                rowSpacing: 8

                                                SquareBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 62
                                                    icon: "󰍹"; label: "Pantalla"; ink: Theme.foam
                                                    onAct: UIState.captureFullScreen()
                                                }
                                                SquareBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 62
                                                    icon: "󰆿"; label: "Región"; ink: Theme.accent
                                                    onAct: UIState.captureRegion()
                                                }
                                                SquareBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 62
                                                    icon: "󰆏"; label: "Mano"; ink: Theme.gold
                                                    onAct: UIState.startFreehandCapture()
                                                }
                                            }
                                        }
                                    }

                                    // Opciones de grabación
                                    Rectangle {
                                        id: recordPanel
                                        Layout.fillWidth: true
                                        visible: UIState.recordDialog
                                        implicitHeight: recBody.implicitHeight + 20
                                        radius: Theme.radiusMd
                                        color: Theme.bgInput
                                        border.width: 1
                                        border.color: Theme.borderCard

                                        property var recWins: []

                                        Timer {
                                            interval: 2000
                                            running: recordPanel.visible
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
                                                        recordPanel.recWins = res
                                                    } catch (e) {
                                                        // si hyprctl no respondió, conservamos la lista previa
                                                    }
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            id: recBody
                                            anchors {
                                                top: parent.top
                                                left: parent.left
                                                right: parent.right
                                                margins: 10
                                            }
                                            spacing: 8

                                            GridLayout {
                                                Layout.fillWidth: true
                                                columns: 2
                                                columnSpacing: 8
                                                rowSpacing: 8

                                                SquareBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 62
                                                    icon: "󰍹"; label: "Pantalla"; ink: Theme.foam
                                                    onAct: UIState.startRecording("screen")
                                                }
                                                SquareBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 62
                                                    icon: "󰆿"; label: "Región"; ink: Theme.accent
                                                    onAct: UIState.startRecording("region")
                                                }
                                                SquareBtn {
                                                    Layout.fillWidth: true
                                                    Layout.columnSpan: 2
                                                    Layout.preferredHeight: 62
                                                    icon: "󰖲"; label: "Ventana (PipeWire)"; ink: Theme.foam
                                                    onAct: UIState.startRecording("portal")
                                                }
                                            }

                                            ListView {
                                                id: winList
                                                visible: recordPanel.recWins.length > 0
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: Math.min(contentHeight, 220)
                                                clip: true
                                                interactive: true
                                                boundsBehavior: Flickable.StopAtBounds
                                                spacing: 4

                                                model: recordPanel.recWins

                                                delegate: Rectangle {
                                                    id: winRow
                                                    required property var modelData

                                                    readonly property bool isActive: {
                                                        const a = String(Hyprland.activeToplevel?.address || "").toLowerCase()
                                                        const b = String(modelData.addr || "").replace(/^0x/i, "").toLowerCase()
                                                        return a !== "" && a === b
                                                    }

                                                    width: winList.width
                                                    height: 36
                                                    radius: Theme.radiusSm
                                                    color: winHover.hovered ? Theme.bgCardHover : Theme.bgSurface
                                                    Behavior on color { ColorAnimation { duration: 150 } }
                                                    border.color: Theme.borderCard
                                                    border.width: 1

                                                    HoverHandler {
                                                        id: winHover
                                                        cursorShape: Qt.PointingHandCursor
                                                    }

                                                    TapHandler {
                                                        acceptedButtons: Qt.LeftButton
                                                        onTapped: UIState.startRecordingWindow(winRow.modelData.addr)
                                                    }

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
                                                                color: winRow.isActive ? Theme.onAccent : Theme.fgMute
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
                                                }
                                            }
                                        }
                                    }
                                }

                                // ── Sesión: el único botón largo ──
                                SidebarGroup {
                                    spacing: 10

                                    PillBtn {
                                        Layout.fillWidth: true
                                        icon: "󰤄"
                                        label: "Sesión"
                                        ink: Theme.rose
                                        active: root.sessionOpen
                                        onAct: root.sessionOpen = !root.sessionOpen
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        visible: root.sessionOpen
                                        implicitHeight: sessionBody.implicitHeight + 20
                                        radius: Theme.radiusMd
                                        color: Theme.bgInput
                                        border.width: 1
                                        border.color: Theme.borderCard

                                        ColumnLayout {
                                            id: sessionBody
                                            anchors {
                                                top: parent.top
                                                left: parent.left
                                                right: parent.right
                                                margins: 10
                                            }
                                            spacing: 8

                                            GridLayout {
                                                Layout.fillWidth: true
                                                columns: 2
                                                columnSpacing: 8
                                                rowSpacing: 8

                                                SquareBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 62
                                                    icon: "󰌾"; label: "Bloquear"; ink: Theme.foam
                                                    onAct: {
                                                        root.sessionOpen = false
                                                        RightSidebarState.hide()
                                                        LockState.show()
                                                    }
                                                }
                                                SquareBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 62
                                                    icon: "󰍃"; label: "Cerrar sesión"; ink: Theme.accent
                                                    onAct: {
                                                        root.sessionOpen = false
                                                        RightSidebarState.hide()
                                                        UIState.logout()
                                                    }
                                                }
                                                SquareBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 62
                                                    icon: "󰜉"; label: "Reiniciar"; ink: Theme.gold
                                                    onAct: {
                                                        root.sessionOpen = false
                                                        RightSidebarState.hide()
                                                        root.run("systemctl reboot 2>/dev/null || loginctl reboot 2>/dev/null")
                                                    }
                                                }
                                                SquareBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 62
                                                    icon: "󰐥"; label: "Apagar"; ink: Theme.rose
                                                    onAct: {
                                                        root.sessionOpen = false
                                                        RightSidebarState.hide()
                                                        root.run("systemctl poweroff 2>/dev/null || loginctl poweroff 2>/dev/null")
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
            }
        }
    }

    function run(cmd) {
        Quickshell.execDetached(["bash", "-c", cmd])
    }
}
