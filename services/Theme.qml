pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // ═══════════════════════════════════════════════════════════════
    //  THEME ENGINE STATE — Multi-palette + Pywal support
    // ═══════════════════════════════════════════════════════════════
    readonly property string defaultTheme: "petrol-copper"
    property string currentTheme: defaultTheme
    property bool usePywal: false

    readonly property var themeList: [
        { id: "petrol-copper",     name: "Copper × Petrol × Acid",              icon: "⚗" },
        { id: "burgundy-sage",     name: "Burgundy × Sage × Tangerine",         icon: "🍷" },
        { id: "cobalt-amber",      name: "Cobalt × Amber × Vermilion",          icon: "🔷" },
        { id: "plum-olive",        name: "Plum × Olive × Electric Lime",        icon: "🟣" },
        { id: "slate-terracotta",  name: "Slate × Terracotta × Cyan",           icon: "🌊" },
        { id: "chocolate-scarlet", name: "Chocolate × Lavender Grey × Scarlet", icon: "🍫" },
        { id: "pywal",             name: "Pywal Wallpaper",                     icon: "🎨" }
    ]

    // Cada paleta son EXACTAMENTE tres colores: dos bases complementarias
    // (c1/c2) y un tercero que resalta (c3). No se añaden negros, blancos ni
    // derivados extra dentro de la paleta.
    readonly property var palettes: ({
        "petrol-copper":     { c1: "#245B58", c2: "#B76E45", c3: "#D6DC42" },
        "burgundy-sage":     { c1: "#713B48", c2: "#829477", c3: "#F18A42" },
        "cobalt-amber":      { c1: "#315B9A", c2: "#C49A45", c3: "#E34C38" },
        "plum-olive":        { c1: "#69445F", c2: "#777D3C", c3: "#D2F044" },
        "slate-terracotta":  { c1: "#526C7B", c2: "#B76549", c3: "#54D6D0" },
        "chocolate-scarlet": { c1: "#694A37", c2: "#8D849A", c3: "#ED414B" }
    })

    // Construye la paleta a partir de los tres colores, sin inventar tonos:
    // c1 es el fondo, c2 las superficies y c3 el acento que resalta.
    function _trioPalette(p) {
        return {
            bgBase:     p.c1,
            bgCard:     p.c2,
            bgElevated: p.c2,
            fg:         "#F4F1E8",
            accent:     p.c3,
            gold:       p.c3,
            rose:       p.c3,
            pine:       p.c2,
            foam:       p.c1,
            iris:       p.c2
        }
    }

    readonly property var resolvedPalettes: {
        const out = {}
        for (const id in palettes) out[id] = _trioPalette(palettes[id])
        return out
    }

    readonly property var currentThemeEntry: {
        for (let i = 0; i < themeList.length; i++) {
            if (themeList[i].id === currentTheme) return themeList[i]
        }
        return themeList[0]
    }

    // Muestras de color de una paleta para las cards del selector.
    // Son las tres únicas piezas de cada paleta: base 1, base 2 y resalte.
    // Pywal se lee en vivo, así refleja los colores del wallpaper actual.
    function swatches(themeId) {
        if (themeId === "pywal")
            return [bgShell, foam, accent]

        const p = resolvedPalettes[themeId]
        if (!p) return []
        return [p.foam, p.pine, p.accent]
    }

    // ═══════════════════════════════════════════════════════════════
    //  BACKGROUNDS — Glassmorphism depth layers (Initialized to Rosé Pine)
    // ═══════════════════════════════════════════════════════════════
    property color bgShell:     Qt.rgba(0.078, 0.071, 0.114, 0.80)
    property color bgCard:      Qt.rgba(0.122, 0.114, 0.180, 0.74)
    property color bgCardHover: Qt.rgba(0.172, 0.164, 0.250, 0.84)
    property color bgInput:     Qt.rgba(0.068, 0.061, 0.104, 0.88)
    property color bgSurface:   Qt.rgba(1.0, 1.0, 1.0, 0.07)
    property color bgOverlay:   Qt.rgba(0.0, 0.0, 0.0, 0.45)

    // ═══════════════════════════════════════════════════════════════
    //  TEXT HIERARCHY — Refined legibility scale
    // ═══════════════════════════════════════════════════════════════
    property color fg:          "#e0def4"
    property color fgDim:       "#908caa"
    property color fgMute:      "#6e6a86"
    property color fgSubtle:    "#524f67"

    // ═══════════════════════════════════════════════════════════════
    //  ACCENT COLORS — Multi-theme & Pywal-updatable palette
    // ═══════════════════════════════════════════════════════════════
    property color accent:      "#c4a7e7"
    property color gold:        "#f6c177"
    property color rose:        "#eb6f92"
    property color pine:        "#31748f"
    property color foam:        "#9ccfd8"
    property color iris:        "#ebbcba"

    // ═══════════════════════════════════════════════════════════════
    //  BORDERS — Glass depth system (Refined Glass + Minimal Ink)
    // ═══════════════════════════════════════════════════════════════
    property color border:       Qt.rgba(1.0, 1.0, 1.0, 0.06)
    property color borderSep:    Qt.rgba(1.0, 1.0, 1.0, 0.08)
    property color borderCard:   Qt.rgba(1.0, 1.0, 1.0, 0.09)
    // Foco/selección neutro: el acento celeste queda reservado a iconos,
    // indicadores y texto. Nunca como borde de hover/selección.
    property color borderFocus:  Qt.rgba(1.0, 1.0, 1.0, 0.16)
    property color borderAccent: "#c4a7e7"

    // ═══════════════════════════════════════════════════════════════
    //  GEOMETRY — Consistent spacing and radii
    // ═══════════════════════════════════════════════════════════════
    readonly property int radiusSm: 8
    readonly property int radiusMd: 12
    readonly property int radiusLg: 18
    readonly property int radiusXl: 22
    readonly property int panelR:   20
    readonly property int barH:     44
    readonly property int monitorR: 0

    // ═══════════════════════════════════════════════════════════════
    //  TYPOGRAPHY — JetBrains Nerd Font + scale tokens
    // ═══════════════════════════════════════════════════════════════
    readonly property string font:    "JetBrainsMono Nerd Font"
    readonly property int    fontXs:  10
    readonly property int    fontSm:  11
    readonly property int    fontMd:  13
    readonly property int    fontLg:  15
    readonly property int    fontXl:  18
    readonly property int    font2xl: 22
    readonly property int    font3xl: 28

    // ═══════════════════════════════════════════════════════════════
    //  ANIMATION TOKENS — Caelestia-inspired (OutQuart, shorter durations)
    // ═══════════════════════════════════════════════════════════════
    readonly property int animFast:     100
    readonly property int animNormal:   180
    readonly property int animPanel:    280
    readonly property int animPanelOut: 220
    readonly property int animSlow:     350
    readonly property int animRing:     800

    // ═══════════════════════════════════════════════════════════════
    //  PALETTE APPLICATION & PERSISTENCE
    // ═══════════════════════════════════════════════════════════════
    function _setGlassLayers(baseHex, cardHex, accentHex, elevatedHex) {
        const b = Qt.color(baseHex)
        const c = Qt.color(cardHex)
        const e = elevatedHex
            ? Qt.color(elevatedHex)
            : Qt.rgba(Math.min(1, c.r + 0.05), Math.min(1, c.g + 0.05), Math.min(1, c.b + 0.07), 1.0)

        root.bgShell     = Qt.rgba(b.r, b.g, b.b, 0.80)
        root.bgCard      = Qt.rgba(c.r, c.g, c.b, 0.74)
        root.bgCardHover = Qt.rgba(e.r, e.g, e.b, 0.88)
        root.bgInput     = Qt.rgba(b.r, b.g, b.b, 0.90)
        root.bgSurface   = Qt.rgba(e.r, e.g, e.b, 0.30)

        root.borderAccent = accentHex
        root.borderFocus  = Qt.rgba(1.0, 1.0, 1.0, 0.16)
    }

    function _mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1.0)
    }

    function _mul(c, factor) {
        return Qt.rgba(Math.min(1, c.r * factor), Math.min(1, c.g * factor), Math.min(1, c.b * factor), 1.0)
    }

    function _shifted(c, deg, sat, val) {
        const h = (c.hsvHue >= 0 ? (c.hsvHue + deg / 360 + 1) % 1 : 0.58)
        return Qt.hsva(h, sat, val, 1.0)
    }

    // Construye la paleta completa desde colores hex extraídos del wallpaper
    function _applyWallpaperPalette(hexLines) {
        const cols = []
        for (const line of hexLines) {
            const m = line.match(/#[0-9A-Fa-f]{6}/)
            if (!m) continue
            const c = Qt.color(m[0])
            cols.push({
                hex: m[0],
                c: c,
                lum: 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b,
                sat: c.hsvSaturation
            })
        }
        if (cols.length === 0) { root.applyTheme(root.defaultTheme, false); return }

        cols.sort((a, b) => a.lum - b.lum)
        const darkP = cols[0]
        const lightP = cols[cols.length - 1]
        const isLight = darkP.lum > 0.45

        const bgHex = (isLight ? lightP : darkP).hex
        const fgP = isLight ? darkP : lightP
        let fgC = fgP.c
        // Garantiza contraste cuando el wallpaper no tiene tonos muy claros/oscuros
        if (!isLight && fgP.lum < 0.72)
            fgC = _mix(fgC, Qt.color("#ffffff"), Math.min(0.6, (0.75 - fgP.lum) * 0.8))
        if (isLight && fgP.lum > 0.32)
            fgC = _mix(fgC, Qt.color("#000000"), Math.min(0.6, (fgP.lum - 0.22) * 0.8))
        const fgHex = fgC.toString()
        const b = Qt.color(bgHex)
        const cardHex = (isLight
            ? _mix(b, Qt.color("#000000"), 0.08)
            : _mix(b, Qt.color("#ffffff"), 0.05)).toString()

        // Acento base: el color más vivaz en rango medio
        let accs = cols.filter(p =>
            p.hex !== bgHex && p.hex !== fgHex &&
            p.sat > 0.22 && p.lum > (isLight ? 0.35 : 0.18) && p.lum < 0.92)
            .sort((x, y) => y.sat - x.sat)
        if (accs.length === 0) {
            // Wallpaper poco saturado: sintetiza tono desde el más medio
            const midT = cols.reduce((best, p) =>
                Math.abs(p.lum - 0.5) < Math.abs(best.lum - 0.5) ? p : best, cols[0])
            accs = [{ c: midT.c }]
        }

        const f = Qt.color(fgHex)
        root.fg       = fgHex
        root.fgDim    = _mix(f, b, 0.32)
        root.fgMute   = _mix(f, b, 0.52)
        root.fgSubtle = _mix(f, b, 0.74)

        // Familia armónica: variaciones de tono del acento dominante
        const A = accs[0].c
        root.accent = _shifted(A, 0,   isLight ? 0.60 : 0.70, isLight ? 0.55 : 0.85)
        root.gold   = _shifted(A, 35,  isLight ? 0.55 : 0.60, isLight ? 0.60 : 0.85)
        root.rose   = _shifted(A, -45, isLight ? 0.55 : 0.65, isLight ? 0.55 : 0.80)
        root.pine   = _shifted(A, 140, isLight ? 0.45 : 0.50, isLight ? 0.50 : 0.75)
        root.foam   = _shifted(A, 175, isLight ? 0.45 : 0.50, isLight ? 0.50 : 0.80)
        root.iris   = _shifted(A, 265, isLight ? 0.45 : 0.55, isLight ? 0.55 : 0.80)

        root._setGlassLayers(bgHex, cardHex, root.accent)
    }

    function _toHex(r, g, b) {
        const cl = v => Math.max(0, Math.min(255, Math.round(v)))
        return "#" + [r, g, b].map(v => {
            const s = cl(v).toString(16)
            return s.length < 2 ? "0" + s : s
        }).join("")
    }

    // Decodifica el stream RGB24 crudo (hex de ffmpeg+od) y deriva la paleta
    function _applyWallpaperPixels(hexStream, w, h) {
        const t = (hexStream || "").replace(/[^0-9a-fA-F]/g, "")
        if (t.length < w * h * 6) { root.applyTheme(root.defaultTheme, false); return }

        const buckets = {}
        let brightest = null
        let darkest = null
        for (let p = 0; p < w * h; p++) {
            const r = parseInt(t.substr(p * 6, 2), 16)
            const g = parseInt(t.substr(p * 6 + 2, 2), 16)
            const b = parseInt(t.substr(p * 6 + 4, 2), 16)
            const lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
            if (brightest === null || lum > brightest.lum) brightest = { lum: lum, hex: _toHex(r, g, b) }
            if (darkest === null || lum < darkest.lum) darkest = { lum: lum, hex: _toHex(r, g, b) }
            const key = (r >> 4) + "," + (g >> 4) + "," + (b >> 4)
            const c = buckets[key] || (buckets[key] = { n: 0, r: 0, g: 0, b: 0 })
            c.n++; c.r += r; c.g += g; c.b += b
        }

        const freq = []
        for (const k in buckets) freq.push(buckets[k])
        freq.sort((a, b) => b.n - a.n)

        const hexes = []
        for (const c of freq) {
            if (hexes.length >= 10) break
            const col = Qt.color(_toHex(c.r / c.n, c.g / c.n, c.b / c.n))
            let separated = true
            for (const e of hexes) {
                const d = Qt.color(e)
                if (Math.abs(d.r - col.r) * 2 + Math.abs(d.g - col.g) * 3 + Math.abs(d.b - col.b) < 90) {
                    separated = false
                    break
                }
            }
            if (separated) hexes.push(col.toString())
        }
        if (!hexes.includes(brightest.hex)) hexes.push(brightest.hex)
        if (!hexes.includes(darkest.hex)) hexes.push(darkest.hex)
        root._applyWallpaperPalette(hexes)
    }

    function applyTheme(themeId, saveToDisk = true) {
        if (themeId === "pywal") {
            root.currentTheme = "pywal"
            root.usePywal = true
            walProc.running = true
            if (saveToDisk) {
                saveThemeProc.command = ["bash", "-c", "printf '%s' 'pywal' > ~/.cache/quickshell_theme"]
                saveThemeProc.running = true
            }
            return
        }

        const target = (themeId in root.resolvedPalettes) ? themeId : root.defaultTheme
        const p = root.resolvedPalettes[target]
        root.currentTheme = target
        root.usePywal = false

        // El texto es un neutro fijo de la interfaz (no forma parte de la
        // paleta). Su jerarquía se resuelve con opacidad, sin mezclar tonos.
        const f = Qt.color(p.fg)
        root.fg       = p.fg
        root.fgDim    = Qt.rgba(f.r, f.g, f.b, 0.72)
        root.fgMute   = Qt.rgba(f.r, f.g, f.b, 0.52)
        root.fgSubtle = Qt.rgba(f.r, f.g, f.b, 0.34)

        root.accent   = p.accent
        root.gold     = p.gold
        root.rose     = p.rose
        root.pine     = p.pine
        root.foam     = p.foam
        root.iris     = p.iris

        _setGlassLayers(p.bgBase, p.bgCard, p.accent, p.bgElevated)

        if (saveToDisk) {
            saveThemeProc.command = ["bash", "-c", "printf '%s' '" + root.currentTheme + "' > ~/.cache/quickshell_theme"]
            saveThemeProc.running = true
        }
    }

    function nextTheme() {
        let idx = 0
        for (let i = 0; i < root.themeList.length; i++) {
            if (root.themeList[i].id === root.currentTheme) {
                idx = i
                break
            }
        }
        const nextIdx = (idx + 1) % root.themeList.length
        applyTheme(root.themeList[nextIdx].id)
    }

    function prevTheme() {
        let idx = 0
        for (let i = 0; i < root.themeList.length; i++) {
            if (root.themeList[i].id === root.currentTheme) {
                idx = i
                break
            }
        }
        const prevIdx = (idx - 1 + root.themeList.length) % root.themeList.length
        applyTheme(root.themeList[prevIdx].id)
    }

    // Legacy helpers — togglePaletteMode() now cycles through all themes!
    function resetDefaultPalette() {
        applyTheme(root.defaultTheme)
    }

    function reloadWalColors() {
        if (root.usePywal || root.currentTheme === "pywal") {
            walProc.running = true
        } else {
            applyTheme(root.currentTheme, false)
        }
    }

    function togglePaletteMode() {
        nextTheme()
    }

    // ═══════════════════════════════════════════════════════════════
    //  LIVE WATCHER & IO PROCESSES
    //  Allows changing theme from CLI: echo "gruvbox" > ~/.cache/quickshell_theme
    // ═══════════════════════════════════════════════════════════════
    Timer {
        interval: 1500
        running: true
        repeat: true
        onTriggered: loadSavedThemeProc.running = true
    }

    Process {
        id: saveThemeProc
        command: ["bash", "-c", "true"]
    }

    Process {
        id: loadSavedThemeProc
        command: ["bash", "-c", "cat ~/.cache/quickshell_theme 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const saved = (this.text || "").trim()
                if (saved !== "" && saved !== root.currentTheme && (saved === "pywal" || (saved in root.palettes))) {
                    root.applyTheme(saved, false)
                }
            }
        }
    }

    Process {
        id: walProc
        // 1) Si existe un cache real de pywal, lo usa.
        // 2) Si no, muestrea píxeles del último wallpaper con ffmpeg (rgb24 + od),
        //    que siempre está en el PATH del sistema que ve quickshell.
        command: ["bash", "-c",
            "if [ -s \"$HOME/.cache/wal/colors.json\" ]; then " +
            "cat \"$HOME/.cache/wal/colors.json\"; exit 0; fi; " +
            "IMG=\"$(cat \"$HOME/.cache/quickshell_last_wallpaper\" 2>/dev/null)\"; " +
            "if [ -z \"$IMG\" ] || [ ! -f \"$IMG\" ]; then " +
            "IMG=\"$(find \"$HOME/Pictures/Wallpapers\" -maxdepth 1 -type f " +
            "\\( -iname \"*.jpg\" -o -iname \"*.jpeg\" -o -iname \"*.png\" -o -iname \"*.webp\" \\) " +
            "2>/dev/null | sort | head -n1)\"; fi; " +
            "[ -n \"$IMG\" ] && [ -f \"$IMG\" ] || exit 1; " +
            "ffmpeg -y -i \"$IMG\" -vframes 1 -vf \"scale=40:22\" -f rawvideo -pix_fmt rgb24 pipe: " +
            "2>/dev/null | od -An -v -tx1 | tr -d \" \\n\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = (this.text || "").trim()
                if (t === "") {
                    root.applyTheme(root.defaultTheme, false)
                    return
                }

                // Cache de pywal real (JSON)
                if (t.startsWith("{")) {
                    try {
                        const data = JSON.parse(t)
                        const c = data.colors
                        const sp = data.special
                        let baseHex = "#14121d"
                        let cardHex = "#1f1d2e"

                        if (sp && sp.background) {
                            baseHex = sp.background
                            const bb = Qt.color(sp.background)
                            cardHex = Qt.rgba(Math.min(1, bb.r + 0.04), Math.min(1, bb.g + 0.04), Math.min(1, bb.b + 0.05), 1.0).toString()
                        }
                        if (sp && sp.foreground) {
                            root.fg = sp.foreground
                            const f = Qt.color(sp.foreground)
                            root.fgDim    = _mix(f, Qt.color(baseHex), 0.32)
                            root.fgMute   = _mix(f, Qt.color(baseHex), 0.52)
                            root.fgSubtle = _mix(f, Qt.color(baseHex), 0.74)
                        }
                        if (c) {
                            if (c.color4) root.accent = c.color4
                            if (c.color3) root.gold   = c.color3
                            if (c.color1) root.rose   = c.color1
                            if (c.color2) root.pine   = c.color2
                            if (c.color6) root.foam   = c.color6
                            if (c.color5) root.iris   = c.color5
                        }
                        root._setGlassLayers(baseHex, cardHex, root.accent)
                    } catch (e) {
                        root.applyTheme(root.defaultTheme, false)
                    }
                    return
                }

                // Extracción nativa: píxeles RGB de ffmpeg
                root._applyWallpaperPixels(t, 40, 22)
            }
        }
    }

    Component.onCompleted: {
        applyTheme(root.currentTheme, false)
        loadSavedThemeProc.running = true
    }
}
