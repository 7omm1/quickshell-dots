pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

Singleton {
    id: root

    // ═══ Visibilidad de paneles (independientes entre sí) ═══
    property bool leftOpen:       false
    property bool rightOpen:      false
    property bool launcherOpen:   false
    property bool calendarOpen:   false
    property bool clipboardOpen:  false
    // Rectángulo global del icono de portapapeles en la barra.
    property real clipboardIconX: 0
    property real clipboardIconY: 0
    property real clipboardIconW: 0
    property real clipboardIconH: 0
    // Centro global de la caja de búsqueda; el panel de resultados cae debajo.
    property real launcherAnchorX: 0

    // Ventanas que deben conservar el foco (barra + panel de resultados)
    // mientras el buscador está abierto. HyprlandFocusGrab las usa para que
    // el teclado siga llegando a la caja y para detectar clics fuera.
    property var launcherFocusWindows: []

    function addLauncherFocusWindow(w) {
        if (!w || launcherFocusWindows.indexOf(w) !== -1) return
        const copy = launcherFocusWindows.slice()
        copy.push(w)
        launcherFocusWindows = copy
    }

    function removeLauncherFocusWindow(w) {
        const i = launcherFocusWindows.indexOf(w)
        if (i === -1) return
        const copy = launcherFocusWindows.slice()
        copy.splice(i, 1)
        launcherFocusWindows = copy
    }

    // Verdadero si cualquier panel está abierto. Lo usa el capturador de
    // clics externos para cerrarlos todos de golpe.
    readonly property bool anyPanelOpen: leftOpen || rightOpen
        || launcherOpen || calendarOpen || clipboardOpen
        || WifiPanelState.open || BluetoothPanelState.open
        || VolumePanelState.open || BatteryPanelState.open
        || AlertCenter.open || ReminderService.alarmPanelOpen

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
    Component.onCompleted: updateRealScreens()
    Connections {
        target: Quickshell
        function onScreensChanged() { root.updateRealScreens() }
    }

    // ═══ Quick control states ═══
    property bool dnd:        false
    property bool nightLight: false
    property bool recording:  false
    property bool keepAwake:  false

    // ═══ Grabación de ventana en segundo plano (monitor virtual) ═══
    property bool   windowRecording:    false
    property bool   stopPending:        false
    property string windowRecAddr:      ""
    property string windowRecOutput:    ""
    property string windowRecToken:     ""
    property var    windowRecToplevel:  null
    property bool   windowPreviewSignaled: false   // true cuando ScreencopyView ya pintó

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
        leftOpen      = false
        rightOpen     = false
        launcherOpen  = false
        calendarOpen  = false
        clipboardOpen = false
        BatteryPanelState.hide()
        WifiPanelState.hide()
        BluetoothPanelState.hide()
        VolumePanelState.hide()
        AlertCenter.hide()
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

    function toggleLauncher() {
        launcherOpen = !launcherOpen
    }

    function toggleCalendar() {
        calendarOpen = !calendarOpen
    }

    function toggleClipboard() {
        clipboardOpen = !clipboardOpen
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
        nightLight = !nightLight
        const cmd = nightLight ? "hyprsunset -t 3500" : "pkill -x hyprsunset"
        runCmd(cmd)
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
            // El selector vive DENTRO del panel derecho, desplegado bajo el
            // botón "Grabar" (RecordWindow ya no es una ventana flotante).
            closeAll()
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
        closeAll()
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
        runCmd('sleep 0.35; grim -g "$(slurp)" - | swappy -f -')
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

    // ═══ Grabación de pantalla (scripts/record.sh + wf-recorder) ═══

    property bool recordDialog: false

    function startRecording(mode) {
        recordDialog = false
        stopPending = false
        stopHideTimer.stop()
        windowRecording = false
        windowRecAddr = ""
        windowRecOutput = ""
        windowRecToplevel = null
        if (mode === "window") {
            // Token de sesión: permite cancelar un arranque aún pendiente sin
            // que un marcador viejo cancele la siguiente grabación.
            windowRecording = true
            windowRecToken = String(Date.now())
            runCmd('rm -f ~/.cache/qs-record-cancel; bash ~/.config/quickshell/scripts/record.sh window ' + windowRecToken)
            recording = true
            return
        }
        windowRecToken = ""
        recording = true
        runCmd('bash ~/.config/quickshell/scripts/record.sh ' + mode)
    }

    function startRecordingWindow(addr) {
        recordDialog = false
        stopPending = false
        stopHideTimer.stop()
        windowRecAddr = addr
        windowRecToplevel = findToplevel(addr)
        windowRecOutput = ""
        windowRecording = true
        recording = true
        windowPreviewSignaled = false
        windowRecToken = String(Date.now())
        // Quita un cancel pendiente de una sesión anterior y arranca.
        runCmd('rm -f ~/.cache/qs-record-cancel; bash ~/.config/quickshell/scripts/record.sh winaddr ' + addr + ' ' + windowRecToken)
    }

    function stopRecording() {
        recording = false
        stopPending = true
        // En grabación de ventana dejamos que el script detenga wf-recorder
        // antes de ocultar la superficie; así no se cuelan frames negros.
        if (!windowRecording) {
            windowRecAddr = ""
            windowRecOutput = ""
            windowRecToplevel = null
        }
        stopHideTimer.restart()
        const tok = windowRecToken !== "" ? windowRecToken : "stop"
        runCmd('printf %s ' + tok + ' > ~/.cache/qs-record-cancel; bash ~/.config/quickshell/scripts/record.sh stop')
    }

    Timer {
        id: stopHideTimer
        interval: 6000
        onTriggered: {
            if (stopPending && !recording) {
                stopPending = false
                windowRecording = false
                windowRecAddr = ""
                windowRecOutput = ""
                windowRecToken = ""
                windowRecToplevel = null
            }
        }
    }

    // Dirección de hyprctl ("0x…") → objeto HyprlandToplevel de Quickshell
    function findToplevel(addr) {
        const want = String(addr || "").replace(/^0x/i, "").toLowerCase()
        if (want === "") return null
        const vals = Hyprland.toplevels.values
        for (let i = 0; i < vals.length; i++) {
            if (String(vals[i].address || "").toLowerCase() === want) return vals[i]
        }
        return null
    }

    // El script espera este archivo antes de arrancar wf-recorder: garantiza
    // que el primer frame ya está pintado en el monitor virtual.
    function windowPreviewReady() {
        windowPreviewSignaled = true
        readyWatchdog.stop()
        // Se crea con un proceso externo y NO con FileView.setText(): FileView
        // cachea el contenido, y como el script borra el archivo al empezar cada
        // sesión, un setText("1") sobre una caché con "1" no reescribe nada y el
        // script aborta con "timeout esperando el primer frame".
        if (windowRecording || windowRecOutput !== "")
            runCmd("printf 1 > \"" + Quickshell.env("HOME") + "/.cache/qs-record-ready\"")
    }

    // El script publica la sesión en un archivo de estado; la UI lo refleja.
    FileView {
        id: recStateFile
        path: Quickshell.env("HOME") + "/.cache/qs-record-state"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onTextChanged: syncRecState()
    }

    // Poll de respaldo: recarga el archivo de estado cada 350 ms mientras
    // esperamos que el script publique el monitor virtual. Compensa el caso
    // en que inotify/watchChanges no dispara (el kernel puede colapsar
    // eventos inotify bajo carga o si el archivo fue escrito muy rápido).
    Timer {
        id: stateFilePoll
        interval: 350
        running: root.windowRecording && root.windowRecOutput === ""
        repeat: true
        onTriggered: recStateFile.reload()
    }

    // Watchdog: si el ScreencopyView no señaló hasContent en 4 s desde que
    // windowRecOutput se estableció, forzamos el archivo ready de todos modos.
    // A esas alturas Hyprland ya compone la ventana en el monitor HEADLESS
    // (el PanelWindow está visible) aunque Quickshell aún no haya emitido
    // hasContent; wf-recorder puede arrancar y captura frames reales.
    Timer {
        id: readyWatchdog
        interval: 4000
        onTriggered: {
            if (root.windowRecording && !root.windowPreviewSignaled) {
                console.warn("[record] watchdog: forzando ready tras 4 s sin hasContent")
                root.windowPreviewReady()
            }
        }
    }

    // Arranca / detiene el watchdog al cambiar windowRecOutput.
    onWindowRecOutputChanged: {
        if (windowRecOutput !== "") {
            readyWatchdog.restart()
        } else {
            readyWatchdog.stop()
        }
    }

    function syncRecState() {
        const txt = recStateFile.text() || ""
        const data = {}
        txt.split("\n").forEach(function(line) {
            const i = line.indexOf("=")
            if (i > 0) data[line.slice(0, i)] = line.slice(i + 1)
        })
        if (data.mode === "window" && data.headless) {
            windowRecAddr = data.win || windowRecAddr
            windowRecOutput = data.headless
            windowRecToplevel = findToplevel(data.win || "")
            windowRecording = true
            if (!stopPending) recording = true
        } else if (windowRecording && windowRecOutput !== "") {
            // El script borró el archivo de estado: la sesión terminó.
            windowRecording = false
            windowRecAddr = ""
            windowRecOutput = ""
            windowRecToken = ""
            windowRecToplevel = null
        }
        // Si el archivo aún no tiene el estado (lectura vacía justo al arrancar),
        // no cancelamos la sesión: stateFilePoll sigue releyendo cada 350 ms.
    }

    // ═══ Toggle subpanel (wifi/bt/notifs) with auto-collapse ═══
    function toggleSubpanel(name) {
        activeSubpanel = (activeSubpanel === name) ? "none" : name
    }

    // Limpia restos de una sesión anterior (Quickshell reiniciado, etc.)
    Timer {
        interval: 1200
        running: true
        repeat: false
        onTriggered: runCmd('bash ~/.config/quickshell/scripts/record.sh cleanup')
    }

    // ═══ Sincroniza el estado de grabación con la realidad del sistema ═══
    // (si el usuario cancela el slurp o mata wf-recorder, el indicador vuelve;
    //  el poll también confirma el arranque 2s después)
    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: recPoll.running = true
    }

    Process {
        id: recPoll
        // Detecta wf-recorder (pantalla/región) y gpu-screen-recorder (ventanas vía portal).
        // El patrón "[g]..." evita que el pgrep se detecte a sí mismo (su propia
        // línea de comando contiene la palabra y marcaba "grabando" siempre).
        command: ["bash", "-c",
            "if pgrep -x wf-recorder >/dev/null 2>&1 || pgrep -f '[g]pu-screen-recorder' >/dev/null 2>&1; then echo yes; else echo no; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                // Durante el handshake de una ventana aún no hay wf-recorder:
                // no apagar el indicador ni permitir que el temporizador de
                // cierre borre la superficie de captura en curso.
                if (UIState.stopPending || (UIState.windowRecording && UIState.windowRecOutput === "")) return
                const alive = (this.text || "").trim() === "yes"
                if (alive !== UIState.recording) UIState.recording = alive
            }
        }
    }

    // ═══ Fire-and-forget command execution ═══
    function runCmd(cmd) {
        Quickshell.execDetached(["bash", "-c", cmd])
    }
}
