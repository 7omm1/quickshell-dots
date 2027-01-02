pragma Singleton
import Quickshell
import QtQuick

// Centro de alertas: historial de notificaciones del sistema con severidad.
// Lo alimenta NotificationPopups (NotificationServer) y lo consumen
// AlertCapsule (carrusel en la barra) y AlertPanel (panel desplegable).
Singleton {
    id: root

    // ═══ Estado del panel ═══
    readonly property bool open: UIState.barPanel === "alerts"

    Timer {
        id: autoHideTimer
        interval: 3000
        onTriggered: root.hide()
    }

    // Id de la alerta con el detalle desplegado ("" = ninguna)
    property string expandedId: ""

    // ═══ Datos ═══
    // Lista más reciente primero. Cada alerta:
    // { id, severity, icon, appName, appIconPath, title, body, time, stamp }
    property var alerts: []
    property int unread: 0

    readonly property int count: alerts.length

    PersistentList {
        id: storage
        filename: "notifications.json"
        onLoaded: function(items) {
            // Notifications can arrive while the history is being read.
            root.alerts = root.alerts.concat(items).slice(0, 50)
            root.unread = root.alerts.filter(a => !a.read).length
        }
    }

    onAlertsChanged: if (storage.ready) storage.save(alerts)

    // Detecta el origen de la notificación para poder retirarla sola cuando
    // la condición que la provocó se resuelva (p. ej. batería > 20 %).
    function sourceFor(n) {
        const text = ((n.summary || "") + " " + (n.body || "")).toLowerCase()
        if (!/bater[íi]|battery|upower/.test(text)) return ""
        const m = text.match(/(\d{1,3})\s*%/)
        if (m && parseInt(m[1], 10) <= 20) return "battery"
        if (/bater[íi]a baja|low battery|critically low|conecta (el|tu) cargador|plug (in|your)/.test(text))
            return "battery"
        return ""
    }

    // Clasificación por contenido: solo son importantes ("critical") las
    // notificaciones que informan errores o revisión de logs, o batería por
    // al 20 % o menos. Todo lo demás es "normal" (general, desechable).
    function classify(n) {
        // freedesktop: urgency 2 = crítica explícita
        if (n.urgency === 2) return "critical"

        const text = ((n.summary || "") + " " + (n.body || "")).toLowerCase()

        // Batería: importante si queda 20 % o menos
        if (/bater[íi]|battery|upower/.test(text)) {
            const m = text.match(/(\d{1,3})\s*%/)
            if (m && parseInt(m[1], 10) <= 20) return "critical"
            if (/bater[íi]a baja|low battery|critically low|conecta (el|tu) cargador|plug (in|your)/.test(text))
                return "critical"
        }

        // Errores y revisión de logs
        const words = [
            "error", "errors", "fallo", "fallos", "falló", "fracaso",
            "crash", "fatal", "crítico", "critico", "critical",
            "traceback", "excepción", "excepcion", "exception", "segfault",
            "kernel", "panic", "log", "logs", "journal", "journalctl",
            "dmesg", "syslog"
        ]
        for (let i = 0; i < words.length; i++) {
            const re = new RegExp("(^|[^a-záéíóúñü])" + words[i] + "([^a-záéíóúñü]|$)")
            if (re.test(text)) return "critical"
        }
        return "normal"
    }

    // Alertas visibles en la barra: las importantes siempre; las generales
    // se retiran solas a los 10 s (permanecen en el historial del panel).
    readonly property int barTtl: 10000

    property int _tick: 0
    Timer {
        interval: 1000
        repeat: true
        running: root.alerts.some(a => a.severity !== "critical" && Date.now() - a.stamp < root.barTtl + 2000)
        onTriggered: root._tick++
    }

    readonly property var barAlerts: {
        void _tick // fuerza la reevaluación cada segundo
        const now = Date.now()
        if (UIState.dnd) return []
        return alerts.filter(a => !a.muted && (a.severity === "critical" || now - a.stamp < barTtl))
    }

    function glyphFor(severity) {
        if (severity === "critical") return "󰀪"
        if (severity === "normal")   return "󰂚"
        return "󰂜"
    }

    // Recibe directamente el objeto Notification del NotificationServer
    function pushNotification(n) {
        const severity = classify(n)
        const appIcon = n.appIcon || ""
        const source = sourceFor(n)
        const item = {
            id: "n" + Date.now().toString(36) + Math.floor(Math.random() * 1e9).toString(36),
            severity: severity,
            source: source,
            icon: glyphFor(severity),
            appName: n.appName || "Sistema",
            appIconPath: (appIcon !== "" && Quickshell.hasThemeIcon(appIcon))
                ? Quickshell.iconPath(appIcon) : "",
            title: n.summary || "Notificación",
            body: n.body || "",
            appIcon: appIcon,
            urgency: n.urgency,
            repetitions: 1,
            time: Qt.formatDateTime(new Date(), "HH:mm"),
            stamp: Date.now(),
            muted: UIState.dnd,
            read: open
        }

        // Agrupa solo mensajes con el mismo origen y contenido completo.
        const previous = alerts.find(a => a.appName === item.appName
            && a.appIcon === item.appIcon && a.title === item.title
            && a.body === item.body && a.urgency === item.urgency)
        let copy = alerts.slice(0)
        if (previous) {
            item.id = previous.id
            item.repetitions = (previous.repetitions || 1) + 1
            if (!previous.read) unread = Math.max(0, unread - 1)
            copy = copy.filter(a => a.id !== previous.id)
        }
        copy.unshift(item)
        if (copy.length > 50) {
            unread = Math.max(0, unread - copy.slice(50).filter(a => !a.read).length)
            copy = copy.slice(0, 50)
        }
        alerts = copy

        // Si la alerta expandida ya no existe (p. ej. se recortó el historial)
        if (expandedId !== "" && !copy.some(a => a.id === expandedId))
            expandedId = ""

        if (!open) unread++

        if (!UIState.dnd && (!open || autoHideTimer.running)) {
            show()
            autoHideTimer.restart()
        }
    }

    // ═══ Acciones ═══
    function show() {
        UIState.barPanel = "alerts"
    }

    onOpenChanged: {
        if (!open) {
            autoHideTimer.stop()
            return
        }
        unread = 0
        // Marca todo como leído para que el contador no descuadre al
        // desaparecer alertas resueltas más tarde.
        alerts = alerts.map(a => a.read ? a : Object.assign({}, a, { read: true }))
    }

    function hide() {
        if (open) UIState.barPanel = ""
    }

    function toggle() {
        if (open) hide()
        else      show()
    }

    function toggleExpanded(id) {
        expandedId = (expandedId === id) ? "" : id
    }

    function dismiss(id) {
        const target = alerts.find(a => a.id === id)
        if (target && !target.read) unread = Math.max(0, unread - 1)
        alerts = alerts.filter(a => a.id !== id)
        if (expandedId === id) expandedId = ""
    }

    // Retira las alertas de un origen cuando la condición ya no se cumple.
    // Ejemplo: al subir la batería por encima del 20 % o enchufar el cargador.
    function resolveSource(source) {
        if (source === "") return
        const removed = alerts.filter(a => a.source === source)
        if (removed.length === 0) return
        const unreadRemoved = removed.filter(a => !a.read).length
        unread = Math.max(0, unread - unreadRemoved)
        const next = alerts.filter(a => a.source !== source)
        alerts = next
        if (expandedId !== "" && !next.some(a => a.id === expandedId))
            expandedId = ""
    }

    function clearAll() {
        alerts = []
        expandedId = ""
        unread = 0
    }
}
