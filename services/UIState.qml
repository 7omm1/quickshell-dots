pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import QtCore

Singleton {
    id: root

    property var voiceActivity: ({})
    property bool voiceFresh: false
    readonly property bool voiceListening: voiceActivity.phase === "listening" && voiceFresh
    readonly property var voiceBands: voiceListening ? (voiceActivity.bands || []) : []
    property string voiceUid: ""
    property bool voiceDirectoryReady: false
    readonly property string voiceDirectory: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp")
        + "/quickshell-voice-" + voiceUid

    function updateVoiceActivity() {
        try { root.voiceActivity = JSON.parse(voiceActivityFile.text()) }
        catch (e) { root.voiceActivity = ({}) }
        if (!root.voiceActivity || typeof root.voiceActivity !== "object") root.voiceActivity = ({})
        const remaining = Math.min(2000, (Number(root.voiceActivity.updated) || 0) * 1000 + 2000 - Date.now())
        root.voiceFresh = remaining > 0
        voiceExpiry.stop()
        if (root.voiceFresh && root.voiceActivity.phase === "listening") {
            voiceExpiry.interval = Math.max(1, Math.ceil(remaining))
            voiceExpiry.start()
        }
    }

    Process {
        id: voiceUidQuery
        command: ["id", "-u"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.voiceUid = (text || "").trim()
                if (root.voiceUid !== "") voiceDirectoryInit.running = true
            }
        }
    }
    Process {
        id: voiceDirectoryInit
        command: ["mkdir", "-p", "-m", "700", root.voiceDirectory]
        onExited: function(code) { root.voiceDirectoryReady = code === 0 }
    }
    FileView {
        id: voiceActivityFile
        path: root.voiceDirectoryReady ? root.voiceDirectory + "/state.json" : ""
        preload: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.updateVoiceActivity()
        onLoadFailed: {
            root.voiceActivity = ({})
            root.voiceFresh = false
            voiceExpiry.stop()
        }
    }
    Timer {
        id: voiceExpiry
        onTriggered: root.voiceFresh = false
    }

    // ═══ Visibilidad de paneles (independientes entre sí) ═══
    property bool leftOpen:       false
    property bool rightOpen:      false
    property bool launcherOpen:   false
    property var launcherBottomScreen: null
    property bool launcherBottomTriggerHovered: false
    property bool launcherHoverManaged: false
    readonly property bool calendarOpen: barPanel === "calendar"
    property string barPanel: ""
    property var barPopoutGeometry: ({})
    property var alertPanelGeometry: ({})
    property var osdGeometry: ({})
    property var leftPanelGeometry: ({})
    property var rightSidebarGeometry: ({})
    property int leftSelectedTab: 1
    readonly property var leftEdgeTabs: [
        { icon: "󰍛", label: "Sistema", height: systemTabMetrics.advanceWidth + 14 },
        { icon: "󰝚", label: "Música", height: musicTabMetrics.advanceWidth + 14 },
        { icon: "󰖙", label: "Clima", height: weatherTabMetrics.advanceWidth + 14 },
        { icon: "󰸉", label: "Wallpaper", height: wallpaperTabMetrics.advanceWidth + 14 },
        { icon: "󰗊", label: "Traducir", height: translateTabMetrics.advanceWidth + 14 }
    ]
    readonly property real leftEdgeTabsHeight: leftEdgeTabs.reduce((total, tab) => total + tab.height, 0)
    function leftEdgeTabsTop(screenHeight) {
        return Math.max(Theme.barHeight + 22, (screenHeight - leftEdgeTabsHeight) / 2)
    }

    TextMetrics { id: systemTabMetrics; font.family: Theme.font; font.pixelSize: 11; font.bold: true; text: "󰍛 Sistema" }
    TextMetrics { id: musicTabMetrics; font.family: Theme.font; font.pixelSize: 11; font.bold: true; text: "󰝚 Música" }
    TextMetrics { id: weatherTabMetrics; font.family: Theme.font; font.pixelSize: 11; font.bold: true; text: "󰖙 Clima" }
    TextMetrics { id: wallpaperTabMetrics; font.family: Theme.font; font.pixelSize: 11; font.bold: true; text: "󰸉 Wallpaper" }
    TextMetrics { id: translateTabMetrics; font.family: Theme.font; font.pixelSize: 11; font.bold: true; text: "󰗊 Traducir" }

    function setBarPopoutGeometry(name, geometry) {
        const updated = Object.assign({}, barPopoutGeometry)
        if (geometry) updated[name] = geometry
        else delete updated[name]
        barPopoutGeometry = updated
    }

    function setLeftPanelGeometry(name, geometry) {
        const updated = Object.assign({}, leftPanelGeometry)
        if (geometry) updated[name] = geometry
        else delete updated[name]
        leftPanelGeometry = updated
    }

    function setRightSidebarGeometry(name, geometry) {
        const updated = Object.assign({}, rightSidebarGeometry)
        if (geometry) updated[name] = geometry
        else delete updated[name]
        rightSidebarGeometry = updated
    }

    function setOsdGeometry(name, geometry) {
        const updated = Object.assign({}, osdGeometry)
        if (geometry) updated[name] = geometry
        else delete updated[name]
        osdGeometry = updated
    }

    function setAlertPanelGeometry(name, geometry) {
        const updated = Object.assign({}, alertPanelGeometry)
        if (geometry) updated[name] = geometry
        else delete updated[name]
        alertPanelGeometry = updated
    }
    readonly property bool clipboardOpen: barPanel === "clipboard"

    property string hoveredBarPanel: ""
    property var leftSidebarHoverSources: []
    property var rightSidebarHoverSources: []
    property bool leftSidebarHoverManaged: false
    property bool rightSidebarHoverManaged: false

    function setSidebarHovered(side, source, hovered, trigger) {
        const sources = side === "left" ? leftSidebarHoverSources : rightSidebarHoverSources
        const next = sources.filter(item => item !== source)
        if (hovered) next.push(source)
        if (side === "left") leftSidebarHoverSources = next
        else rightSidebarHoverSources = next

        if (trigger) {
            const timer = side === "left" ? leftSidebarOpenDelay : rightSidebarOpenDelay
            if (hovered) timer.restart()
            else timer.stop()
        }
    }

    Timer {
        id: leftSidebarOpenDelay
        interval: 175
        onTriggered: {
            root.leftSidebarHoverManaged = true
            root.leftOpen = true
        }
    }
    Timer {
        id: rightSidebarOpenDelay
        interval: 175
        onTriggered: {
            root.rightSidebarHoverManaged = true
            root.rightOpen = true
            root.unreadCount = 0
        }
    }
    Timer {
        interval: 250
        running: root.leftOpen && root.leftSidebarHoverManaged && root.leftSidebarHoverSources.length === 0
        onTriggered: { root.leftOpen = false; root.leftSidebarHoverManaged = false }
    }
    Timer {
        interval: 250
        running: root.rightOpen && root.rightSidebarHoverManaged && root.rightSidebarHoverSources.length === 0
        onTriggered: { root.rightOpen = false; root.rightSidebarHoverManaged = false }
    }

    function enterBarPanel(name) {
        hoveredBarPanel = name
        if (barPanel !== name) barHoverDelay.restart()
    }

    function leaveBarPanel(name) {
        if (hoveredBarPanel !== name) return
        hoveredBarPanel = ""
        barHoverDelay.stop()
    }

    Timer {
        id: barHoverDelay
        interval: root.barPanel === "" ? 175 : 85
        onTriggered: {
            if (root.hoveredBarPanel !== "") root.barPanel = root.hoveredBarPanel
        }
    }
    // Verdadero si cualquier panel está abierto. Lo usa el capturador de
    // clics externos para cerrarlos todos de golpe.
    readonly property bool anyPanelOpen: leftOpen || rightOpen
        || launcherOpen
        || barPanel !== ""
        || ReminderService.alarmPanelOpen

    // ═══ Pantallas reales (sin monitores virtuales HEADLESS) ═══
    // Todos los paneles UI deben usar este listado para que los popups
    // no aparezcan en el monitor virtual de grabación y queden grabados.
    property var realScreens: []
    function updateRealScreens() {
        const result = []
        for (const s of Quickshell.screens) {
            if (!s.name.startsWith("HEADLESS")) result.push(s)
        }
        if (result.length === realScreens.length
                && result.every((screen, i) => screen === realScreens[i])) return
        realScreens = result
    }
    Component.onCompleted: {
        updateRealScreens()
        if (nightLightPrefs.enabled) {
            nightLight = true
            nightLightProcess.running = true
        }
        nightLightRefresh.restart()
    }
    Connections {
        target: Quickshell
        function onScreensChanged() { root.updateRealScreens() }
    }

    // ═══ Quick control states ═══
    property bool dnd:        false
    property bool nightLight: false
    property bool recording:  false
    property bool keepAwake:  false
    property int nightLightRevision: 0

    Settings {
        id: nightLightPrefs
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/quickshell-night-light.ini"
        property bool enabled: false
        property int temperature: 3500
    }

    readonly property int nightLightTemperature: nightLightPrefs.temperature

    function setNightLightTemperature(value) {
        nightLightPrefs.temperature = Math.max(1000, Math.min(6500, Math.round(value)))
        if (nightLight)
            runCmd("hyprctl hyprsunset temperature " + nightLightPrefs.temperature)
    }

    Process {
        id: nightLightQuery
        property int revision: 0
        command: ["pgrep", "-x", "hyprsunset"]
        onExited: function(code) {
            if (revision === root.nightLightRevision) {
                root.nightLight = code === 0
                nightLightPrefs.enabled = root.nightLight
            }
        }
    }

    Process {
        id: nightLightProcess
        command: ["bash", "-c", 'pgrep -x hyprsunset >/dev/null || exec hyprsunset -t "$1"',
                  "bash", String(nightLightPrefs.temperature)]
        onExited: nightLightRefresh.restart()
    }

    Process {
        id: nightLightStop
        command: ["pkill", "-x", "hyprsunset"]
        onExited: nightLightRefresh.restart()
    }

    Timer {
        id: nightLightRefresh
        interval: 300
        onTriggered: {
            if (nightLightQuery.running || nightLightStop.running) {
                restart()
                return
            }
            nightLightQuery.revision = root.nightLightRevision
            nightLightQuery.running = true
        }
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: nightLightRefresh.restart()
    }

    // Toasts flotantes clásicos. Desactivados: las notificaciones se muestran
    // en el carrusel de la barra (AlertCapsule) y en el Centro de alertas.
    property bool notifPopups: false

    // ═══ Subpanel activo en RightSidebar ("none" | "wifi" | "bt" | "notifs") ═══
    property string activeSubpanel: "none"

    // ═══ Herramientas del RightSidebar: "" | printers | accessibility | projection | cast ═══
    property string toolDialog: ""

    function toggleTool(name) {
        toolDialog = (toolDialog === name) ? "" : name
        if (toolDialog !== "") {
            recordDialog = false
            captureDialog = false
        }
    }

    // ═══ Notification history for control center ═══
    property var notifHistory: []
    property int unreadCount:  0

    // ═══ Cierre total ═══
    // Los paneles son independientes y pueden estar abiertos a la vez; esta
    // función solo se usa para acciones que requieren despejar la pantalla
    // (grabar, capturar, cerrar sesión...).
    function closeAll() {
        leftSidebarOpenDelay.stop()
        rightSidebarOpenDelay.stop()
        leftSidebarHoverManaged = false
        rightSidebarHoverManaged = false
        leftOpen      = false
        rightOpen     = false
        launcherOpen  = false
        barHoverDelay.stop()
        barPanel = ""
        ReminderService.alarmPanelOpen = false
    }

    // ═══ Apertura independiente ═══
    // Cada panel se abre y cierra por su cuenta: abrir uno no cierra los demás.
    function toggleLeft() {
        leftOpen = !leftOpen
    }

    function toggleRight() {
        rightOpen = !rightOpen
        if (rightOpen) unreadCount = 0
    }

    function toggleCalendar() {
        barPanel = calendarOpen ? "" : "calendar"
    }

    function toggleClipboard() {
        barPanel = clipboardOpen ? "" : "clipboard"
    }

    function closeClipboard() {
        if (clipboardOpen) barPanel = ""
    }

    // ═══ Notification history ═══
    function pushNotification(appName, summary, body) {
        const now = Qt.formatDateTime(new Date(), "HH:mm")
        const item = {
            appName: appName || "Sistema",
            summary: summary || "Notificación",
            body:    body || "",
            time:    now
        }
        let copy = notifHistory.slice(0, 29)
        copy.unshift(item)
        notifHistory = copy
        if (!rightOpen) unreadCount++
    }

    function clearNotifications() {
        notifHistory = []
        unreadCount = 0
    }

    // ═══ Quick controls with real commands ═══
    function toggleDnd() {
        dnd = !dnd
    }

    function toggleNightLight() {
        nightLightRevision++
        nightLight = !nightLight
        nightLightPrefs.enabled = nightLight
        if (nightLight) nightLightProcess.running = true
        else nightLightStop.running = true
        nightLightRefresh.restart()
    }

    // Mantener el equipo despierto: detiene un idle daemon (hypridle/swayidle,
    // si existiera) y sostiene un inhibidor de logind que bloquea suspensión
    // e inactividad mientras el toggle esté activo.
    function toggleKeepAwake() {
        keepAwake = !keepAwake
        if (keepAwake) {
            runCmd('pkill -x hypridle 2>/dev/null; pkill -x swayidle 2>/dev/null; '
                 + 'nohup systemd-inhibit --what=sleep:idle sleep infinity >/dev/null 2>&1 & true')
        } else {
            runCmd("pkill -f 'systemd-inhibit --what=sleep:idle' 2>/dev/null; "
                 + "systemctl --user start hypridle.service 2>/dev/null; true")
        }
    }

    function toggleRecording() {
        if (recording) {
            stopRecording()
        } else if (recordDialog) {
            recordDialog = false
        } else {
            // Keep hover management when the selector opens inside the sidebar.
            if (!rightOpen) closeAll()
            rightOpen = true
            recordDialog = true
            captureDialog = false
            toolDialog = ""
        }
    }

    // ═══ Captura de pantalla: pantalla completa / región / mano alzada ═══
    property bool captureDialog: false
    property bool freehandCapture: false

    function toggleCaptureDialog() {
        const next = !captureDialog
        if (!rightOpen) closeAll()
        rightOpen = true
        captureDialog = next
        if (next) {
            recordDialog = false
            toolDialog = ""
        }
    }

    function closeCaptureDialog() {
        captureDialog = false
    }

    function captureFullScreen() {
        captureDialog = false
        closeAll()
        runCmd('sleep 0.35; grim - | swappy -f -')
    }

    function captureRegion() {
        captureDialog = false
        closeAll()
        runCmd('sleep 0.35; geometry=$(slurp) || exit; sleep 0.2; grim -g "$geometry" - | swappy -f -')
    }

    function startFreehandCapture() {
        captureDialog = false
        closeAll()
        freehandCapture = true
    }

    function finishFreehandCapture(gx, gy, w, h) {
        freehandCapture = false
        const x = Math.round(gx)
        const y = Math.round(gy)
        const cw = Math.round(w)
        const ch = Math.round(h)
        if (cw < 4 || ch < 4) return
        runCmd('sleep 0.35; grim -g "' + x + ',' + y + ' ' + cw + 'x' + ch + '" - | swappy -f -')
    }

    // ═══ Cerrar sesión (vuelve al greeter / SDDM) ═══
    function logout() {
        closeAll()
        runCmd('hyprctl eval \'hl.dispatch(hl.dsp.exit())\' 2>/dev/null '
             + '|| loginctl terminate-session "$XDG_SESSION_ID" 2>/dev/null '
             + '|| pkill -TERM -u "$USER" Hyprland 2>/dev/null')
    }

    // ═══ Grabación de pantalla, región o ventana ═══

    property bool recordDialog: false
    property string recordToken: ""

    function startRecording(mode, screen, cursor, desktopAudio, microphone, fps, quality, format) {
        if (recording) return
        recordDialog = false
        recording = true
        recordToken = String(Date.now())
        recordStartup.restart()
        Quickshell.execDetached(["bash", Quickshell.shellDir + "/scripts/record.sh", mode,
                              screen, cursor ? "yes" : "no", desktopAudio ? "yes" : "no",
                              microphone ? "yes" : "no", String(fps), quality, format, recordToken])
    }

    function stopRecording() {
        if (recording && recordToken !== "") {
            Quickshell.execDetached(["bash", Quickshell.shellDir + "/scripts/record.sh", "stop", recordToken])
        }
    }

    FileView {
        path: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/qs-record-process"
        watchChanges: true
        preload: true
        printErrors: false
        onFileChanged: {
            reload()
            recordRefresh.restart()
        }
    }

    // Allow the detached helper to publish its token before accepting an empty status.
    Timer {
        id: recordStartup
        interval: 3000
        onTriggered: recordRefresh.restart()
    }

    Timer {
        id: recordRefresh
        interval: 60
        onTriggered: {
            if (recordQuery.running) restart()
            else recordQuery.running = true
        }
    }

    Process {
        id: recordQuery
        command: ["bash", Quickshell.shellDir + "/scripts/record.sh", "status"]
        stdout: StdioCollector { id: recordStatus }
        onExited: function(code) {
            if (code !== 0 || recordRefresh.running) return
            const token = recordStatus.text.trim()
            if (recordStartup.running && token !== root.recordToken) return
            recordStartup.stop()
            root.recordToken = token
            root.recording = token !== ""
        }
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: recordRefresh.restart()
    }

    // ═══ Toggle subpanel (wifi/bt/notifs) with auto-collapse ═══
    function toggleSubpanel(name) {
        activeSubpanel = (activeSubpanel === name) ? "none" : name
    }

    // ═══ Fire-and-forget command execution ═══
    function runCmd(cmd) {
        Quickshell.execDetached(["bash", "-c", cmd])
    }
}
