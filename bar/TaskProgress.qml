import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: root
    property var entries: ({})

    function keys(value) {
        const raw = String(value || "").toLowerCase().replace(/^application:\/\//, "").replace(/\.desktop$/, "")
        if (!raw) return []
        const parts = raw.split(/[.\/]/)
        const all = [raw.replace(/[^a-z0-9]/g, ""), parts[parts.length - 1].replace(/[^a-z0-9]/g, "")]
        return all.filter(k => k.length >= 3)
    }

    function lookup(ids) {
        let wanted = []
        for (let i = 0; i < ids.length; i++) wanted = wanted.concat(keys(ids[i]))
        const matches = Object.values(entries).filter(e => e.visible && keys(e.app).some(k => wanted.indexOf(k) !== -1))
        if (!matches.length) return null
        if (matches.some(e => e.progress < 0)) return -1
        return matches.reduce((sum, e) => sum + e.progress, 0) / matches.length
    }

    function receive(event) {
        const next = Object.assign({}, entries)
        if (event.gone) {
            for (const key in next) if (next[key].sender === event.gone) delete next[key]
        } else if (event.sender && event.app && event.values) {
            const key = event.sender + "|" + event.app
            const old = next[key] || { sender: event.sender, app: event.app, visible: false, progress: 0 }
            const entry = Object.assign({}, old)
            if (typeof event.values.progress === "number" && isFinite(event.values.progress))
                entry.progress = Math.max(-1, Math.min(1, event.values.progress))
            if (typeof event.values["progress-visible"] === "boolean")
                entry.visible = event.values["progress-visible"]
            next[key] = entry
        }
        entries = next
    }

    Process {
        id: monitor
        command: ["python3", Quickshell.shellDir + "/scripts/task-progress-monitor.py"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                try { root.receive(JSON.parse(line)) } catch (error) { console.warn("Task progress:", error) }
            }
        }
        onExited: {
            root.entries = ({})
            retry.restart()
        }
    }
    Timer { id: retry; interval: 5000; onTriggered: monitor.running = true }
}
