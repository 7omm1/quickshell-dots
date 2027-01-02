pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "../services"

// Estado compartido del buscador: la barra escribe aquí y el panel de
// resultados consume el mismo modelo. Así hay una sola consulta y una sola
// selección, sin duplicar lógica entre la barra y el panel.
Singleton {
    id: root

    readonly property bool visible: UIState.launcherOpen
    readonly property real panelWidth: 540
    property string query: ""
    property int selectedIndex: 0
    property var results: []
    property var iconPaths: ({})
    property var appUsage: []
    property var pendingLaunches: []

    PersistentList {
        id: usageStore
        filename: "launcher_usage.json"
        validate: function(items) {
            return items.every(item => item && typeof item.id === "string"
                               && Number.isSafeInteger(item.count) && item.count >= 0)
        }
        onLoaded: function(items) {
            root.appUsage = items
            for (const id of root.pendingLaunches) root.incrementUsage(id)
            if (root.pendingLaunches.length) save(root.appUsage)
            root.pendingLaunches = []
            root.refresh()
        }
    }

    function incrementUsage(id) {
        const usage = appUsage.slice()
        const index = usage.findIndex(item => item.id === id)
        if (index < 0) usage.push({ id: id, count: 1 })
        else usage[index] = { id: id, count: Math.min(usage[index].count + 1, Number.MAX_SAFE_INTEGER) }
        appUsage = usage
    }

    function recordLaunch(id) {
        if (!usageStore.ready) {
            pendingLaunches = pendingLaunches.concat([id])
            return
        }
        incrementUsage(id)
        usageStore.save(appUsage)
    }

    Process {
        id: iconFinder
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.iconPaths = JSON.parse(this.text || "{}")
                    root.refresh()
                } catch (e) {
                    console.warn("No se pudieron leer los iconos de aplicaciones:", e)
                }
            }
        }
    }

    function findInstalledIcons() {
        const entries = DesktopEntries.applications.values || DesktopEntries.applications
        const icons = []
        for (let i = 0; i < entries.length; i++) {
            if (entries[i].icon) icons.push(entries[i].icon)
        }
        iconFinder.command = ["python3", Quickshell.shellDir + "/launcher/icon_paths.py", JSON.stringify(icons)]
        iconFinder.running = true
    }

    function toggle() {
        if (visible) hide()
        else {
            const focused = Hyprland.focusedMonitor
            const screen = UIState.realScreens.find(s => Hyprland.monitorFor(s) === focused)
                || UIState.realScreens[0]
            show(screen, false)
        }
    }

    function show(screen, hoverManaged) {
        if (!screen) return
        UIState.launcherBottomScreen = screen
        UIState.launcherHoverManaged = hoverManaged
        UIState.launcherOpen = true
        refresh()
    }

    function hide() {
        UIState.launcherOpen = false
    }

    function finishClose() {
        if (UIState.launcherOpen) return
        query = ""
        selectedIndex = 0
    }

    function move(delta) {
        if (results.length === 0) return
        selectedIndex = (selectedIndex + delta + results.length) % results.length
    }

    function activateIndex(index) {
        if (index < 0 || index >= results.length) return
        const item = results[index]
        hide()
        if (item && item.launch) item.launch()
    }

    function activate() {
        activateIndex(selectedIndex)
    }

    function refresh() {
        const raw = (query || "").trim()

        // 1. Modo Calculadora (= expresión)
        if (raw.startsWith("=")) {
            const expr = raw.substring(1).trim()
            let val = "..."
            try {
                if (/^[0-9+\-*/().\s%]+$/.test(expr) && expr.length > 0) {
                    val = String(Function('"use strict"; return (' + expr + ')')())
                }
            } catch (e) { val = "Expresión inválida" }
            results = [{
                name: "= " + val,
                desc: "Presiona Enter para copiar al portapapeles (wl-copy)",
                icon: "",
                glyph: "󰪚",
                launch: () => UIState.runCmd("wl-copy '" + val + "'")
            }]
            return
        }

        // 2. Modo Comando directo (> comando)
        if (raw.startsWith(">")) {
            const cmd = raw.substring(1).trim()
            results = [{
                name: "Ejecutar: " + (cmd || "..."),
                desc: "Ejecutar comando directamente en segundo plano",
                icon: "",
                glyph: "󰆍",
                launch: () => { if (cmd) UIState.runCmd(cmd) }
            }]
            return
        }

        // 3. Modo Búsqueda Web (? consulta)
        if (raw.startsWith("?")) {
            const search = raw.substring(1).trim()
            results = [{
                name: "Buscar en la Web: " + (search || "..."),
                desc: "Abrir en el navegador por defecto con DuckDuckGo",
                icon: "",
                glyph: "󰖟",
                launch: () => { if (search) UIState.runCmd("xdg-open 'https://duckduckgo.com/?q=" + encodeURIComponent(search) + "'") }
            }]
            return
        }

        // 4. Modo Aplicaciones (muestra apps sugeridas incluso cuando está vacío)
        const ql = raw.toLowerCase()
        const es = DesktopEntries.applications.values || DesktopEntries.applications
        const counts = Object.create(null)
        for (const item of appUsage) counts[item.id] = item.count
        let out = []
        for (let i = 0; i < es.length; i++) {
            const e = es[i]
            if (e.noDisplay) continue
            const match = ql === "" ||
                          e.name.toLowerCase().includes(ql) ||
                          (e.genericName || "").toLowerCase().includes(ql) ||
                          (e.comment || "").toLowerCase().includes(ql)
            if (match) {
                out.push({
                    name: e.name,
                    usage: counts[e.id] || 0,
                    icon: e.icon ? (Quickshell.iconPath(e.icon, true)
                                   || (iconPaths[e.icon] ? Quickshell.iconPath(iconPaths[e.icon], true) : "")) : "",
                    glyph: "󰣆",
                    desc: e.genericName || e.comment || "",
                    launch: () => { root.recordLaunch(e.id); e.execute() }
                })
            }
        }
        out.sort((a, b) => {
            if (a.usage !== b.usage) return b.usage - a.usage
            if (ql === "") return a.name.localeCompare(b.name)
            const aIndex = a.name.toLowerCase().indexOf(ql)
            const bIndex = b.name.toLowerCase().indexOf(ql)
            const aRank = aIndex < 0 ? Infinity : aIndex
            const bRank = bIndex < 0 ? Infinity : bIndex
            return aRank === bRank ? a.name.localeCompare(b.name) : aRank - bRank
        })
        results = out.slice(0, 50)
    }

    onQueryChanged: {
        selectedIndex = 0
        refresh()
    }

    Connections {
        target: UIState
        function onLauncherOpenChanged() {
            if (UIState.launcherOpen) {
                root.refresh()
            }
        }
    }

    Component.onCompleted: {
        refresh()
        findInstalledIcons()
    }
}
