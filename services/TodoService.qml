pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var items: []
    readonly property int pendingCount: {
        let count = 0
        for (let i = 0; i < items.length; i++) {
            if (!items[i].done) count++
        }
        return count
    }

    function load() {
        loadProc.running = true
    }

    function save() {
        Quickshell.execDetached(["bash", "-c",
            'f="${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/todos.json"; mkdir -p "$(dirname "$f")"; printf "%s" "$1" > "$f"',
            "bash", JSON.stringify(root.items)])
    }

    function addTask(text) {
        const clean = (text || "").trim()
        if (clean === "") return
        let copy = root.items.slice()
        copy.unshift({ text: clean, done: false })
        root.items = copy
        save()
    }

    function toggleTask(index) {
        if (index < 0 || index >= root.items.length) return
        let copy = root.items.slice()
        copy[index] = { text: copy[index].text, done: !copy[index].done }
        root.items = copy
        save()
    }

    function removeTask(index) {
        if (index < 0 || index >= root.items.length) return
        let copy = root.items.slice()
        copy.splice(index, 1)
        root.items = copy
        save()
    }

    function clearCompleted() {
        root.items = root.items.filter(item => !item.done)
        save()
    }

    Process {
        id: loadProc
        command: ["bash", "-c", 'cat "${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/todos.json" 2>/dev/null']
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = this.text.trim()
                if (raw !== "") {
                    try {
                        const parsed = JSON.parse(raw)
                        if (Array.isArray(parsed)) {
                            root.items = parsed
                            return
                        }
                    } catch (e) {}
                }
                // Tareas iniciales por defecto si no existe el archivo
                root.items = []
                root.save()
            }
        }
    }
}
