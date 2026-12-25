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
    property bool settingsOpen: false
    property bool castSettingsOpen: false

    PersistentProperties {
        id: sidebarSession
        reloadableId: "rightSidebarControls"
        property bool sessionOpen: false
        property bool castSettingsOpen: false
        onReloaded: {
            root.sessionOpen = sessionOpen
            root.castSettingsOpen = castSettingsOpen
        }
    }

    onSessionOpenChanged: sidebarSession.sessionOpen = sessionOpen
    onCastSettingsOpenChanged: sidebarSession.castSettingsOpen = castSettingsOpen

    SettingsWindow {
        visible: root.settingsOpen
        onCloseRequested: root.settingsOpen = false
    }

    readonly property string castHelper: Quickshell.shellDir + "/scripts/cast-helper.sh"

    Settings {
        id: castSettings
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/quickshell-cast.ini"
        property bool audioOnTv: true
        property bool prefer60Fps: true
    }

    Settings {
        id: recordSettings
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/quickshell-record.ini"
        property bool cursor: true
        property bool desktopAudio: true
        property bool microphone: false
        property string format: "mp4"
    }

    function startRecording(mode, screen) {
        UIState.startRecording(mode, screen, recordSettings.cursor,
                               recordSettings.desktopAudio, recordSettings.microphone,
                               "auto", "ultra", recordSettings.format)
        RightSidebarState.hide()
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
                    active: root.castSettingsOpen
                    onAct: root.castSettingsOpen = !root.castSettingsOpen
                }
            }
            ColumnLayout {
                visible: root.castSettingsOpen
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
            visible: root.isOpen || panel.progress > 0.001
            color: "transparent"
            WlrLayershell.namespace: "qs-rightsidebar"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            // Ventana ajustada al panel para no bloquear barra ni otros paneles.
            anchors.top: true; anchors.right: true
            margins.top: Theme.barHeight
            margins.right: 10
            implicitWidth: Math.ceil(panel.baseW * 1.04) + panel.cr
            // Altura fija: evita redimensionar la superficie en cada frame de
            // las animaciones y al abrir/cerrar los desplegables internos.
            implicitHeight: panelWin.modelData.height - Theme.barH - 20

            DropReveal { target: panel; open: root.isOpen; openMs: 320; closeMs: 220 }
            Component.onDestruction: UIState.setSidebarHovered("right", panelWin, false, false)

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
                readonly property real baseW: 350
                readonly property real fullH: Math.min(panelWin.modelData.height - panelWin.margins.top - 10 - panel.cr, scroll.contentHeight + 4)

                property real progress: 0

                Connections {
                    target: root
                    function onIsOpenChanged() {
                        if (root.isOpen) {
                            Qt.callLater(function() { panel.forceActiveFocus() })
                        } else {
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
                HoverHandler {
                    enabled: root.isOpen
                    blocking: false
                    onHoveredChanged: UIState.setSidebarHovered("right", panelWin, hovered, false)
                }
                SidebarBackground {
                    x: -r
                    panelWidth: panel.width
                    panelHeight: panel.height
                    cornerRadius: panel.cr * panel.progress
                    mirrored: true
                }

                Item {
                    id: body
                    anchors.fill: parent
                    clip: true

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

                            function reveal(item) {
                                Qt.callLater(function() {
                                    if (!item.visible) return
                                    const bottom = item.mapToItem(col, 0, item.height).y + col.y
                                    const maxY = Math.max(0, contentHeight - height)
                                    if (bottom > contentY + height - 12)
                                        contentY = Math.min(maxY, bottom - height + 12)
                                })
                            }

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
                                ProfileCard {
                                    Layout.fillWidth: true
                                    onClicked: {
                                        RightSidebarState.hide()
                                        root.settingsOpen = true
                                    }
                                }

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
                                        toolFade.current === "printers" || toolFade.current === "accessibility"
                                    readonly property bool bottomOpen:
                                        toolFade.current === "projection" || toolFade.current === "cast"

                                    ContentFade {
                                        id: toolFade
                                        current: ""
                                        Component.onCompleted: select(UIState.toolDialog, false)
                                    }

                                    Connections {
                                        target: UIState
                                        function onToolDialogChanged() {
                                            const nextTool = UIState.toolDialog
                                            toolFade.select(nextTool, root.isOpen && toolFade.current !== "" && nextTool !== "")
                                        }
                                    }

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
                                        Layout.minimumHeight: 0
                                        Layout.preferredHeight: Math.max(0, slotH)
                                        visible: open || slotH > 0.5
                                        clip: true

                                        // La altura sigue el contenido cargado, incluso si cambia después de abrir.
                                        property bool open: toolsGroup.topOpen
                                        readonly property real innerH: topToolLoader.item
                                            ? topToolLoader.item.implicitHeight + 20 : 0
                                        property real slotH: open ? innerH : 0
                                        Behavior on slotH {
                                            NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                                        }
                                        onSlotHChanged: if (open) scroll.reveal(this)

                                        // Mantiene la última fuente para que el
                                        // contenido siga visible mientras se cierra.
                                        property string liveSource: ""
                                        readonly property string wantedSource:
                                            toolFade.current === "printers" ? "PrintersPanel.qml"
                                            : (toolFade.current === "accessibility"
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
                                                topPopAnim.restart()
                                            } else {
                                                topPopAnim.stop()
                                                topCloseAnim.restart()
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
                                            opacity: topToolBox.open ? toolFade.blend : toolFade.current === "" ? 1 : 0
                                            enabled: topToolBox.open && UIState.toolDialog === toolFade.current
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
                                        Layout.minimumHeight: 0
                                        Layout.preferredHeight: Math.max(0, slotH)
                                        visible: open || slotH > 0.5
                                        clip: true

                                        property bool open: toolsGroup.bottomOpen
                                        readonly property real innerH: bottomToolLoader.item
                                            ? bottomToolLoader.item.implicitHeight + 20 : 0
                                        property real slotH: open ? innerH : 0
                                        Behavior on slotH {
                                            NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                                        }
                                        onSlotHChanged: if (open) scroll.reveal(this)

                                        property bool showCastPanel: false
                                        Connections {
                                            target: toolFade
                                            function onCurrentChanged() {
                                                if (toolFade.current === "cast" || toolFade.current === "projection")
                                                    bottomToolBox.showCastPanel = toolFade.current === "cast"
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
                                                bottomPopAnim.restart()
                                            } else {
                                                bottomPopAnim.stop()
                                                bottomCloseAnim.restart()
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
                                            opacity: bottomToolBox.open ? toolFade.blend : toolFade.current === "" ? 1 : 0
                                            enabled: bottomToolBox.open && UIState.toolDialog === toolFade.current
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
                                        onVisibleChanged: if (visible) scroll.reveal(this)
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

                                                MiniBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 40
                                                    icon: "󰍹"; label: "Pantalla"; ink: Theme.foam
                                                    onAct: UIState.captureFullScreen()
                                                }
                                                MiniBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 40
                                                    icon: "󰆿"; label: "Región"; ink: Theme.accent
                                                    onAct: UIState.captureRegion()
                                                }
                                                MiniBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 40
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
                                        onVisibleChanged: if (visible) scroll.reveal(this)
                                        implicitHeight: recBody.implicitHeight + 20
                                        radius: Theme.radiusMd
                                        color: Theme.bgInput
                                        border.width: 1
                                        border.color: Theme.borderCard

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

                                                MiniBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 40
                                                    icon: "󰍹"; label: "Pantalla"; ink: Theme.foam
                                                    onAct: root.startRecording("screen", panelWin.modelData.name)
                                                }
                                                MiniBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 40
                                                    icon: "󰆿"; label: "Región"; ink: Theme.accent
                                                    onAct: root.startRecording("region", panelWin.modelData.name)
                                                }
                                                MiniBtn {
                                                    Layout.fillWidth: true
                                                    Layout.columnSpan: 2
                                                    Layout.preferredHeight: 40
                                                    icon: "󰖲"; label: "Ventana"; ink: Theme.foam
                                                    onAct: root.startRecording("window", panelWin.modelData.name)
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
                                        onVisibleChanged: if (visible) scroll.reveal(this)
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

                                                MiniBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 40
                                                    icon: "󰌾"; label: "Bloquear"; ink: Theme.foam
                                                    onAct: {
                                                        root.sessionOpen = false
                                                        RightSidebarState.hide()
                                                        LockState.show()
                                                    }
                                                }
                                                MiniBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 40
                                                    icon: "󰍃"; label: "Cerrar sesión"; ink: Theme.accent
                                                    onAct: {
                                                        root.sessionOpen = false
                                                        RightSidebarState.hide()
                                                        UIState.logout()
                                                    }
                                                }
                                                MiniBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 40
                                                    icon: "󰜉"; label: "Reiniciar"; ink: Theme.gold
                                                    onAct: {
                                                        root.sessionOpen = false
                                                        RightSidebarState.hide()
                                                        root.run("systemctl reboot 2>/dev/null || loginctl reboot 2>/dev/null")
                                                    }
                                                }
                                                MiniBtn {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 40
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
