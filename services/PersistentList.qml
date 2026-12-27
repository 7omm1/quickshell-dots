import QtQuick
import Quickshell
import Quickshell.Io

// Serializes writes and never replaces a file that could not be loaded.
Item {
    id: root
    property string filename
    property var validate: null
    property string writing: ""
    property bool warned: false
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
        if (writing !== "" || pending === "" || retry.running) return
        writing = pending
        pending = ""
        writer.stdinEnabled = true
        writer.running = true
    }

    Timer {
        id: retry
        interval: 5000
        onTriggered: root.writeNext()
    }

    Process {
        id: reader
        command: ["bash", Quickshell.shellPath("scripts/persistent-list.sh"), "read", root.filename]
        running: true
        stdout: StdioCollector { id: output }
        onExited: function(code, status) {
            let value
            try {
                if (code !== 0 || status !== 0) throw new Error("read failed")
                value = JSON.parse(output.text)
                if (!Array.isArray(value) || (root.validate && !root.validate(value))) throw new Error("invalid data")
            } catch (e) {
                root.failed = true
                root.report("No se pudo leer " + root.filename + ". Se conservó el archivo original.")
                return
            }
            root.ready = true
            root.loaded(value)
        }
    }
    Process {
        id: writer
        command: ["bash", Quickshell.shellPath("scripts/persistent-list.sh"), "write", root.filename]
        onStarted: {
            write(root.writing + "\n")
            stdinEnabled = false
        }
        onExited: function(code, status) {
            if (code !== 0 || status !== 0) {
                if (!root.warned) root.report("No se pudo guardar " + root.filename + ". Se reintentará.")
                root.warned = true
                if (!root.pending) root.pending = root.writing
                retry.restart()
            } else {
                root.warned = false
            }
            root.writing = ""
            Qt.callLater(root.writeNext)
        }
    }
}
