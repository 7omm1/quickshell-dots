pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Impresoras locales/red vía CUPS (lpstat/lp/cancel) con detección y
// configuración automática de impresoras USB. Si CUPS no está instalado o
// el servicio está apagado, la interfaz lo indica sin romper el resto del shell.
// Las operaciones que necesitan root (lpadmin, systemctl, pacman) piden la
// contraseña mediante un diálogo gráfico lanzado por el helper.
Singleton {
    id: root

    property bool available: false
    property bool loaded: false
    property bool cupsRunning: false
    property string cupsService: "unknown"
    property string defaultPrinter: ""
    property var printers: []
    property var jobs: []
    property var usbDevices: []
    property var networkDevices: []
    property string message: ""
    property bool busy: false
    property string _okMessage: ""
    property var _autoTried: ({})
    property bool _searchPending: false

    readonly property string helper: Quickshell.env("HOME") + "/.config/quickshell/scripts/printer-helper.sh"

    function refresh(force) {
        if (fetch.running) {
            if (force) _searchPending = true
            return
        }
        fetch.command = force
            ? ["env", "QS_NET_TTL=0", "bash", root.helper, "status"]
            : ["bash", root.helper, "status"]
        fetch.running = true
    }

    function search() {
        message = "Buscando impresoras…"
        refresh(true)
    }

    function _safe(value) {
        return String(value || "").replace(/[^A-Za-z0-9_.-]/g, "")
    }

    function _label(make, model) {
        const m = String(make || "").trim()
        const d = String(model || "").trim()
        return (m + " " + d).trim()
    }

    function _printerError(text) {
        const d = String(text || "").toLowerCase()
        const rules = [
            [/media-empty|out of paper|paper empty|sin papel|falta papel/, "Sin papel"],
            [/media-jam|paper jam|atasco/, "Atasco de papel"],
            [/media-needed|load paper|cargar papel/, "Carga papel"],
            [/marker-supply|supply-empty|suministro/, "Suministro agotado"],
            [/toner-empty|toner low|sin t[oó]ner|poco t[oó]ner/, "Sin tóner"],
            [/ink-empty|ink low|sin tinta|poca tinta/, "Sin tinta"],
            [/cover-open|door-open|tapa abierta/, "Tapa abierta"],
            [/offline|not connected|no conectada/, "Sin conexión"]
        ]
        for (let i = 0; i < rules.length; i++)
            if (rules[i][0].test(d)) return rules[i][1]
        return ""
    }

    function uriHost(uri) {
        let s = String(uri || "")
        const sep = s.indexOf("://")
        if (sep >= 0) s = s.slice(sep + 3)
        s = s.split("/")[0].split("?")[0].split("#")[0]
        const at = s.lastIndexOf("@")
        if (at >= 0) s = s.slice(at + 1)
        const colon = s.lastIndexOf(":")
        if (colon > 0 && s.indexOf("]") < 0) s = s.slice(0, colon)
        return s.toLowerCase()
    }

    function testPrint(name) {
        const p = _safe(name)
        if (p === "") return
        runAction(
            "printf 'Quickshell\\nPrueba de impresion\\n\\nSi lees esto, la impresora funciona.\\n' | lp -d " + p,
            "Prueba enviada a " + p
        )
    }

    function cancelJob(id) {
        const j = String(id || "").replace(/[^A-Za-z0-9_.:-]/g, "")
        if (j === "") return
        runAction("cancel " + j, "Trabajo cancelado")
    }

    function cancelPrinter(name) {
        const p = _safe(name)
        if (p === "") return
        runAction("cancel -a " + p, "Cola de " + p + " detenida")
    }

    function cancelAll() {
        runAction("cancel -a", "Todos los trabajos cancelados")
    }

    function openSettings() {
        Quickshell.execDetached(["bash", "-c",
            "if command -v system-config-printer >/dev/null 2>&1; then " +
            "system-config-printer; " +
            "else xdg-open http://localhost:631 >/dev/null 2>&1 " +
            "|| notify-send 'Impresoras' 'Instala system-config-printer o abre http://localhost:631'; fi"])
    }

    // Instala CUPS + utilidades si faltan (pide contraseña gráfica).
    function installSupport() {
        if (action.running) return
        busy = true
        message = "Instalando soporte de impresión…"
        _okMessage = "Soporte de impresión instalado"
        action.command = ["timeout", "420", "bash", helper, "support"]
        action.running = true
    }

    function enableCups() {
        if (action.running) return
        busy = true
        message = "Activando CUPS…"
        _okMessage = "CUPS activado"
        action.command = ["timeout", "240", "bash", helper, "enable"]
        action.running = true
    }

    function autoSetup() {
        if (action.running) return
        busy = true
        message = "Buscando y conectando impresoras USB…"
        _okMessage = "Búsqueda USB terminada"
        action.command = ["timeout", "300", "bash", helper, "autosetup"]
        action.running = true
    }

    function addUsb(uri, make, model) {
        if (action.running) return
        const u = String(uri || "")
        if (u === "") {
            enableCups()
            return
        }
        busy = true
        message = "Conectando " + _label(make, model) + "…"
        _okMessage = _label(make, model) + " conectada"
        // Los argumentos se pasan sin comillas: Process no usa shell.
        action.command = ["timeout", "300", "bash", helper, "add", u,
            String(make || ""), String(model || "")]
        action.running = true
    }

    function setDefault(name) {
        const p = _safe(name)
        if (p === "") return
        busy = true
        message = "Marcando " + p + " como predeterminada…"
        _okMessage = "Predeterminada: " + p
        action.command = ["timeout", "180", "bash", helper, "default", p]
        action.running = true
    }

    function runAction(cmd, okMessage) {
        if (action.running) return
        busy = true
        message = ""
        _okMessage = okMessage
        action.command = ["timeout", "60", "bash", "-c", "export LC_ALL=C; " + cmd + " 2>&1"]
        action.running = true
    }

    // Refresco continuo: detecta una impresora USB recién conectada aunque
    // el panel esté cerrado y la configura automáticamente.
    Timer {
        interval: 8000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: action
        command: ["bash", "-c", "true"]
        stdout: StdioCollector { id: actionOut }

        onExited: function(code) {
            root.busy = false
            const txt = (actionOut.text || "").trim()

            if (code === 0) {
                root.message = root._okMessage
            } else if (code === 124) {
                root.message = "Tiempo de espera agotado. ¿Cancelaste el diálogo de contraseña?"
            } else if (code === 126 || code === 127) {
                root.message = "No se pudo pedir permiso de administrador (sudo/pkexec)."
            } else if (txt !== "") {
                root.message = txt
            } else {
                root.message = "La operación de impresión falló"
            }
            refreshTimer.restart()
        }
    }

    Timer {
        id: refreshTimer
        interval: 900
        onTriggered: root.refresh()
    }

    Process {
        id: fetch
        command: ["bash", root.helper, "status"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text || "")
        }
        onExited: {
            if (root._searchPending) {
                root._searchPending = false
                root.search()
            }
        }
    }

    function parse(text) {
        const lines = String(text || "").split("\n")
        const list = []
        const jobList = []
        const usb = []
        const net = []
        const usbSeen = {}
        const netSeen = {}
        const uris = {}
        let section = ""
        let def = ""
        let installed = false
        let running = false
        let service = "unknown"

        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].replace(/\s+$/, "")
            if (line === "PRINTERS" || line === "JOBS" || line === "DEVS"
                || line === "USB" || line === "NETWORK") {
                section = line
                continue
            }
            if (line.startsWith("CUPS_INSTALLED=")) {
                installed = line.slice(15) === "1"
                continue
            }
            if (line.startsWith("CUPS_RUNNING=")) {
                running = line.slice(13) === "1"
                continue
            }
            if (line.startsWith("CUPS_SERVICE=")) {
                service = line.slice(13).trim()
                continue
            }
            if (line.startsWith("DEFAULT:")) {
                def = line.slice(8).trim()
                continue
            }
            if (line.startsWith("DEFAULT=")) {
                def = line.slice(8).trim()
                continue
            }
            if (line === "") continue

            if (section === "USB" || section === "NETWORK") {
                const parts = line.split("|")
                if (parts.length >= 2) {
                    const uri = (parts[0] || "").trim()
                    const make = (parts[1] || "").trim()
                    const model = (parts[2] || "").trim()
                    const isNet = section === "NETWORK"
                    const seen = isNet ? netSeen : usbSeen
                    const target = isNet ? net : usb
                    const key = uri !== "" ? uri : (make + "|" + model)
                    if (seen[key]) continue
                    seen[key] = true
                    target.push({
                        uri: uri,
                        make: make,
                        model: model,
                        name: root._label(make, model)
                    })
                }
            } else if (section === "PRINTERS" && line.startsWith("printer ")) {
                const rest = line.slice(8)
                const parts = rest.split(/\s+/)
                const name = parts[0] || ""
                if (name === "") continue
                const desc = rest.slice(name.length)
                list.push({
                    name: name,
                    error: root._printerError(desc),
                    uri: ""
                })
            } else if (section === "JOBS") {
                const parts = line.split(/\s+/)
                const id = parts[0] || ""
                if (id === "" || id.indexOf("-") < 0) continue
                jobList.push({
                    id: id,
                    printer: id.slice(0, id.lastIndexOf("-")),
                    user: parts[1] || "",
                    size: parts[2] || ""
                })
            } else if (section === "DEVS") {
                const m = line.match(/^device for (.+?):\s*(.*)$/)
                if (m) uris[m[1]] = m[2]
            }
        }

        for (let i = 0; i < list.length; i++) list[i].uri = uris[list[i].name] || ""

        root.available = installed
        root.loaded = true
        root.cupsRunning = running
        root.cupsService = service
        root.defaultPrinter = def
        root.printers = list
        root.jobs = jobList
        root.usbDevices = usb
        root.networkDevices = net

        if (root.message === "Buscando impresoras…") root.message = ""

        // Conecta automáticamente cualquier USB nuevo que aún no esté dado de
        // alta. Se recuerda por URI para no repetir el intento en cada refresco.
        if (running && !action.running && !root.busy) {
            const configured = {}
            const present = {}
            for (let i = 0; i < list.length; i++)
                if (list[i].uri !== "") configured[list[i].uri] = true
            let pending = false
            for (let i = 0; i < usb.length; i++) {
                const u = usb[i].uri
                if (u === "") continue
                present[u] = true
                if (configured[u] || root._autoTried[u]) continue
                root._autoTried[u] = true
                pending = true
            }
            // Permite reintentar si el usuario desconecta y vuelve a conectar.
            for (const u in root._autoTried) {
                if (!present[u]) delete root._autoTried[u]
            }
            if (pending) root.autoSetup()
        }
    }
}
