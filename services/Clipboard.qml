pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Historial del portapapeles sobre cliphist + wl-clipboard.
//
// - Arranca los watchers de wl-paste (texto e imágenes) si no hay uno vivo.
// - Expone el historial como [{ id, kind: "text"|"image", text, path }].
// - Los fijados se guardan aparte (JSON + copia del contenido) para que
//   sobrevivan a `cliphist wipe` y a la rotación del historial.
Singleton {
    id: root

    property var items: []
    property var pins: []

    readonly property string cacheDir:  (Quickshell.env("XDG_CACHE_HOME") || "") !== ""
        ? Quickshell.env("XDG_CACHE_HOME") + "/quickshell-clipboard"
        : Quickshell.env("HOME") + "/.cache/quickshell-clipboard"
    readonly property string pinsDir:  Quickshell.env("HOME") + "/.local/share/quickshell/clipboard-pins"
    readonly property string pinsFile: Quickshell.env("HOME") + "/.local/share/quickshell/clipboard-pins.json"

    // ═══ Ciclo de vida ══════════════════════════════════════════════
    Component.onCompleted: {
        loadPins.running = true
        refresh()
    }

    Connections {
        target: UIState
        function onClipboardOpenChanged() {
            if (UIState.clipboardOpen) root.refresh()
        }
    }

    // Mientras el panel está abierto, refleja los cambios con rapidez.
    Timer {
        interval: 1400
        repeat: true
        running: UIState.clipboardOpen
        onTriggered: root.refresh()
    }

    // ═══ Watchers de wl-clipboard ═══════════════════════════════════
    // Se lanzan como hijos del shell: al recargar Quickshell mueren con la
    // instancia anterior y la nueva vuelve a arrancarlos. cliphist deduplica,
    // así que un solapamiento breve no ensucia el historial.
    Process {
        id: textWatch
        running: true
        command: ["wl-paste", "--type", "text", "--watch", "cliphist", "store"]
        onExited: (code) => { if (code !== 0) watchRetry.restart() }
    }

    Process {
        id: imageWatch
        running: true
        command: ["wl-paste", "--type", "image", "--watch", "cliphist", "store"]
        onExited: (code) => { if (code !== 0) watchRetry.restart() }
    }

    Timer {
        id: watchRetry
        interval: 5000
        onTriggered: {
            if (!textWatch.running) textWatch.running = true
            if (!imageWatch.running) imageWatch.running = true
        }
    }

    // ═══ Lectura del historial ══════════════════════════════════════
    function refresh() {
        if (!listProc.running && !clearKindProc.running) listProc.running = true
    }

    Process {
        id: listProc
        command: ["bash", "-c",
            "export LC_ALL=C; " +
            "dir=\"$1\"; mkdir -p \"$dir\"; " +
            "cliphist list 2>/dev/null | head -n 250 | while IFS= read -r line; do " +
            "  id=\"${line%%$'\\t'*}\"; content=\"${line#*$'\\t'}\"; " +
            "  [ -z \"$id\" ] && continue; " +
            "  case \"$content\" in " +
            "    '[[ binary data'*) " +
            "      f=\"$dir/$id.png\"; " +
            "      [ -s \"$f\" ] || cliphist decode \"$id\" > \"$f\" 2>/dev/null; " +
            "      printf '%s\\tI\\t%s\\t%s\\n' \"$id\" \"$f\" \"$content\" ;; " +
            "    *) printf '%s\\tT\\t%s\\n' \"$id\" \"$content\" ;; " +
            "  esac; " +
            "done", "bash", root.cacheDir]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!clearKindProc.running) root.parseList(this.text || "")
            }
        }
    }

    function parseList(raw) {
        const out = []
        const lines = String(raw).split("\n")
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i]
            if (line === "") continue
            const t1 = line.indexOf("\t")
            if (t1 < 0) continue
            const t2 = line.indexOf("\t", t1 + 1)
            if (t2 < 0) continue
            const id = line.substring(0, t1)
            const kind = line.substring(t1 + 1, t2)
            const rest = line.substring(t2 + 1)
            if (kind === "I") {
                const t3 = rest.indexOf("\t")
                const path = t3 >= 0 ? rest.substring(0, t3) : rest
                const desc = t3 >= 0 ? rest.substring(t3 + 1) : "Imagen"
                out.push({ id: id, kind: "image", text: desc, path: path })
            } else {
                out.push({ id: id, kind: "text", text: rest, path: "" })
            }
        }
        root.items = out
    }

    // ═══ Acciones sobre el historial ════════════════════════════════
    function copyEntry(entry) {
        if (!entry) return
        if (entry.type === "pin") {
            if (entry.kind === "image")
                Quickshell.execDetached(["bash", "-c", 'wl-copy --type image/png < "$1"', "bash", entry.path])
            else
                Quickshell.execDetached(["bash", "-c", 'wl-copy < "$1"', "bash", entry.path])
            return
        }
        const mime = entry.kind === "image" ? "image/png" : "text/plain"
        Quickshell.execDetached(["bash", "-c",
            'cliphist decode "$1" | wl-copy --type "$2"', "bash", String(entry.id), mime])
    }

    Process {
        id: deleteProc
        onExited: { root.refresh(); root.cleanCache() }
    }

    function deleteEntry(entry) {
        if (!entry) return
        if (entry.type === "pin") {
            root.unpin(entry)
            const original = root.items.find(item => String(item.id) === String(entry.sourceId))
            if (!original) return
            entry = original
        }
        deleteProc.command = ["bash", "-c",
            'cliphist list | grep -m1 "^$1"$\'\\t\' | cliphist delete; rm -f "$2"',
            "bash", String(entry.id), entry.path || ""]
        deleteProc.running = true
    }

    Process {
        id: clearKindProc
        onExited: Qt.callLater(root.refresh)
    }

    function clearKind(kind) {
        if (clearKindProc.running || (kind !== "text" && kind !== "image")) return
        if (listProc.running) listProc.running = false
        clearKindProc.command = ["bash", "-c",
            'mapfile -t lines < <(cliphist list); for line in "${lines[@]}"; do ' +
            'content="${line#*$\'\\t\'}"; ' +
            'case "$content" in "[[ binary data"*) type=image ;; *) type=text ;; esac; ' +
            '[ "$type" = "$1" ] && printf "%s\\n" "$line" | cliphist delete; ' +
            'done; if [ "$1" = image ]; then rm -f "$2"/*.png; fi',
            "bash", kind, root.cacheDir]
        clearKindProc.running = true
    }

    Process {
        id: wipeProc
        onExited: { root.items = []; root.cleanCache() }
    }

    function clearHistory() {
        wipeProc.command = ["bash", "-c", 'cliphist wipe; rm -f "$1"/*.png', "bash", root.cacheDir]
        wipeProc.running = true
    }

    // Borra previews de imágenes que ya no están en el historial.
    function cleanCache() {
        const keep = {}
        for (let i = 0; i < root.items.length; i++)
            if (root.items[i].kind === "image") keep[root.items[i].path] = true
        Quickshell.execDetached(["bash", "-c",
            'dir="$1"; shift; for f in "$dir"/*.png; do [ -e "$f" ] || continue; ' +
            'k=0; for x in "$@"; do [ "$x" = "$f" ] && { k=1; break; }; done; ' +
            '[ "$k" = 0 ] && rm -f "$f"; done',
            "bash", root.cacheDir].concat(Object.keys(keep)))
    }

    // ═══ Fijados ════════════════════════════════════════════════════
    function isPinned(item) {
        if (!item || item.id === undefined) return false
        for (let i = 0; i < root.pins.length; i++)
            if (String(root.pins[i].sourceId) === String(item.id)) return true
        return false
    }

    function togglePin(entry) {
        if (!entry) return
        if (entry.type === "pin") {
            unpin(entry)
            return
        }
        for (let i = 0; i < root.pins.length; i++) {
            if (String(root.pins[i].sourceId) === String(entry.id)) {
                unpin(root.pins[i])
                return
            }
        }
        pinItem(entry)
    }

    function pinItem(item) {
        const key = String(Date.now())
        const file = root.pinsDir + "/" + key + (item.kind === "image" ? ".png" : ".txt")
        pinProc.pending = {
            key: key,
            kind: item.kind,
            text: item.text || "",
            path: file,
            sourceId: item.id
        }
        pinProc.command = ["bash", "-c",
            'mkdir -p "$1"; if [ "$2" = image ]; then cp -- "$3" "$4"; else cliphist decode "$5" > "$4"; fi',
            "bash", root.pinsDir, item.kind, item.path || "", file, String(item.id)]
        pinProc.running = true
    }

    Process {
        id: pinProc
        property var pending: null
        onExited: (code) => {
            const p = pending
            pending = null
            if (!p || code !== 0) return
            const next = root.pins.slice()
            next.unshift(p)
            root.pins = next
            root.savePins()
        }
    }

    function unpin(pin) {
        if (!pin) return
        const next = []
        for (let i = 0; i < root.pins.length; i++)
            if (root.pins[i].key !== pin.key) next.push(root.pins[i])
        root.pins = next
        root.savePins()
        Quickshell.execDetached(["bash", "-c", 'rm -f "$1"', "bash", pin.path || ""])
    }

    function savePins() {
        Quickshell.execDetached(["bash", "-c",
            'mkdir -p "$(dirname "$1")"; printf %s "$2" > "$1"',
            "bash", root.pinsFile, JSON.stringify(root.pins)])
    }

    Process {
        id: loadPins
        command: ["bash", "-c", 'cat "$1" 2>/dev/null', "bash", root.pinsFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (this.text || "").trim()
                if (raw === "") { root.pins = []; return }
                try {
                    const arr = JSON.parse(raw)
                    root.pins = Array.isArray(arr) ? arr : []
                } catch (e) {
                    root.pins = []
                }
            }
        }
    }
}
