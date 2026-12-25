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
    TaskProgress { id: taskProgress }

    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            property var focusOrder: ({})
            property bool draggingTask: false
            property string dragAddress: ""
            property string dragIcon: ""
            property string dragLabel: ""
            property real dragX: 0
            property real dragY: 0
            property int dragWorkspace: -1

            function windowAddress(toplevel) {
                const address = String(toplevel.address || "").replace(/^0x/i, "")
                return /^[0-9a-fA-F]+$/.test(address) ? "0x" + address : ""
            }

            function updateTaskDrag(point) {
                dragX = point.x
                dragY = point.y
                dragWorkspace = -1
                for (let i = 0; i < wsRep.count; i++) {
                    const slot = wsRep.itemAt(i)
                    if (!slot) continue
                    const p = slot.mapFromItem(barContent, point.x, point.y)
                    if (p.x >= 0 && p.x <= slot.width && p.y >= 0 && p.y <= slot.height) {
                        dragWorkspace = slot.wsId
                        break
                    }
                }
            }

            function moveDraggedWindow(workspace, targetAddress) {
                const selector = 'window = "address:' + dragAddress + '"'
                // Una única evaluación conserva el orden de las operaciones.
                // Separar la ventana del árbol anterior y volver a insertarla
                // en el destino hace que dwindle recalcule su tamaño.
                let commands = 'hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "unset", ' + selector + ' }))\n'
                    + 'hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "unset", ' + selector + ' }))\n'
                commands += 'hl.dispatch(hl.dsp.window.pseudo({ action = "unset", ' + selector + ' }))\n'
                    + 'hl.dispatch(hl.dsp.window.float({ action = "set", ' + selector + ' }))\n'
                commands += 'hl.dispatch(hl.dsp.window.move({ workspace = ' + workspace + ', follow = false, ' + selector + ' }))\n'
                if (targetAddress)
                    commands += 'hl.dispatch(hl.dsp.focus({ window = "address:' + targetAddress + '" }))\n'
                commands += 'hl.dispatch(hl.dsp.window.float({ action = "unset", ' + selector + ' }))'
                Quickshell.execDetached(["hyprctl", "eval", commands])
            }

            function finishTaskDrag(globalPoint) {
                if (!/^0x[0-9a-fA-F]+$/.test(dragAddress)) {
                    draggingTask = false
                    dragWorkspace = -1
                    return
                }
                if (dragWorkspace > 0) {
                    moveDraggedWindow(dragWorkspace, "")
                } else if (globalPoint) {
                    // En dwindle, una ventana que llega al espacio se inserta
                    // junto a la ventana enfocada. Sacarla primero también
                    // permite recolocarla dentro del mismo espacio.
                    const windows = Hyprland.toplevels.values
                    let target = null
                    let source = null
                    for (let i = 0; i < windows.length; i++) {
                        const t = windows[i]
                        const ipc = t.lastIpcObject
                        if (windowAddress(t) === dragAddress) { source = t; continue }
                        if (!ipc || !ipc.at || !ipc.size || ipc.floating || !ipc.workspace
                            || ipc.workspace.id !== Hyprland.focusedWorkspace?.id) continue
                        if (globalPoint.x >= ipc.at[0] && globalPoint.x < ipc.at[0] + ipc.size[0]
                            && globalPoint.y >= ipc.at[1] && globalPoint.y < ipc.at[1] + ipc.size[1]) target = t
                    }
                    if (source && target && windowAddress(target)) {
                        const workspace = target.lastIpcObject.workspace.id
                        moveDraggedWindow(workspace, windowAddress(target))
                    }
                }
                draggingTask = false
                dragWorkspace = -1
            }

            function recentWindow(group) {
                let best = null
                let bestTime = -1
                for (let i = 0; i < group.windows.length; i++) {
                    const t = group.windows[i]
                    const time = focusOrder[t.address] || 0
                    if (time > bestTime) { best = t; bestTime = time }
                }
                return best
            }

            // El workspace enfocado usa el único acento de la paleta, igual
            // que el resto de indicadores del shell.
            readonly property color workspaceGold: Theme.accent

            // La barra vive en la capa Overlay, por encima de las ventanas.
            // Si en este monitor hay una ventana en pantalla completa se
            // oculta para no tapar el vídeo; al salir vuelve sola.
            readonly property bool monitorFullscreen: {
                const mon = Hyprland.monitorFor(modelData)
                return !!(mon && mon.activeWorkspace && mon.activeWorkspace.hasFullscreen)
            }
            visible: !monitorFullscreen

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

            // Superficie sin entrada: deja que el gesto original conserve el
            // ratón mientras la miniatura puede salir de la barra.
            PanelWindow {
                screen: win.screen
                visible: win.draggingTask
                color: "transparent"
                anchors.top: true; anchors.bottom: true; anchors.left: true; anchors.right: true
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.namespace: "qs-task-drag-preview"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                mask: Region { x: 0; y: 0; width: 0; height: 0 }

                Rectangle {
                    width: 90; height: 58; radius: 8
                    x: win.dragX + win.margins.left - width / 2
                    y: win.dragY + win.margins.top - height / 2
                    opacity: 0.82
                    color: Theme.bgCard
                    border.color: Theme.accent
                    Image {
                        anchors.centerIn: parent
                        width: 24; height: 24
                        source: win.dragIcon
                        visible: source !== ""
                        smooth: true
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: win.dragIcon === ""
                        text: win.dragLabel
                        color: Theme.fg
                        font.bold: true
                    }
                }
            }

            PanelWindow {
                id: windowPicker
                property var group: null
                property Item sourceItem: null
                property string iconSource: ""
                property bool opened: false
                readonly property real panelWidth: Math.min(520, Math.max(160, pickerRow.implicitWidth + 28), width - 64)
                readonly property real sourceCenter: sourceItem
                    ? sourceItem.mapToItem(barContent, sourceItem.width / 2, 0).x + win.margins.left
                    : width / 2
                screen: win.screen
                visible: opened || pickerFrame.progress > 0
                color: "transparent"
                anchors.top: true; anchors.left: true; anchors.right: true
                margins.top: Theme.barHeight
                implicitHeight: 132
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.namespace: "qs-window-picker"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                mask: Region { item: pickerFrame }

                Item {
                    id: pickerFrame
                    property real progress: 0
                    readonly property real centerX: Math.max(32 + windowPicker.panelWidth / 2,
                        Math.min(windowPicker.width - 32 - windowPicker.panelWidth / 2, windowPicker.sourceCenter))
                    x: centerX - width / 2
                    width: windowPicker.panelWidth * (0.55 + 0.45 * progress)
                    height: 132 * progress

                    DropReveal { target: pickerFrame; open: windowPicker.opened; openMs: 320; closeMs: 220 }
                    ConcaveCorner { x: -r; r: Math.min(22 * pickerFrame.progress, pickerFrame.height); color: Theme.bgShell }
                    ConcaveCorner { x: pickerFrame.width; mirror: true; r: Math.min(22 * pickerFrame.progress, pickerFrame.height); color: Theme.bgShell }
                    Rectangle {
                        anchors.fill: parent
                        color: Theme.bgShell
                        bottomLeftRadius: 22 * pickerFrame.progress
                        bottomRightRadius: bottomLeftRadius
                    }
                    Flickable {
                        x: 14
                        y: 14
                        width: Math.max(0, parent.width - 28)
                        height: Math.max(0, parent.height - 28)
                        opacity: Math.max(0, (pickerFrame.progress - 0.3) / 0.7)
                        enabled: windowPicker.opened
                        contentWidth: pickerRow.implicitWidth
                        contentHeight: height
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: contentWidth > width && !win.draggingTask
                        Row {
                            id: pickerRow
                            spacing: 8
                            Repeater {
                                model: windowPicker.group ? windowPicker.group.windows : []
                                Rectangle {
                                    id: card
                                    required property var modelData
                                    width: 132; height: 100; radius: 7
                                    color: cardMouse.containsMouse ? Theme.bgCardHover : Theme.bgCard
                                    border.color: Theme.borderCard
                                    Rectangle {
                                        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 6 }
                                        height: 62; radius: 5
                                        color: Qt.rgba(Theme.bgShell.r, Theme.bgShell.g, Theme.bgShell.b, 0.65)
                                        Image {
                                            anchors.centerIn: parent
                                            width: 28; height: 28
                                            source: windowPicker.iconSource
                                            smooth: true
                                        }
                                    }
                                    Text {
                                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 7 }
                                        text: card.modelData.wayland && card.modelData.wayland.title
                                            ? card.modelData.wayland.title : (card.modelData.lastIpcObject?.title || windowPicker.group.appId)
                                        color: Theme.fg
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                    MouseArea {
                                        id: cardMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        preventStealing: true
                                        property real startX: 0
                                        property real startY: 0
                                        property bool didDrag: false
                                        function barPoint(mouse) {
                                            const p = cardMouse.mapToItem(pickerFrame, mouse.x, mouse.y)
                                            return Qt.point(pickerFrame.x + p.x - win.margins.left,
                                                            windowPicker.margins.top + p.y - win.margins.top)
                                        }
                                        onPressed: (mouse) => { startX = mouse.x; startY = mouse.y; didDrag = false }
                                        onPositionChanged: (mouse) => {
                                            if (!pressed) return
                                            if (!didDrag && Math.hypot(mouse.x - startX, mouse.y - startY) >= 6) {
                                                didDrag = true
                                                win.dragAddress = win.windowAddress(card.modelData)
                                                win.dragIcon = windowPicker.iconSource
                                                win.dragLabel = String(windowPicker.group.appId).charAt(0).toUpperCase()
                                                win.draggingTask = true
                                                Hyprland.refreshToplevels()
                                            }
                                            if (didDrag) win.updateTaskDrag(barPoint(mouse))
                                        }
                                        onReleased: (mouse) => {
                                            if (!didDrag) return
                                            win.updateTaskDrag(barPoint(mouse))
                                            win.finishTaskDrag(Qt.point(win.screen.x + win.margins.left + win.dragX,
                                                                        win.screen.y + win.margins.top + win.dragY))
                                            windowPicker.opened = false
                                        }
                                        onCanceled: { win.draggingTask = false; win.dragWorkspace = -1 }
                                        onClicked: {
                                            if (didDrag) return
                                            if (card.modelData.wayland) card.modelData.wayland.activate()
                                            windowPicker.opened = false
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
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
                visible: trayMenu.visible || windowPicker.opened
                color: "transparent"
                WlrLayershell.namespace: "qs-tray-catcher"
                WlrLayershell.layer: WlrLayer.Top
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                anchors.top: true; anchors.bottom: true; anchors.left: true; anchors.right: true
                MouseArea {
                    anchors.fill: parent
                    onPressed: { trayMenu.closeAll(); windowPicker.opened = false }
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

            ListModel { id: taskGroupsModel }

            function syncTaskGroups() {
                const groups = win.groupedWindows
                const keys = groups.map(group => String(group.appId).toLowerCase())
                for (let i = taskGroupsModel.count - 1; i >= 0; i--) {
                    if (keys.indexOf(taskGroupsModel.get(i).appKey) === -1)
                        taskGroupsModel.remove(i)
                }
                for (let i = 0; i < keys.length; i++) {
                    let current = -1
                    for (let j = 0; j < taskGroupsModel.count; j++) {
                        if (taskGroupsModel.get(j).appKey === keys[i]) {
                            current = j
                            break
                        }
                    }
                    if (current === -1) taskGroupsModel.insert(i, { appKey: keys[i] })
                    else if (current !== i) taskGroupsModel.move(current, i, 1)
                }
            }

            onGroupedWindowsChanged: syncTaskGroups()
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

            implicitHeight: Theme.barHeight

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
            Component.onCompleted: {
                syncTaskGroups()
                UIState.addLauncherFocusWindow(win)
            }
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

                Rectangle {
                    anchors.fill: parent
                    color: Theme.bgShell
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
                                id: leftSidebarButton
                                icon: System.distroGlyph
                                iconSize: 20
                                iconColor: LeftSidebarState.visible ? Theme.accent : Theme.fg
                                active: LeftSidebarState.visible
                                hoverOnly: true
                                backgroundVisible: false
                                onHoveredChangedByPointer: (hovered) => UIState.setSidebarHovered("left", leftSidebarButton, hovered, true)
                                Component.onDestruction: UIState.setSidebarHovered("left", leftSidebarButton, false, true)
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

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: height / 2
                                                color: Theme.accent
                                                opacity: win.draggingTask && win.dragWorkspace === wsSlot.wsId ? 0.4 : 0
                                                Behavior on opacity { NumberAnimation { duration: 120 } }
                                            }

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
                                id: taskPill
                                readonly property bool hasItems: trayList.contentWidth > 0 || taskList.contentWidth > 0
                                implicitWidth: hasItems ? taskRow.implicitWidth + 16 : 0
                                implicitHeight: 34
                                opacity: hasItems ? 1 : 0
                                Behavior on implicitWidth { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                                Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                                radius: 17
                                color: Theme.bgCard
                                border.width: 1
                                border.color: Theme.borderCard

                                RowLayout {
                                    id: taskRow
                                    anchors.left: parent.left
                                    anchors.leftMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6

                                    ListView {
                                        id: trayList
                                        Layout.preferredWidth: Math.max(0, contentWidth - 6)
                                        Layout.preferredHeight: 24
                                        orientation: ListView.Horizontal
                                        interactive: false
                                        model: SystemTray.items
                                        add: Transition {
                                            NumberAnimation { property: "width"; from: 0; duration: 360; easing.type: Easing.InOutCubic }
                                            NumberAnimation { property: "opacity"; from: 0; duration: 360; easing.type: Easing.InOutCubic }
                                            NumberAnimation { property: "scale"; from: 0.75; duration: 360; easing.type: Easing.InOutCubic }
                                        }
                                        remove: Transition {
                                            NumberAnimation { property: "width"; to: 0; duration: 360; easing.type: Easing.InOutCubic }
                                            NumberAnimation { property: "opacity"; to: 0; duration: 360; easing.type: Easing.InOutCubic }
                                            NumberAnimation { property: "scale"; to: 0.75; duration: 360; easing.type: Easing.InOutCubic }
                                        }
                                        delegate: Item {
                                            id: traySlot
                                            required property SystemTrayItem modelData
                                            required property int index
                                            property string iconSource: ""
                                            property string itemId: ""
                                            readonly property bool shown: modelData && !isDuplicate && modelData.icon !== "" && !win.groupForTray(modelData)
                                            Component.onCompleted: {
                                                iconSource = modelData.icon
                                                itemId = modelData.id
                                            }
                                            Connections {
                                                target: traySlot.modelData
                                                function onIconChanged() { traySlot.iconSource = traySlot.modelData.icon }
                                            }
                                            readonly property bool isDuplicate: {
                                                const items = SystemTray.items.values
                                                if (!modelData) return false
                                                for (let i = 0; i < Math.min(index, items.length); i++) {
                                                    if (items[i].id === modelData.id) return true
                                                }
                                                return false
                                            }
                                            width: shown ? 30 : 0
                                            height: 24
                                            opacity: shown ? 1 : 0
                                            scale: shown ? 1 : 0.75
                                            Behavior on width { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                                            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                                            Behavior on scale { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }

                                            Rectangle {
                                                property real jellyX: 1
                                                property real jellyY: 1
                                                id: trayItem
                                                readonly property SystemTrayItem modelData: traySlot.modelData
                                                width: 24; height: 24; radius: 12
                                                color: trayMa.containsMouse ? Theme.bgCardHover : "transparent"

                                                TaskProgressIndicator {
                                                    anchors.bottom: parent.bottom
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    progress: taskProgress.lookup([traySlot.itemId])
                                                }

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
                                                    source: traySlot.iconSource
                                                    smooth: true
                                                }
                                                GummyMouseArea {
                                                    id: trayMa
                                                    anchors.fill: parent
                                                    enabled: traySlot.modelData !== null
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
                                    }

                                    ListView {
                                        id: taskList
                                        Layout.preferredWidth: Math.max(0, contentWidth - 6)
                                        Layout.preferredHeight: 24
                                        orientation: ListView.Horizontal
                                        interactive: false
                                        model: taskGroupsModel
                                        add: Transition {
                                            NumberAnimation { property: "width"; from: 0; duration: 360; easing.type: Easing.InOutCubic }
                                            NumberAnimation { property: "opacity"; from: 0; duration: 360; easing.type: Easing.InOutCubic }
                                            NumberAnimation { property: "scale"; from: 0.75; duration: 360; easing.type: Easing.InOutCubic }
                                        }
                                        remove: Transition {
                                            NumberAnimation { property: "width"; to: 0; duration: 360; easing.type: Easing.InOutCubic }
                                            NumberAnimation { property: "opacity"; to: 0; duration: 360; easing.type: Easing.InOutCubic }
                                            NumberAnimation { property: "scale"; to: 0.75; duration: 360; easing.type: Easing.InOutCubic }
                                        }
                                        delegate: Item {
                                            id: taskSlot
                                            required property string appKey
                                            property var group: null

                                            function refreshGroup() {
                                                const match = win.groupedWindows.find(group => String(group.appId).toLowerCase() === appKey)
                                                if (match) taskSlot.group = match
                                            }

                                            Component.onCompleted: refreshGroup()
                                            Connections {
                                                target: win
                                                function onGroupedWindowsChanged() { taskSlot.refreshGroup() }
                                            }
                                            width: 30
                                            height: 24
                                            Rectangle {
                                                property real jellyX: 1
                                                property real jellyY: 1
                                                id: taskItem
                                                property var group: taskSlot.group || ({ appId: "", windows: [] })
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

                                                readonly property var progress: {
                                                    const ids = [group.appId]
                                                    for (let i = 0; i < group.windows.length; i++) {
                                                        const ipc = group.windows[i].lastIpcObject
                                                        if (ipc) ids.push(ipc.class, ipc.initialClass)
                                                    }
                                                    if (tray) ids.push(tray.id)
                                                    return taskProgress.lookup(ids)
                                                }

                                                TaskProgressIndicator {
                                                    anchors.bottom: parent.bottom
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    progress: taskItem.progress
                                                }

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
                                                    visible: taskItem.groupActive && taskItem.progress === null
                                                    anchors.bottom: parent.bottom
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    anchors.bottomMargin: 1
                                                    width: 4; height: 4; radius: 2
                                                    color: Theme.accent
                                                }

                                                Rectangle {
                                                    id: taskBadge
                                                    visible: taskItem.group && taskItem.group.windows.length > 1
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
                                                        text: taskItem.group ? taskItem.group.windows.length : ""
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
                                                    property real startX: 0
                                                    property real startY: 0
                                                    property bool didDrag: false
                                                    onPressed: (mouse) => {
                                                        startX = mouse.x
                                                        startY = mouse.y
                                                        didDrag = false
                                                    }
                                                    onPositionChanged: (mouse) => {
                                                        if (!(pressedButtons & Qt.LeftButton)) return
                                                        if (group.windows.length > 1) return
                                                        if (!didDrag && Math.hypot(mouse.x - startX, mouse.y - startY) >= 6) {
                                                            const target = win.recentWindow(group)
                                                            if (!target) return
                                                            didDrag = true
                                                            win.dragAddress = win.windowAddress(target)
                                                            win.dragIcon = taskItem.iconName ? Quickshell.iconPath(taskItem.iconName) : ""
                                                            win.dragLabel = String(group.appId).charAt(0).toUpperCase()
                                                            win.draggingTask = true
                                                            Hyprland.refreshToplevels()
                                                        }
                                                        if (didDrag) win.updateTaskDrag(taskMa.mapToItem(barContent, mouse.x, mouse.y))
                                                    }
                                                    onReleased: (mouse) => {
                                                        if (!didDrag) return
                                                        win.updateTaskDrag(taskMa.mapToItem(barContent, mouse.x, mouse.y))
                                                        win.finishTaskDrag(Qt.point(win.screen.x + win.margins.left + win.dragX,
                                                                                    win.screen.y + win.margins.top + win.dragY))
                                                    }
                                                    onCanceled: {
                                                        win.draggingTask = false
                                                        win.dragWorkspace = -1
                                                    }
                                                    onClicked: (mouse) => {
                                                        if (didDrag) return
                                                        if (mouse.button === Qt.RightButton) {
                                                            trayMenu.openFor(taskItem.tray && taskItem.tray.hasMenu
                                                                ? taskItem.tray.menu : null, taskItem, group)
                                                            return
                                                        }
                                                        if (mouse.button === Qt.MiddleButton) {
                                                            if (taskItem.tray) taskItem.tray.secondaryActivate()
                                                            return
                                                        }
                                                        if (group.windows.length > 1) {
                                                            if (windowPicker.opened && windowPicker.sourceItem === taskItem) {
                                                                windowPicker.opened = false
                                                            } else {
                                                                trayMenu.closeAll()
                                                                windowPicker.group = group
                                                                windowPicker.sourceItem = taskItem
                                                                windowPicker.iconSource = taskItem.iconName ? Quickshell.iconPath(taskItem.iconName) : ""
                                                                windowPicker.opened = true
                                                            }
                                                            return
                                                        }
                                                        const best = win.recentWindow(group)
                                                        if (best && best.wayland) best.wayland.activate()
                                                    }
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
                            anchors.verticalCenter: parent.verticalCenter
                            x: (parent.width - (clockContent.implicitWidth - dndIndicator.Layout.preferredWidth + 28)) / 2
                            clip: true

                            GummyMouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.NoButton
                                onEntered: UIState.enterBarPanel("calendar")
                                onExited: UIState.leaveBarPanel("calendar")
                            }

                            transform: Scale {
                                origin.x: clockPill.width / 2
                                origin.y: clockPill.height / 2
                                xScale: clockPill.jellyX
                                yScale: clockPill.jellyY
                            }

                            RowLayout {
                                id: clockContent
                                anchors.left: parent.left
                                anchors.leftMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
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
                                    id: dndIndicator
                                    Layout.preferredWidth: UIState.dnd ? 18 : 0
                                    Layout.preferredHeight: 28
                                    opacity: UIState.dnd ? 1 : 0
                                    scale: UIState.dnd ? 1 : 0.75
                                    Behavior on Layout.preferredWidth { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                                    Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                                    Behavior on scale { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰂛"
                                        color: Theme.accent
                                        font.family: Theme.font
                                        font.pixelSize: 16
                                    }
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

                                    // Volumen: hover abre el panel, clic central
                                    // silencia y la rueda ajusta
                                    VolumeCapsule {
                                        state: VolumePanelState
                                        onHovered: UIState.enterBarPanel("volume")
                                        onUnhovered: UIState.leaveBarPanel("volume")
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

                                            // Wi-Fi
                                            PanelIcon {
                                                framed: false
                                                state: WifiPanelState
                                                clickEnabled: false
                                                onHovered: UIState.enterBarPanel("wifi")
                                                onUnhovered: UIState.leaveBarPanel("wifi")
                                                icon: System.netType === "ethernet" ? "󰈀"
                                                    : (System.netType === "wifi" ? "󰤨" : "󰤭")
                                                iconColor: System.netType === "offline" ? Theme.fgMute : Theme.accent
                                                iconActiveColor: Theme.foam
                                                active: WifiPanelState.open
                                                Layout.alignment: Qt.AlignVCenter
                                            }

                                            PanelIcon {
                                                visible: System.vpnActive
                                                framed: false
                                                state: VpnPanelState
                                                icon: "󰒃"
                                                iconColor: Theme.accent
                                                active: VpnPanelState.open
                                                clickEnabled: false
                                                onHovered: UIState.enterBarPanel("vpn")
                                                onUnhovered: UIState.leaveBarPanel("vpn")
                                                Layout.alignment: Qt.AlignVCenter

                                                Text {
                                                    anchors.centerIn: parent
                                                    anchors.verticalCenterOffset: 1
                                                    text: "VPN"
                                                    color: Theme.accent
                                                    font.family: Theme.font
                                                    font.pixelSize: 5
                                                    font.bold: true
                                                }
                                            }

                                            // Bluetooth
                                            PanelIcon {
                                                framed: false
                                                state: BluetoothPanelState
                                                clickEnabled: false
                                                onHovered: UIState.enterBarPanel("bluetooth")
                                                onUnhovered: UIState.leaveBarPanel("bluetooth")
                                                icon: System.btAvailable && System.btPowered ? "󰂯" : "󰂲"
                                                iconColor: System.btAvailable && System.btPowered ? Theme.accent : Theme.fgMute
                                                iconActiveColor: Theme.accent
                                                active: BluetoothPanelState.open
                                                Layout.alignment: Qt.AlignVCenter
                                            }

                                            Rectangle {
                                                width: 1; height: 14
                                                color: Theme.borderSep
                                                Layout.alignment: Qt.AlignVCenter
                                            }

                                            // Portapapeles dentro de la misma píldora.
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
                                                    acceptedButtons: Qt.NoButton
                                                    onEntered: UIState.enterBarPanel("clipboard")
                                                    onExited: UIState.leaveBarPanel("clipboard")
                                                }
                                            }

                                            Text {
                                                visible: System.keyboardLayoutShort !== ""
                                                text: System.keyboardLayoutShort
                                                color: Theme.fg
                                                font.family: Theme.font
                                                font.pixelSize: Theme.fontSm
                                                font.bold: true
                                                Layout.alignment: Qt.AlignVCenter
                                            }
                                        }
                                    }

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
                                            acceptedButtons: Qt.NoButton
                                            onEntered: UIState.setSidebarHovered("right", settingsBtn, true, true)
                                            onExited: UIState.setSidebarHovered("right", settingsBtn, false, true)
                                        }
                                        Component.onDestruction: UIState.setSidebarHovered("right", settingsBtn, false, true)
                                    }
                                }
                            }
                        }

                }
            }
        }
    }
}
