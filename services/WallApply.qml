pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import "."

// Singleton: aplicación de wallpapers usada por el carrusel del LeftSidebar.
// Fuente de verdad sobre el fondo activo: la guarda en ~/.cache/quickshell_last_wallpaper.
Singleton {
    id: s

    // Ruta del wallpaper aplicado actualmente (vacío = desconocido)
    property string applied: ""
    property bool applying: false
    property string error: ""
    readonly property string libraryPath: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    signal libraryChanged()
    property var onDone: null   // callback opcional tras aplicar

    // ── Aplica un wallpaper (imagen o video) ──
    function apply(path) {
        if (!path || s.applying) return
        s.applying = true
        s.error = ""
        const isVideo = /\.(mp4|mkv|webm|mov|avi)$/i.test(path)
        const quoted = "'" + path.replace(/'/g, "'\\''") + "'"
        const saveCmd = "mkdir -p \"$HOME/.cache\" && printf '%s' " + quoted + " > \"$HOME/.cache/quickshell_last_wallpaper\""
        const controller = "'" + (Quickshell.shellDir + "/scripts/live-wallpaper.py").replace(/'/g, "'\\''") + "'"
        const stopController = "python3 " + controller + " --stop; "
        const cmd = "[ -f " + quoted + " ] || { echo 'No se encontró el archivo.' >&2; exit 1; }; " +
            (isVideo
                ? "command -v mpvpaper >/dev/null 2>&1 || { echo 'Instala mpvpaper para usar fondos de video.' >&2; exit 1; }; " +
                  stopController + "pkill -x mpvpaper 2>/dev/null; sleep 0.4; " +
                  "python3 " + controller + " " + quoted +
                  " >/dev/null 2>&1 & pid=$!; sleep 1; " +
                  "kill -0 \"$pid\" 2>/dev/null || { echo 'No se pudo iniciar el fondo de video.' >&2; exit 1; }; "
                : "if command -v awww >/dev/null 2>&1; then wallpaper_cmd=awww; " +
                  "elif command -v swww >/dev/null 2>&1; then wallpaper_cmd=swww; " +
                  "else echo 'Instala awww o swww para usar fondos de imagen.' >&2; exit 1; fi; " +
                  "\"$wallpaper_cmd\" img " + quoted + " --transition-type grow --transition-duration 1.2 --transition-fps 60 || exit 1; " +
                  stopController + "pkill -x mpvpaper 2>/dev/null || true; ") + saveCmd
        applyProc.wasVideo = isVideo
        applyProc.appliedPath = path
        applyProc.command = ["bash", "-c", cmd]
        applyProc.running = true
    }

    Process {
        id: applyProc
        property bool wasVideo: false
        property string appliedPath: ""
        stderr: StdioCollector { id: applyError }
        onExited: function (code) {
            s.applying = false
            if (code !== 0) {
                s.error = applyError.text.trim() || "No se pudo aplicar el fondo."
                s.onDone = null
                return
            }
            s.applied = appliedPath
            // El tema dinámico re-extrae la paleta del nuevo fondo
            if (!wasVideo && Theme.currentTheme === "pywal") Theme.reloadWalColors()
            if (s.onDone) { const f = s.onDone; s.onDone = null; f() }
        }
    }

    // Al arrancar, recupera el último wallpaper aplicado desde la caché
    Component.onCompleted: readLast.running = true

    Process {
        id: readLast
        command: ["bash", "-c", "cat \"$HOME/.cache/quickshell_last_wallpaper\" 2>/dev/null; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text.trim()
                if (p !== "") s.applied = p
            }
        }
    }
}
