pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Salidas de vídeo de Hyprland y modos de proyección tipo Windows (Win+P):
// Duplicar, Extender, Solo externa y Solo PC.
Singleton {
    id: root

    property var monitors: []
    property bool loaded: false
    property bool busy: false
    property string message: ""

    readonly property var internalMonitor: {
        for (let i = 0; i < monitors.length; i++)
            if (!monitors[i].external) return monitors[i]
        return null
    }

    readonly property int externalCount: {
        let n = 0
        for (let i = 0; i < monitors.length; i++)
            if (monitors[i].external) n++
        return n
    }

    readonly property bool externalConnected: externalCount > 0

    readonly property string mode: {
        let internalActive = false
        let externalActive = false
        let mirrored = false
        for (let i = 0; i < monitors.length; i++) {
            const m = monitors[i]
            if (m.disabled) continue
            if (m.external) {
                externalActive = true
                if (m.mirrorOf && m.mirrorOf !== "none") mirrored = true
            } else {
                internalActive = true
            }
        }
        if (externalActive && internalActive) return mirrored ? "duplicate" : "extend"
        if (externalActive) return "external"
        return "internal"
    }

    readonly property string modeLabel: mode === "duplicate" ? "Duplicado"
        : (mode === "extend" ? "Extendido"
        : (mode === "external" ? "Solo pantalla externa" : "Solo pantalla del equipo"))

    function refresh() {
        if (!fetch.running) fetch.running = true
    }

    function _safe(value) {
        return String(value || "").replace(/[^A-Za-z0-9_.-]/g, "")
    }

    function _luaMonitor(name, mirror, disabled) {
        const n = _safe(name)
        if (n === "") return ""
        if (disabled) return 'hl.monitor({ output = "' + n + '", disabled = true })'
        // Conserva la escala actual del monitor. Con "auto" Hyprland puede
        // elegir 1.25/1.5 y la interfaz se vería más grande sin querer.
        const mon = _getMonitor(name)
        const sc = (mon && mon.scale > 0) ? mon.scale : 1
        // IMPORTANTE: disabled = false explícito. Si el monitor estaba
        // desactivado, mode/position/scale solos NO lo reactivan.
        let s = 'hl.monitor({ output = "' + n + '", mode = "preferred", position = "auto", scale = ' + sc + ', disabled = false'
        // IMPORTANTE: siempre pasar mirror explícito. En la API Lua de Hyprland
        // 0.56, omitir el campo NO desactiva un mirror previo; solo "none" lo
        // limpia. Sin esto, pasar de Duplicar a Extender no hacía nada.
        const m = _safe(mirror)
        s += ', mirror = "' + (m !== "" ? m : "none") + '"'
        return s + " })"
    }

    function _run(commands, okMessage) {
        for (let i = 0; i < commands.length; i++) {
            if (commands[i] !== "")
                Quickshell.execDetached(["hyprctl", "eval", commands[i]])
        }
        busy = true
        message = okMessage
        refreshTimer.restart()
    }

    function _getMonitor(name) {
        for (let i = 0; i < monitors.length; i++)
            if (monitors[i].name === name) return monitors[i]
        return null
    }

    function _externalList() {
        const out = []
        for (let i = 0; i < monitors.length; i++)
            if (monitors[i].external) out.push(monitors[i])
        return out
    }

    function setMode(mode) {
        const internal = internalMonitor
        const externals = _externalList()
        if (mode !== "internal" && externals.length === 0) {
            message = "No hay pantalla externa conectada"
            return
        }

        const cmds = []
        if (mode === "duplicate") {
            if (internal) cmds.push(_luaMonitor(internal.name, "", false))
            for (let i = 0; i < externals.length; i++)
                cmds.push(_luaMonitor(externals[i].name, internal ? internal.name : "", false))
            _run(cmds, "Duplicando pantalla")
        } else if (mode === "extend") {
            if (internal) cmds.push(_luaMonitor(internal.name, "", false))
            for (let i = 0; i < externals.length; i++)
                cmds.push(_luaMonitor(externals[i].name, "", false))
            _run(cmds, "Extendiendo el escritorio")
        } else if (mode === "external") {
            for (let i = 0; i < externals.length; i++)
                cmds.push(_luaMonitor(externals[i].name, "", false))
            if (internal) cmds.push(_luaMonitor(internal.name, "", true))
            _run(cmds, "Proyectando solo en la pantalla externa")
        } else if (mode === "internal") {
            if (internal) cmds.push(_luaMonitor(internal.name, "", false))
            for (let i = 0; i < externals.length; i++)
                cmds.push(_luaMonitor(externals[i].name, "", true))
            _run(cmds, "Usando solo la pantalla del equipo")
        }
    }

    function toggleOutput(name) {
        const m = _getMonitor(name)
        if (!m) return
        _run([_luaMonitor(m.name, "", !m.disabled)],
            (m.disabled ? "Activando " : "Desactivando ") + m.name)
    }

    Timer {
        id: refreshTimer
        interval: 900
        onTriggered: root.refresh()
    }

    Process {
        id: fetch
        command: ["bash", "-c", "hyprctl monitors all -j 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text || "")
        }
    }

    function parse(text) {
        let arr = []
        try { arr = JSON.parse(text || "[]") } catch (e) { return }
        const list = []
        for (let i = 0; i < arr.length; i++) {
            const m = arr[i]
            const name = String(m.name || "")
            if (name === "" || name.indexOf("HEADLESS") === 0) continue
            const external = !/^(eDP|LVDS|DSI|Virtual-)/i.test(name)
            list.push({
                name: name,
                description: String(m.description || ""),
                width: Number(m.width || 0),
                height: Number(m.height || 0),
                refresh: Math.round(Number(m.refreshRate || 0)),
                x: Number(m.x || 0),
                y: Number(m.y || 0),
                scale: Number(m.scale || 1),
                disabled: !!m.disabled,
                mirrorOf: String(m.mirrorOf || "none"),
                focused: !!m.focused,
                external: external
            })
        }
        list.sort(function(a, b) {
            if (a.external !== b.external) return a.external ? 1 : -1
            return a.name < b.name ? -1 : 1
        })
        // Auto-proyección: si aparece una pantalla externa nueva (hotplug),
        // extender el escritorio automáticamente. Se omite en la primera
        // carga para no pisar lo que el usuario tenía configurado.
        const hadLoad = loaded
        const prevExt = {}
        if (hadLoad) {
            for (let i = 0; i < monitors.length; i++)
                if (monitors[i].external) prevExt[monitors[i].name] = true
        }
        let hotplug = false
        if (hadLoad) {
            for (let i = 0; i < list.length; i++)
                if (list[i].external && !list[i].disabled && !prevExt[list[i].name]) hotplug = true
        }
        monitors = list
        loaded = true
        busy = false
        if (hotplug) setMode("extend")
    }
}
