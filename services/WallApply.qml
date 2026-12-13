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
    readonly property string libraryPath: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    signal libraryChanged()
    property var onDone: null   // callback opcional tras aplicar

    // ── Aplica un wallpaper (imagen o video) ──
    function apply(path) {
        if (!path || s.applying) return
        s.applying = true
        const isVideo = /\.(mp4|mkv|webm|mov|avi)$/i.test(path)
        const quoted = "'" + path.replace(/'/g, "'\\''") + "'"
        // ffmpeg extrae la paleta también de vídeos (primer frame), así que
        // serializamos SIEMPRE la ruta
        const saveCmd = "printf '%s' " + quoted + " > \"$HOME/.cache/quickshell_last_wallpaper\"; "
        const cmd = saveCmd +
            (isVideo
                ? "pkill -x mpvpaper 2>/dev/null; sleep 0.4; " +
                  "HZ=$(hyprctl monitors -j 2>/dev/null | grep -oE '\"refreshRate\":[0-9.]+' | head -n1 | cut -d: -f2); " +
                  "HZ=${HZ:-60}; " +
                  "mpvpaper -f -p -a FULL -o \"loop no-audio hwdec=auto panscan=1.0 video-sync=display-vdrop display-fps-override=$HZ interpolation=yes tscale=linear\" ALL " + quoted +
                  " >/dev/null 2>&1 &"
                : "pkill -x mpvpaper 2>/dev/null; sleep 0.4; " +
                  "if command -v awww >/dev/null 2>&1; then " +
                  "awww img " + quoted + " --transition-type grow --transition-duration 1.2 --transition-fps 60; " +
                  "else swww img " + quoted + " --transition-type grow --transition-duration 1.2 --transition-fps 60; fi")
        applyProc.wasVideo = isVideo
        applyProc.appliedPath = path
        applyProc.command = ["bash", "-c", cmd]
        applyProc.running = true
    }

    Process {
        id: applyProc
        property bool wasVideo: false
        property string appliedPath: ""
        onExited: {
            s.applying = false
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
