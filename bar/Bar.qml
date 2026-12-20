import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Layouts
import "../services"
import "../sidebar"
import "../launcher"

Scope {
    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            property var focusOrder: ({})

            // El workspace enfocado usa el único acento de la paleta, igual
            // que el resto de indicadores del shell.
            readonly property color workspaceGold: Theme.accent

            // La barra vive en la capa Overlay, por encima de las ventanas.
            // Si en este monitor hay una ventana en pantalla completa se
            // oculta para no tapar el vídeo; al salir vuelve sola. Se deja
            // visible si hay un panel abierto para no perder su anclaje.
            readonly property bool monitorFullscreen: {
                const mon = Hyprland.monitorFor(modelData)
                return !!(mon && mon.activeWorkspace && mon.activeWorkspace.hasFullscreen)
            }
            // Al restaurar una ventana grabada, Hyprland puede informar
            // fullscreen transitoriamente mientras retira el monitor virtual.
            visible: !monitorFullscreen || UIState.anyPanelOpen || ReminderService.currentAlarm !== null
                || UIState.recording || UIState.stopPending

            Connections {
                target: Hyprland
                function onActiveToplevelChanged() {
                    const t = Hyprland.activeToplevel
                    if (!t) return
                    const next = Object.assign({}, win.focusOrder)
                    next[t.address] = Date.now()
                    win.focusOrder = next
                }
            }

            // Context menu for tray icons
            TrayMenu {
                id: trayMenu
            }

            // Los identificadores de StatusNotifier y de Wayland no siempre
            // coinciden exactamente (por ejemplo, un nombre D-Bus cualificado).
            function appKeys(value) {
                const raw = String(value || "").toLowerCase().replace(/\.desktop$/, "")
                if (!raw) return []
                const parts = raw.split(/[.\/]/)
                const base = raw.replace(/[-_]client$/, "")
                const keys = [raw.replace(/[^a-z0-9]/g, "")]
                if (base !== raw) keys.push(base.replace(/[^a-z0-9]/g, ""))
                if (parts.length > 1) keys.push(parts[parts.length - 1].replace(/[^a-z0-9]/g, ""))
                return keys.filter(k => k.length >= 3)
            }

            function trayForGroup(group) {
                const candidates = []
                const appIds = [group.appId]
                for (let i = 0; i < group.windows.length; i++) {
                    const ipc = group.windows[i].lastIpcObject
                    if (ipc) appIds.push(ipc.class, ipc.initialClass)
                }
                let keys = []
                for (let i = 0; i < appIds.length; i++)
                    keys = keys.concat(appKeys(appIds[i]))
                const items = SystemTray.items.values
                for (let i = 0; i < items.length; i++) {
                    const itemKeys = appKeys(items[i].id)
                    if (itemKeys.some(k => keys.indexOf(k) !== -1)) candidates.push(items[i])
                }
                // No asociar aplicaciones diferentes si el identificador es ambiguo.
                return candidates.length === 1 ? candidates[0] : null
            }

            function groupForTray(item) {
                const matches = win.groupedWindows.filter(group => win.trayForGroup(group) === item)
                return matches.length === 1 ? matches[0] : null
            }

            // Captura los clics en el escritorio mientras el menú está abierto.
            PanelWindow {
                screen: win.screen
                visible: trayMenu.visible
                color: "transparent"
                WlrLayershell.namespace: "qs-tray-catcher"
                WlrLayershell.layer: WlrLayer.Top
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                anchors.top: true; anchors.bottom: true; anchors.left: true; anchors.right: true
                MouseArea {
                    anchors.fill: parent
                    onPressed: trayMenu.closeAll()
                }
            }

            property var groupedWindows: {
                const list = Hyprland.toplevels.values
                const order = []
                const map = {}
                for (let i = 0; i < list.length; i++) {
                    const t = list[i]
                    const ipc = t.lastIpcObject

                    let appId = ""
                    if (t.wayland && t.wayland.appId) appId = t.wayland.appId
                    else if (ipc && ipc.class) appId = ipc.class
                    else if (ipc && ipc.initialClass) appId = ipc.initialClass

                    // Internal/hidden Steam windows (steamwebhelper, OpenGL, SDL Dummy,
                    // VRStream...) have no app id or class; they would render as
                    // pink/black squares in the bar
                    if (appId === "") continue

                    const key = appId.toLowerCase()
                    if (!map[key]) {
                        map[key] = { appId: appId, windows: [] }
                        order.push(key)
                    }
                    map[key].windows.push(t)
                }
                return order.map(k => map[k])
            }

            color: "transparent"

            // ESC cierra el buscador aunque el foco esté en otro resultado.
            Shortcut {
                sequence: "Escape"
                enabled: UIState.launcherOpen
                onActivated: LauncherState.hide()
            }

            anchors.top: true
            anchors.left: true
            anchors.right: true

            margins {
                top: 10
                left: 10
                right: 10
            }
            implicitHeight: 50

            WlrLayershell.namespace: "qs-bar"
            WlrLayershell.layer: WlrLayer.Overlay
            // Solo pedimos foco de teclado mientras el buscador está abierto.
            // Con OnDemand permanente, al reaparecer la barra tras salir de
            // pantalla completa Hyprland le daba el foco y las teclas dejaban
            // de llegar a la ventana (se recuperaba cambiando de workspace).
            // Con None el compositor nunca enfoca la barra; el foco del
            // buscador lo gestiona HyprlandFocusGrab en shell.qml.
            WlrLayershell.keyboardFocus: UIState.launcherOpen
                ? WlrKeyboardFocus.OnDemand
                : WlrKeyboardFocus.None

            // La ventana forma parte del grupo que conserva el foco con el
            // buscador abierto.
            Component.onCompleted: UIState.addLauncherFocusWindow(win)
            Component.onDestruction: UIState.removeLauncherFocusWindow(win)

            // Abrir el buscador (clic, atajo o IPC) enfoca la caja de la barra.
            Connections {
                target: UIState
                function onLauncherOpenChanged() {
                    if (UIState.launcherOpen) {
                        Qt.callLater(function() {
                            launchInput.forceActiveFocus()
                            launchInput.cursorPosition = launchInput.text.length
                        })
                    } else {
                        launchInput.focus = false
                    }
                }
            }

            Item {
                anchors.fill: parent

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: if (trayMenu.visible) trayMenu.closeAll()
                }

                // Body: rounded top corners; straight bottom edge where panels attach
                Rectangle {
                    anchors.fill: parent
                    color: Theme.bgShell
                    topLeftRadius: Theme.panelR
                    topRightRadius: Theme.panelR
                    bottomLeftRadius: 0
                    bottomRightRadius: 0
                }

                Item {
                    id: barContent
                    anchors.fill: parent
                    clip: true

                    // Left zone: LeftSidebar button + workspaces (anclada a la izquierda)
                    RowLayout {
                        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                        spacing: 8

                            BarBtn {
                                icon: "󱄅"
                                iconColor: LeftSidebarState.visible ? Theme.accent : Theme.fg
                                active: LeftSidebarState.visible
                                onClicked: LeftSidebarState.toggle()
                            }

                            // Workspaces: liquid-drop pill jumping between capsules
                            Rectangle {
                                id: wsPill
                                implicitWidth: wsRow.implicitWidth + 14
                                implicitHeight: 34
                                radius: 17
                                color: Theme.bgCard
                                border.width: 1
                                border.color: Theme.borderCard
                                clip: true
                                Layout.alignment: Qt.AlignVCenter

                                property int wsW: 30
                                property int wsWf: 46
                                property int wsGap: 6

                                property int dropIndex: -1
                                property real dropCX: {
                                    if (dropIndex < 0) return -60
                                    let cx = wsRow.x
                                    for (let j = 0; j < dropIndex; j++) {
                                        const s = wsRep.itemAt(j)
                                        if (!s) return cx
                                        cx += (s.focused ? wsWf : wsW) + wsGap
                                    }
                                    const cur = wsRep.itemAt(dropIndex)
                                    return cx + ((cur && cur.focused ? wsWf : wsW) / 2)
                                }

                                function focusSlot(i) {
                                    if (dropIndex === i) return
                                    const oldCX = dropIndex >= 0 ? dropCX : -60
                                    const newCX = (() => {
                                        dropIndex = i
                                        return dropCX
                                    })()
                                    if (newCX > oldCX) drop.travelDir = 1
                                    else if (newCX < oldCX) drop.travelDir = -1
                                    drop.revving = true
                                    revT.restart()
                                    if (!drop.primed) { drop.primed = true; return }
                                    if (Math.abs(wsPill.dropCX - newCX) < 1.5) return
                                    squashAnim.restart()
                                    dropTrail.opacity = 0.7
                                    trailFade.restart()
                                    ripple.spawn()
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.NoButton
                                    onWheel: (wheel) => {
                                        if (wheel.angleDelta.y > 0) Hyprland.dispatch('hl.dsp.focus({ workspace = "e-1" })')
                                        else if (wheel.angleDelta.y < 0) Hyprland.dispatch('hl.dsp.focus({ workspace = "e+1" })')
                                    }
                                }

                                RowLayout {
                                    id: wsRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Repeater {
                                        id: wsRep
                                        model: [1, 2, 3, 4, 5]
                                        Item {
                                            property real jellyX: 1
                                            property real jellyY: 1
                                            id: wsSlot
                                            required property int index
                                            required property int modelData
                                            property int wsId: modelData
                                            property bool focused: false
                                            property bool occupied: false

                                            implicitWidth: focused ? wsPill.wsWf : wsPill.wsW
                                            implicitHeight: 24
                                            Layout.alignment: Qt.AlignVCenter

                                            transform: Scale {
                                                origin.x: wsSlot.width / 2
                                                origin.y: wsSlot.height / 2
                                                xScale: wsSlot.jellyX
                                                yScale: wsSlot.jellyY
                                            }

                                            Behavior on implicitWidth {
                                                NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                                            }

                                            Timer {
                                                interval: 150
                                                running: true
                                                repeat: true
                                                triggeredOnStart: true
                                                onTriggered: {
                                                    wsSlot.focused = (Hyprland.focusedWorkspace?.id === wsSlot.wsId)
                                                    let occ = false
                                                    let wss = Hyprland.workspaces?.values || Hyprland.workspaces || []
                                                    for (let i = 0; i < wss.length; i++) {
                                                        if (wss[i].id === wsSlot.wsId) occ = true
                                                    }
                                                    wsSlot.occupied = occ
                                                }
                                            }

                                            // Corazón Minecraft: rojo = ocupado, molde vacío = libre.
                                            // Sin fondo/círculo detrás del corazón.
                                            HeartIcon {
                                                visible: !wsSlot.focused
                                                anchors.centerIn: parent
                                                width: 27
                                                height: 27
                                                full: wsSlot.occupied
                                                opacity: wsMa.containsMouse ? 1 : 0.75
                                                Behavior on opacity { NumberAnimation { duration: 150 } }
                                            }

                                            GummyMouseArea {
                                                id: wsMa
                                                anchors.fill: parent
                                                intensity: 0.85
                                                onClicked: Hyprland.dispatch('hl.dsp.focus({ workspace = ' + wsSlot.wsId + ' })')
                                                onWheel: (wheel) => {
                                                    if (wheel.angleDelta.y > 0) Hyprland.dispatch('hl.dsp.focus({ workspace = "e-1" })')
                                                    else if (wheel.angleDelta.y < 0) Hyprland.dispatch('hl.dsp.focus({ workspace = "e+1" })')
                                                }
                                            }

                                            onFocusedChanged: {
                                                if (!focused) return
                                                wsPill.focusSlot(index)
                                            }
                                        }
                                    }
                                }

                                // Trail (rastro que se desvanece)
                                Rectangle {
                                    id: dropTrail
                                    z: 0
                                    x: wsPill.dropCX - width / 2
                                    y: wsRow.y + (wsRow.height - height) / 2
                                    width: 16
                                    height: 8
                                    radius: 4
                                    color: win.workspaceGold
                                    opacity: 0

                                    Behavior on x { NumberAnimation { duration: 520; easing.type: Easing.OutQuad } }

                                    NumberAnimation { id: trailFade; target: dropTrail; property: "opacity"; to: 0; duration: 420; easing.type: Easing.InQuad }
                                }

                                // Active heart: jumps to the focused slot
                                Item {
                                    id: drop
                                    z: 1
                                    property bool primed: false
                                    property int travelDir: 1
                                    property bool revving: false
                                    x: wsPill.dropCX - width / 2
                                    y: wsRow.y + (wsRow.height - height) / 2
                                    width: 27
                                    height: 27
                                    opacity: wsPill.dropIndex >= 0 ? 1 : 0

                                    Behavior on x { enabled: drop.primed; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                                    Behavior on opacity { NumberAnimation { duration: 200 } }

                                    transform: Scale {
                                        id: dropScale
                                        origin.x: drop.width / 2
                                        origin.y: drop.height / 2
                                        xScale: 1
                                        yScale: 1
                                    }

                                    Timer {
                                        id: revT
                                        interval: 620
                                        onTriggered: drop.revving = false
                                    }

                                    // Corazón que salta al workspace enfocado
                                    Item {
                                        id: heartFly
                                        anchors.centerIn: parent

                                        HeartIcon {
                                            anchors.centerIn: parent
                                            width: 27
                                            height: 27
                                            full: true
                                            heartColor: win.workspaceGold
                                            shineColor: Qt.lighter(win.workspaceGold, 1.5)
                                            shadeColor: Qt.darker(win.workspaceGold, 1.3)
                                        }
                                    }
                                }

                                // Squash and stretch while traveling and landing
                                SequentialAnimation {
                                    id: squashAnim
                                    running: false
                                    ParallelAnimation {
                                        NumberAnimation { target: dropScale; property: "xScale"; to: 1.35; duration: 260; easing.type: Easing.InQuad }
                                        NumberAnimation { target: dropScale; property: "yScale"; to: 0.72; duration: 260; easing.type: Easing.InQuad }
                                    }
                                    ParallelAnimation {
                                        NumberAnimation { target: dropScale; property: "xScale"; to: 0.82; duration: 110; easing.type: Easing.OutQuad }
                                        NumberAnimation { target: dropScale; property: "yScale"; to: 1.18; duration: 110; easing.type: Easing.OutQuad }
                                    }
                                    NumberAnimation { target: dropScale; property: "xScale"; to: 1; duration: 240; easing.type: Easing.OutElastic }
                                    NumberAnimation { target: dropScale; property: "yScale"; to: 1; duration: 240; easing.type: Easing.OutElastic }
                                }

                                // Ripple on landing
                                Rectangle {
                                    id: ripple
                                    z: 0
                                    x: wsPill.dropCX - width / 2
                                    y: wsRow.y + (wsRow.height - height) / 2
                                    width: wsPill.wsWf + 4
                                    height: 24
                                    radius: 12
                                    color: "transparent"
                                    border.width: 2
                                    border.color: Qt.rgba(win.workspaceGold.r, win.workspaceGold.g, win.workspaceGold.b, 0.9)
                                    opacity: 0

                                    transform: Scale {
                                        id: rippleScale
                                        origin.x: ripple.width / 2
                                        origin.y: ripple.height / 2
                                        xScale: 0.45
                                        yScale: 0.45
                                    }

                                    SequentialAnimation {
                                        id: splashAnim
                                        running: false
                                        PauseAnimation { duration: 200 }
                                        ParallelAnimation {
                                            NumberAnimation { target: ripple; property: "opacity"; to: 0; duration: 380; easing.type: Easing.OutQuad }
                                            NumberAnimation { target: rippleScale; property: "xScale"; to: 1.8; duration: 380; easing.type: Easing.OutQuad }
                                            NumberAnimation { target: rippleScale; property: "yScale"; to: 1.8; duration: 380; easing.type: Easing.OutQuad }
                                        }
                                    }

                                    function spawn() {
                                        rippleScale.xScale = 0.45
                                        rippleScale.yScale = 0.45
                                        ripple.opacity = 0.6
                                        splashAnim.restart()
                                    }
                                }
                            }

                            // Buscador de la barra: lupa + campo de texto. Al
                            // enfocar o escribir despliega el panel de resultados
                            // justo debajo, alineado con esta caja.
                            Rectangle {
                                id: searchPill
                                readonly property bool expanded: searchHover.hovered || UIState.launcherOpen || launchInput.activeFocus
                                implicitWidth: expanded ? 230 : 34
                                implicitHeight: 34
                                radius: 17
                                clip: true
                                color: Theme.bgCard
                                border.width: 1
                                border.color: (UIState.launcherOpen || launchInput.activeFocus)
                                    ? Theme.borderFocus : Theme.borderCard
                                Layout.alignment: Qt.AlignVCenter
                                Layout.minimumWidth: 34

                                Behavior on implicitWidth {
                                    NumberAnimation { duration: 360; easing.type: Easing.InOutCubic }
                                }

                                HoverHandler { id: searchHover }

                                property real jellyX: 1
                                property real jellyY: 1

                                transform: Scale {
                                    origin.x: searchPill.width / 2
                                    origin.y: searchPill.height / 2
                                    xScale: searchPill.jellyX
                                    yScale: searchPill.jellyY
                                }

                                function reportRect() {
                                    const p = searchPill.mapToGlobal(Qt.point(0, 0))
                                    // mapToGlobal es relativo a la ventana de la barra:
                                    // se suma su margen izquierdo (10) como en PanelIcon.
                                    UIState.launcherAnchorX = p.x + 10 + searchPill.width / 2
                                }

                                Component.onCompleted: Qt.callLater(reportRect)
                                onXChanged: reportRect()
                                onWidthChanged: reportRect()

                                Timer {
                                    interval: 250
                                    running: true
                                    repeat: true
                                    triggeredOnStart: true
                                    onTriggered: searchPill.reportRect()
                                }

                                // El efecto gomita va DEBAJO del campo de texto:
                                // si lo tapara, el TextInput nunca recibiría el
                                // clic y no se podría colocar el cursor ni
                                // seleccionar texto.
                                GummyMouseArea {
                                    anchors.fill: parent
                                    intensity: 0.45
                                    cursorShape: Qt.IBeamCursor
                                    onClicked: {
                                        LauncherState.show()
                                        launchInput.forceActiveFocus()
                                        launchInput.cursorPosition = launchInput.text.length
                                    }
                                }

                                RowLayout {
                                    anchors { fill: parent; leftMargin: 9; rightMargin: 10 }
                                    spacing: 8

                                    Text {
                                        text: "󰍉"
                                        Layout.preferredWidth: 16
                                        horizontalAlignment: Text.AlignHCenter
                                        color: (UIState.launcherOpen || launchInput.activeFocus)
                                            ? Theme.accent : Theme.fgDim
                                        font.family: Theme.font
                                        font.pixelSize: 16
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        opacity: Math.max(0, Math.min(1, (searchPill.width - 50) / 90))
                                        enabled: searchPill.expanded

                                        TextInput {
                                            id: launchInput
                                            anchors.fill: parent
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 12
                                            verticalAlignment: Text.AlignVCenter
                                            selectByMouse: true
                                            clip: true
                                            text: LauncherState.query

                                            // El calendario puede tener el foco de teclado:
                                            // abrir primero permite que la barra lo reciba.
                                            TapHandler {
                                                acceptedButtons: Qt.LeftButton
                                                onPressedChanged: if (pressed) LauncherState.show()
                                            }

                                            onTextEdited: LauncherState.query = text

                                            // La edición rompe el binding de `text`;
                                            // este enlace mantiene la caja sincronizada
                                            // cuando el estado limpia o cambia la consulta.
                                            Connections {
                                                target: LauncherState
                                                function onQueryChanged() {
                                                    if (launchInput.text !== LauncherState.query) {
                                                        launchInput.text = LauncherState.query
                                                        launchInput.cursorPosition = launchInput.text.length
                                                    }
                                                }
                                            }

                                            onActiveFocusChanged: {
                                                if (activeFocus) LauncherState.show()
                                            }

                                            Keys.onEscapePressed: {
                                                LauncherState.hide()
                                                focus = false
                                            }
                                            Keys.onDownPressed: LauncherState.move(1)
                                            Keys.onUpPressed: LauncherState.move(-1)
                                            Keys.onTabPressed: LauncherState.move(1)
                                            Keys.onReturnPressed: LauncherState.activate()
                                        }
                                    }
                                }
                            }


                            // Aplicaciones abiertas y bandeja del sistema en una sola píldora
                            Rectangle {
                                visible: win.groupedWindows.length > 0 || SystemTray.items.values.length > 0
                                implicitWidth: taskRow.implicitWidth + 16
                                implicitHeight: 34
                                radius: 17
                                color: Theme.bgCard
                                border.width: 1
                                border.color: Theme.borderCard

                                RowLayout {
                                    id: taskRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Repeater {
                                        model: SystemTray.items
                                        Rectangle {
                                            property real jellyX: 1
                                            property real jellyY: 1
                                            id: trayItem
                                            required property SystemTrayItem modelData
                                            required property int index

                                            // Hide duplicates (same id as an earlier item) and iconless items
                                            readonly property bool isDuplicate: {
                                                const items = SystemTray.items.values
                                                for (let i = 0; i < index; i++) {
                                                    if (items[i].id === modelData.id) return true
                                                }
                                                return false
                                            }

                                            visible: !isDuplicate && modelData.icon !== "" && !win.groupForTray(modelData)
                                            width: 24; height: 24; radius: 12
                                            color: trayMa.containsMouse ? Theme.bgCardHover : "transparent"

                                            transform: Scale {
                                                origin.x: trayItem.width / 2
                                                origin.y: trayItem.height / 2
                                                xScale: trayItem.jellyX
                                                yScale: trayItem.jellyY
                                            }

                                            Image {
                                                anchors.centerIn: parent
                                                width: 18; height: 18
                                                sourceSize.width: 36; sourceSize.height: 36
                                                source: modelData.icon
                                                smooth: true
                                            }
                                            GummyMouseArea {
                                                id: trayMa
                                                anchors.fill: parent
                                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                                onClicked: (mouse) => {
                                                    if (mouse.button === Qt.LeftButton) {
                                                        if (modelData.onlyMenu && modelData.hasMenu)
                                                            trayMenu.openFor(modelData.menu, trayItem)
                                                        else
                                                            modelData.activate()
                                                    } else if (mouse.button === Qt.MiddleButton) {
                                                        modelData.secondaryActivate()
                                                    } else if (mouse.button === Qt.RightButton && modelData.hasMenu) {
                                                        trayMenu.openFor(modelData.menu, trayItem)
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Repeater {
                                        model: win.groupedWindows
                                        Rectangle {
                                            property real jellyX: 1
                                            property real jellyY: 1
                                            id: taskItem
                                            required property var modelData
                                            property var group: modelData
                                            readonly property var tray: {
                                                const item = win.trayForGroup(group)
                                                const match = item ? win.groupForTray(item) : null
                                                return match && match.appId === group.appId ? item : null
                                            }
                                            property bool groupActive: {
                                                const a = Hyprland.activeToplevel
                                                if (!a) return false
                                                for (let i = 0; i < group.windows.length; i++)
                                                    if (group.windows[i].address === a.address) return true
                                                return false
                                            }

                                            readonly property string iconName: {
                                                const names = [group.appId, String(group.appId).toLowerCase()]
                                                for (let i = 0; i < names.length; i++) {
                                                    if (names[i] && Quickshell.hasThemeIcon(names[i]))
                                                        return names[i]
                                                }
                                                return ""
                                            }

                                            width: 24; height: 24; radius: 12
                                            color: taskMa.containsMouse
                                                ? Theme.bgCardHover
                                                : "transparent"

                                            transform: Scale {
                                                origin.x: taskItem.width / 2
                                                origin.y: taskItem.height / 2
                                                xScale: taskItem.jellyX
                                                yScale: taskItem.jellyY
                                            }

                                            Behavior on color { ColorAnimation { duration: 150 } }

                                            Image {
                                                visible: taskItem.iconName !== ""
                                                anchors.centerIn: parent
                                                width: 18; height: 18
                                                sourceSize.width: 36; sourceSize.height: 36
                                                source: taskItem.iconName !== ""
                                                    ? Quickshell.iconPath(taskItem.iconName)
                                                    : ""
                                                smooth: true
                                            }

                                            // Fallback cuando la app no tiene icono en el tema:
                                            // muestra su inicial en vez del cuadradito rosa/negro.
                                            Text {
                                                visible: taskItem.iconName === ""
                                                anchors.centerIn: parent
                                                text: String(group.appId).replace(/^@/, "").charAt(0).toUpperCase() || "?"
                                                color: Theme.fgDim
                                                font.family: Theme.font
                                                font.pixelSize: 10
                                                font.bold: true
                                            }

                                            Rectangle {
                                                visible: groupActive
                                                anchors.bottom: parent.bottom
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                anchors.bottomMargin: 1
                                                width: 4; height: 4; radius: 2
                                                color: Theme.accent
                                            }

                                            Rectangle {
                                                id: taskBadge
                                                visible: group.windows.length > 1
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                anchors.topMargin: -3
                                                anchors.rightMargin: -3
                                                width: Math.max(14, badgeLabel.implicitWidth + 6)
                                                height: 14
                                                radius: 7
                                                color: Theme.accent
                                                border.width: 0

                                                Text {
                                                    id: badgeLabel
                                                    anchors.centerIn: parent
                                                    text: group.windows.length
                                                    color: Theme.onAccent
                                                    font.family: Theme.font
                                                    font.pixelSize: 8
                                                    font.bold: true
                                                }
                                            }

                                            GummyMouseArea {
                                                id: taskMa
                                                anchors.fill: parent
                                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                                onClicked: (mouse) => {
                                                    if (mouse.button === Qt.RightButton) {
                                                        trayMenu.openFor(taskItem.tray && taskItem.tray.hasMenu
                                                            ? taskItem.tray.menu : null, taskItem, group)
                                                        return
                                                    }
                                                    if (mouse.button === Qt.MiddleButton) {
                                                        if (taskItem.tray) taskItem.tray.secondaryActivate()
                                                        return
                                                    }
                                                    const wins = group.windows
                                                    if (wins.length === 0) return
                                                    let best = wins[0]
                                                    let bestTime = -1
                                                    for (let i = 0; i < wins.length; i++) {
                                                        const t = wins[i]
                                                        const time = win.focusOrder[t.address] || 0
                                                        if (time > bestTime) { bestTime = time; best = t }
                                                    }
                                                    if (best.wayland) best.wayland.activate()
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                        }

                        // ═══ Center zone: date + clock -> calendar ═══
                        // Pill centrada en el centro EXACTO de la barra (independiente
                        // del ancho de las zonas izquierda y derecha)
                        Rectangle {
                            property real jellyX: 1
                            property real jellyY: 1
                            id: clockPill
                            implicitWidth: clockContent.implicitWidth + 28
                            implicitHeight: 34
                            radius: 17
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderCard
                            anchors.centerIn: parent
                            clip: true
                            Behavior on implicitWidth { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }

                            GummyMouseArea { anchors.fill: parent; onClicked: CalendarState.toggle() }

                            transform: Scale {
                                origin.x: clockPill.width / 2
                                origin.y: clockPill.height / 2
                                xScale: clockPill.jellyX
                                yScale: clockPill.jellyY
                            }

                            RowLayout {
                                id: clockContent
                                anchors.centerIn: parent
                                spacing: 10

                                Text {
                                    text: Clock.dayShort
                                    color: Theme.fgDim
                                    font.family: Theme.font
                                    font.pixelSize: 12
                                }
                                Rectangle { width: 1; height: 14; color: Theme.borderSep }
                                Text {
                                    text: Clock.time
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                                Item {
                                    visible: ReminderService.currentAlarm !== null
                                    Layout.preferredWidth: visible ? 24 : 0
                                    Layout.preferredHeight: 28
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰂞"
                                        color: Theme.accent
                                        font.family: Theme.font
                                        font.pixelSize: 22
                                        transformOrigin: Item.Top
                                        SequentialAnimation on rotation {
                                            running: ReminderService.currentAlarm !== null
                                            loops: Animation.Infinite
                                            NumberAnimation { to: 18; duration: 120 }
                                            NumberAnimation { to: -18; duration: 240 }
                                            NumberAnimation { to: 0; duration: 120 }
                                            PauseAnimation { duration: 350 }
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ReminderService.alarmPanelOpen = !ReminderService.alarmPanelOpen
                                    }
                                }
                                Item {
                                    visible: UIState.recording
                                    Layout.preferredWidth: visible ? 16 : 0
                                    Layout.preferredHeight: 28
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 12; height: 12; radius: 6
                                        color: Theme.rose
                                        SequentialAnimation on opacity {
                                            running: UIState.recording
                                            loops: Animation.Infinite
                                            NumberAnimation { to: 0.25; duration: 600 }
                                            NumberAnimation { to: 1; duration: 600 }
                                        }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: UIState.stopRecording() }
                                }
                            }

                        }

                        // ── Carrusel de alertas: centrado en el hueco entre reloj y zona derecha ──
                        AlertCapsule {
                            id: alertCapsule
                            anchors.verticalCenter: parent.verticalCenter

                            readonly property real clockRight: clockPill.x + clockPill.width
                            readonly property real gapW: Math.max(0, rightZone.x - clockRight)

                            // Con alertas ocupa el hueco central; sin ellas queda
                            // como un botón compacto siempre accesible.
                            width: alertCapsule.total > 0
                                ? Math.min(300, Math.max(0, gapW - 16))
                                : alertCapsule.compactWidth
                            x: clockRight + (gapW - width) / 2
                        }

                        // Right zone: volume + battery + RightSidebar button (anclada a la derecha)
                        RowLayout {
                            id: rightZone
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            spacing: 8

                            // 2. Módulos del sistema: cada uno en su propia píldora
                            //    para separar visualmente los paneles.
                            Rectangle {
                                id: sysCapsule
                                implicitWidth: sysRow.implicitWidth
                                implicitHeight: 34
                                color: "transparent"

                                RowLayout {
                                    id: sysRow
                                    anchors.centerIn: parent
                                    spacing: 8

                                    // Batería (tanque de agua animado). Sin píldora
                                    // exterior: solo el tanque, como el resto de iconos.
                                    BatteryCapsule {
                                        visible: System.hasBattery
                                        framed: false
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    // Volumen: clic abre su panel, clic central
                                    // silencia y la rueda ajusta
                                    VolumeCapsule {
                                        state: VolumePanelState
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    // Red, Bluetooth y portapapeles comparten una sola píldora.
                                    Rectangle {
                                        id: netPill
                                        implicitWidth: netRow.implicitWidth + 16
                                        implicitHeight: 34
                                        radius: 17
                                        color: Theme.bgCard
                                        border.width: 1
                                        border.color: (WifiPanelState.open || BluetoothPanelState.open || UIState.clipboardOpen)
                                            ? Theme.borderFocus : Theme.borderCard

                                        RowLayout {
                                            id: netRow
                                            anchors.centerIn: parent
                                            spacing: 9

                                            // Wi-Fi: abre su panel individual con clic
                                            PanelIcon {
                                                framed: false
                                                state: WifiPanelState
                                                icon: System.netType === "ethernet" ? "󰈀"
                                                    : (System.netType === "wifi" ? "󰤨" : "󰤭")
                                                iconColor: System.netType === "offline" ? Theme.fgMute : Theme.accent
                                                iconActiveColor: Theme.foam
                                                active: WifiPanelState.open
                                                Layout.alignment: Qt.AlignVCenter
                                                onClicked: WifiPanelState.toggle()
                                            }

                                            // Bluetooth: abre su panel individual con clic
                                            PanelIcon {
                                                framed: false
                                                state: BluetoothPanelState
                                                icon: System.btAvailable && System.btPowered ? "󰂯" : "󰂲"
                                                iconColor: System.btAvailable && System.btPowered ? Theme.accent : Theme.fgMute
                                                iconActiveColor: Theme.accent
                                                active: BluetoothPanelState.open
                                                Layout.alignment: Qt.AlignVCenter
                                                onClicked: BluetoothPanelState.toggle()
                                            }

                                            Rectangle {
                                                width: 1; height: 14
                                                color: Theme.borderSep
                                                Layout.alignment: Qt.AlignVCenter
                                            }

                                            // Portapapeles dentro de la misma píldora.
                                            // Publica su rectángulo para que el panel caiga debajo.
                                            Item {
                                                property real jellyX: 1
                                                property real jellyY: 1
                                                id: clipIcon
                                                implicitWidth: 26
                                                implicitHeight: 26
                                                Layout.alignment: Qt.AlignVCenter

                                                transform: Scale {
                                                    origin.x: clipIcon.width / 2
                                                    origin.y: clipIcon.height / 2
                                                    xScale: clipIcon.jellyX
                                                    yScale: clipIcon.jellyY
                                                }

                                                function reportRect() {
                                                    const p = clipIcon.mapToGlobal(Qt.point(0, 0))
                                                    UIState.clipboardIconX = p.x + 10
                                                    UIState.clipboardIconY = p.y + 10
                                                    UIState.clipboardIconW = clipIcon.width
                                                    UIState.clipboardIconH = clipIcon.height
                                                }

                                                Component.onCompleted: Qt.callLater(reportRect)
                                                onXChanged: reportRect()
                                                onWidthChanged: reportRect()

                                                Timer {
                                                    interval: 250
                                                    running: true
                                                    repeat: true
                                                    triggeredOnStart: true
                                                    onTriggered: clipIcon.reportRect()
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "󰅇"
                                                    font.family: Theme.font
                                                    font.pixelSize: 15
                                                    color: UIState.clipboardOpen
                                                        ? Theme.accent
                                                        : (clipMa.containsMouse ? Theme.fg : Theme.fgDim)
                                                    Behavior on color { ColorAnimation { duration: 150 } }
                                                }

                                                GummyMouseArea {
                                                    id: clipMa
                                                    anchors.fill: parent
                                                    onClicked: UIState.toggleClipboard()
                                                }
                                            }
                                        }
                                    }

                                    // Engranaje: entrada a RightSidebar con clic
                                    Rectangle {
                                        id: settingsBtn
                                        property real jellyX: 1
                                        property real jellyY: 1
                                        width: 34; height: 34; radius: 17
                                        color: (rightMa.containsMouse || RightSidebarState.visible)
                                            ? Theme.bgCardHover : Theme.bgCard
                                        border.width: 1
                                        border.color: RightSidebarState.visible ? Theme.borderFocus : Theme.borderCard
                                        Behavior on color { ColorAnimation { duration: 150 } }

                                        transform: Scale {
                                            origin.x: settingsBtn.width / 2
                                            origin.y: settingsBtn.height / 2
                                            xScale: settingsBtn.jellyX
                                            yScale: settingsBtn.jellyY
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰒓"
                                            font.family: Theme.font
                                            font.pixelSize: 15
                                            color: (rightMa.containsMouse || RightSidebarState.visible)
                                                ? Theme.accent : Theme.fg
                                            Behavior on color { ColorAnimation { duration: 150 } }
                                        }

                                        GummyMouseArea {
                                            id: rightMa
                                            anchors.fill: parent
                                            onClicked: RightSidebarState.toggle()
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
