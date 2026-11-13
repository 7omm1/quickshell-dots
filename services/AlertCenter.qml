pragma Singleton
import Quickshell
import QtQuick

// Centro de alertas: historial de notificaciones del sistema con severidad.
// Lo alimenta NotificationPopups (NotificationServer) y lo consumen
// AlertCapsule (carrusel en la barra) y AlertPanel (panel desplegable).
Singleton {
    id: root

    // ═══ Estado del panel ═══
    property bool open: false

    // "all" | "important"
    property string filter: "all"

    // Id de la alerta con el detalle desplegado ("" = ninguna)
    property string expandedId: ""

    // Posición global del centro del carrusel (la publica AlertCapsule).
    // El panel se despliega centrado debajo de él.
    property real capsuleCX: 0

    // ═══ Datos ═══
    // Lista más reciente primero. Cada alerta:
    // { id, severity, icon, appName, appIconPath, title, body, time, stamp }
    property var alerts: []
    property int unread: 0

    property int _seq: 0

    readonly property int count: alerts.length
    readonly property int importantCount: {
        let n = 0
        for (let i = 0; i < alerts.length; i++) {
            if (alerts[i].severity === "critical") n++
        }
        return n
    }

    // Clasificación por contenido: solo son importantes ("critical") las
    // notificaciones que informan errores o revisión de logs, o batería por
    // debajo del 20 %. Todo lo demás es "normal" (general, desechable).
    function classify(n) {
        // freedesktop: urgency 2 = crítica explícita
        if (n.urgency === 2) return "critical"

        const text = ((n.summary || "") + " " + (n.body || "")).toLowerCase()

        // Batería: importante si queda menos del 20 %
        if (/bater[íi]|battery|upower/.test(text)) {
            const m = text.match(/(\d{1,3})\s*%/)
            if (m && parseInt(m[1], 10) < 20) return "critical"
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
        return alerts.filter(a => a.severity === "critical" || now - a.stamp < barTtl)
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
        const item = {
            id: "n" + (++_seq),
            severity: severity,
            icon: glyphFor(severity),
            appName: n.appName || "Sistema",
            appIconPath: (appIcon !== "" && Quickshell.hasThemeIcon(appIcon))
                ? Quickshell.iconPath(appIcon) : "",
            title: n.summary || "Notificación",
            body: n.body || "",
            time: Qt.formatDateTime(new Date(), "HH:mm"),
            stamp: Date.now()
        }

        let copy = alerts.slice(0)
        copy.unshift(item)
        if (copy.length > 50) copy = copy.slice(0, 50)
        alerts = copy

        // Si la alerta expandida ya no existe (p. ej. se recortó el historial)
        if (expandedId !== "" && !copy.some(a => a.id === expandedId))
            expandedId = ""

        if (!open) unread++
    }

    // ═══ Acciones ═══
    function show() {
        // Cierra los demás paneles mutuamente excluyentes
        UIState.closeAll()
        open = true
        unread = 0
    }

    function hide() {
        open = false
        expandedId = ""
    }

    function toggle() {
        if (open) hide()
        else      show()
    }

    function toggleExpanded(id) {
        expandedId = (expandedId === id) ? "" : id
    }

    function dismiss(id) {
        alerts = alerts.filter(a => a.id !== id)
        if (expandedId === id) expandedId = ""
    }

    function clearAll() {
        alerts = []
        expandedId = ""
        unread = 0
    }
}
