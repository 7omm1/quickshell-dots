import QtQuick
import Quickshell
import Quickshell.Io

// Serializes writes and never replaces a file that could not be loaded.
Item {
    id: root
    property string filename
    property var items: []
    property bool ready: false
    property bool failed: false
    property string pending: ""
    signal loaded(var items)

    function report(message) {
        console.error(message)
        Quickshell.execDetached(["notify-send", "-u", "critical", "Quickshell", message])
    }

    function save(items) {
        if (!canEdit()) return
        pending = JSON.stringify(items)
        writeNext()
    }

    function canEdit() {
        if (ready && !failed) return true
        report("No se pueden modificar los datos de " + filename + "; revisa el archivo y los permisos.")
        return false
    }

    function writeNext() {
        if (writer.running || pending === "") return
        const data = pending
        pending = ""
        writer.command = ["bash", "-c", 'set -eu; d="${XDG_DATA_HOME:-$HOME/.local/share}/quickshell"; mkdir -p "$d"; t=$(mktemp "$d/.save.XXXXXXXX"); trap \'rm -f "$t"\' EXIT; printf "%s" "$2" > "$t"; mv -f "$t" "$d/$1"', "bash", filename, data]
        writer.running = true
    }

    Process {
        id: reader
        command: ["bash", "-c", 'f="${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/$1"; if [ ! -e "$f" ]; then printf "[]"; else cat "$f"; fi', "bash", root.filename]
        running: true
        stdout: StdioCollector { id: output }
        onExited: function(code) {
            try {
                if (code !== 0) throw new Error("read failed")
                const value = JSON.parse(output.text)
                if (!Array.isArray(value)) throw new Error("invalid data")
                root.ready = true
                root.loaded(value)
            } catch (e) {
                root.failed = true
                root.report("No se pudo leer " + root.filename + ". Se conservó el archivo original.")
            }
        }
    }
    Process {
        id: writer
        onExited: function(code) {
            if (code !== 0) root.report("No se pudo guardar " + root.filename + ".")
            root.writeNext()
        }
    }
}
