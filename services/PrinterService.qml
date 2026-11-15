pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Impresoras locales/red vía CUPS (lpstat/lp/cancel) con detección y
// configuración automática de impresoras USB. Si CUPS no está instalado o
// el servicio está apagado, la interfaz lo indica sin romper el resto del shell.
Singleton {
    id: root

    property bool available: false
    property bool loaded: false
    property bool cupsRunning: false
    property string cupsService: "unknown"
    property string defaultPrinter: ""
    property var printers: []
    property var jobs: []
    property var connections: []
    property var usbDevices: []
    property string message: ""
    property bool busy: false
    property string _okMessage: ""
    property var _autoTried: ({})

    readonly property string helper: Quickshell.env("HOME") + "/.config/quickshell/scripts/printer-helper.sh"

    function refresh() {
        if (!fetch.running) fetch.running = true
    }

    function _safe(value) {
        return String(value || "").replace(/[^A-Za-z0-9_.-]/g, "")
    }

    function _shq(value) {
        return "'" + String(value || "").replace(/'/g, "'\\''") + "'"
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

    function enableCups() {
        if (action.running) return
        busy = true
        message = "Activando CUPS…"
        _okMessage = "CUPS activado"
        action.command = ["bash", helper, "enable"]
        action.running = true
    }

    function autoSetup() {
        if (action.running) return
        busy = true
        message = "Buscando impresoras USB…"
        _okMessage = "Búsqueda USB terminada"
        action.command = ["bash", helper, "autosetup"]
        action.running = true
    }

    function addUsb(uri, make, model) {
        if (action.running) return
        busy = true
        message = "Conectando " + make + " " + model + "…"
        _okMessage = "Impresora conectada"
        action.command = ["bash", helper, "add", _shq(uri), _shq(make), _shq(model)]
        action.running = true
    }

    function runAction(cmd, okMessage) {
        if (action.running) return
        busy = true
        message = ""
        _okMessage = okMessage
        action.command = ["bash", "-c", "export LC_ALL=C; " + cmd + " 2>&1"]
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
            if (code === 0) {
                root.message = root._okMessage
            } else {
                const txt = (actionOut.text || "").trim()
                root.message = txt !== "" ? txt : "La operación de impresión falló"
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
    }

    function parse(text) {
        const lines = String(text || "").split("\n")
        const list = []
        const jobList = []
        const conns = []
        const usb = []
        const uris = {}
        let section = ""
        let def = ""
        let installed = false
        let running = false
        let service = "unknown"

        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].replace(/\s+$/, "")
            if (line === "PRINTERS" || line === "JOBS" || line === "DEVS"
                || line === "CONNS" || line === "USB") {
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

            if (section === "USB") {
                const parts = line.split("|")
                if (parts.length >= 3) {
                    usb.push({
                        uri: parts[0],
                        make: parts[1],
                        model: parts[2],
                        name: (parts[1] + " " + parts[2]).trim()
                    })
                }
            } else if (section === "PRINTERS" && line.startsWith("printer ")) {
                const rest = line.slice(8)
                const parts = rest.split(/\s+/)
                const name = parts[0] || ""
                if (name === "") continue
                const desc = rest.slice(name.length).toLowerCase()
                let status = "Lista"
                if (desc.indexOf("now printing") >= 0) status = "Imprimiendo"
                else if (desc.indexOf("disabled") >= 0) status = "Deshabilitada"
                list.push({
                    name: name,
                    status: status,
                    enabled: desc.indexOf("disabled") < 0,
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
            } else if (section === "CONNS") {
                const sp = line.indexOf(" ")
                if (sp > 0) conns.push({ type: line.slice(0, sp), uri: line.slice(sp + 1) })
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
        root.connections = conns
        root.usbDevices = usb

        // Conecta automáticamente cualquier USB nuevo que aún no esté dado de
        // alta. Se recuerda por URI para no repetir el intento en cada refresco.
        if (running && !action.running && !root.busy) {
            const configured = {}
            for (let i = 0; i < list.length; i++)
                if (list[i].uri !== "") configured[list[i].uri] = true
            let pending = false
            for (let i = 0; i < usb.length; i++) {
                const u = usb[i].uri
                if (u === "" || configured[u] || root._autoTried[u]) continue
                root._autoTried[u] = true
                pending = true
            }
            if (pending) root.autoSetup()
        }
    }
}
