pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // ═══════════════════════════════════════════════════════════════
    //  THEME ENGINE STATE — Multi-palette + Pywal support
    // ═══════════════════════════════════════════════════════════════
    readonly property string defaultTheme: "forest-vermilion"
    property string currentTheme: defaultTheme
    property bool usePywal: false
    property bool ready: false

    readonly property var themeList: [
        { id: "forest-vermilion",   name: "Cream × Forest × Vermilion" },
        { id: "aubergine-amber",    name: "Aubergine × Bone × Amber" },
        { id: "midnight-lime",      name: "Midnight × Periwinkle × Lime" },
        { id: "ocean-coral",        name: "Ocean × Ice × Coral" },
        { id: "sand-teal",          name: "Sand × Ink × Teal" },
        { id: "pywal",              name: "Pywal Wallpaper" }
    ]

    // Cada paleta son EXACTAMENTE tres colores: fondo, texto y acento.
    // No se añaden negros, blancos ni derivados extra dentro de la paleta.
    readonly property var palettes: ({
        "forest-vermilion": { bg: "#EEE2CB", fg: "#1B4532", accent: "#EE4129" },
        "aubergine-amber":  { bg: "#2B1C33", fg: "#D9D3CC", accent: "#FF8C12" },
        "midnight-lime":    { bg: "#8E7FE3", fg: "#1E1830", accent: "#C6FF24" },
        "ocean-coral":      { bg: "#102B46", fg: "#DCEFF4", accent: "#FF755C" },
        "sand-teal":        { bg: "#F2D3A2", fg: "#372E3C", accent: "#087F8C" }
    })

    // Construye la paleta a partir de los tres colores, sin inventar tonos:
    // bg es el fondo (y las superficies), fg el texto y accent el resalte.
    function _trioPalette(p) {
        return {
            bgBase:     p.bg,
            bgCard:     p.bg,
            bgElevated: p.bg,
            fg:         p.fg,
            accent:     p.accent,
            gold:       p.accent,
            rose:       p.accent,
            pine:       p.fg,
            foam:       p.bg,
            iris:       p.fg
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
            return [primary, secondary, accent]

        const p = resolvedPalettes[themeId]
        if (!p) return []
        return [p.bgBase, p.fg, p.accent]
    }

    // ═══════════════════════════════════════════════════════════════
    //  ROLES — 60 % primario · 30 % secundario · 10 % acento
    //  El primario domina fondos y superficies grandes; el secundario
    //  (texto) tiñe cards, controles y estados de hover; el acento se
    //  reserva para iconos activos, indicadores y selección.
    // ═══════════════════════════════════════════════════════════════
    property color primary:     "#EEE2CB"
    property color secondary:   "#1B4532"

    // ── Backgrounds (primario) ─────────────────────────────────────
    property color bgShell:     Qt.rgba(0.933, 0.886, 0.796, 0.86)
    property color bgCard:      Qt.rgba(0.817, 0.800, 0.712, 0.80)
    property color bgCardHover: Qt.rgba(0.718, 0.726, 0.640, 0.92)
    property color bgInput:     Qt.rgba(0.875, 0.843, 0.754, 0.90)
    property color bgSurface:   Qt.rgba(0.106, 0.271, 0.196, 0.10)
    property color bgOverlay:   Qt.rgba(0.933, 0.886, 0.796, 0.55)

    // ═══════════════════════════════════════════════════════════════
    //  TEXT HIERARCHY — siempre derivada del secundario
    // ═══════════════════════════════════════════════════════════════
    property color fg:          "#1B4532"
    property color fgDim:       Qt.rgba(0.106, 0.271, 0.196, 0.72)
    property color fgMute:      Qt.rgba(0.106, 0.271, 0.196, 0.52)
    property color fgSubtle:    Qt.rgba(0.106, 0.271, 0.196, 0.34)

    // ═══════════════════════════════════════════════════════════════
    //  ACCENT — único resalte permitido (10 %)
    //  Los antiguos tokens de color se mantienen como alias del acento
    //  para que ningún módulo introduzca tonos fuera de la paleta.
    // ═══════════════════════════════════════════════════════════════
    property color accent:      "#EE4129"
    property color gold:        "#EE4129"
    property color rose:        "#EE4129"
    property color pine:        "#EE4129"
    property color foam:        "#EE4129"
    property color iris:        "#EE4129"

    // ═══════════════════════════════════════════════════════════════
    //  BORDERS & TINTS — derivados del secundario, sin blancos/negros
    // ═══════════════════════════════════════════════════════════════
    readonly property color border:       Qt.rgba(fg.r, fg.g, fg.b, 0.07)
    readonly property color borderSep:    Qt.rgba(fg.r, fg.g, fg.b, 0.10)
    readonly property color borderCard:   Qt.rgba(fg.r, fg.g, fg.b, 0.13)
    readonly property color borderFocus:  Qt.rgba(accent.r, accent.g, accent.b, 0.55)
    readonly property color borderAccent: accent

    // Superficies y estados interactivos: tinte del secundario.
    readonly property color tintSoft:     Qt.rgba(fg.r, fg.g, fg.b, 0.04)
    readonly property color tint:         Qt.rgba(fg.r, fg.g, fg.b, 0.06)
    readonly property color tintHover:    Qt.rgba(fg.r, fg.g, fg.b, 0.10)
    readonly property color tintActive:   Qt.rgba(fg.r, fg.g, fg.b, 0.16)
    readonly property color tintStrong:   Qt.rgba(fg.r, fg.g, fg.b, 0.22)
    readonly property color line:         Qt.rgba(fg.r, fg.g, fg.b, 0.08)
    readonly property color lineStrong:   Qt.rgba(fg.r, fg.g, fg.b, 0.18)
    readonly property color track:        Qt.rgba(fg.r, fg.g, fg.b, 0.12)

    // Sombras y scrims: derivados del primario.
    readonly property color shadow:       Qt.rgba(primary.r, primary.g, primary.b, 0.55)
    readonly property color shadowSoft:   Qt.rgba(primary.r, primary.g, primary.b, 0.38)
    readonly property color scrim:        Qt.rgba(primary.r, primary.g, primary.b, 0.62)

    // Acento en capas (para selección, focos y badges).
    readonly property color accentSoft:   Qt.rgba(accent.r, accent.g, accent.b, 0.14)
    readonly property color accentMedium: Qt.rgba(accent.r, accent.g, accent.b, 0.22)
    readonly property color accentLine:   Qt.rgba(accent.r, accent.g, accent.b, 0.38)

    // Texto/icono legible sobre el acento (contraste automático).
    readonly property color onAccent: {
        const l = 0.2126 * accent.r + 0.7152 * accent.g + 0.0722 * accent.b
        return l > 0.55 ? primary : secondary
    }

    // ═══════════════════════════════════════════════════════════════
    //  GEOMETRY — Consistent spacing and radii
    // ═══════════════════════════════════════════════════════════════
    readonly property int radiusSm: 8
    readonly property int radiusMd: 12
    readonly property int radiusLg: 18
    readonly property int radiusXl: 22
    readonly property int panelR:   20
    readonly property int barH:     44
    readonly property int barHeight: 54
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
    // Reparte las tres piezas de la paleta en capas coherentes:
    // primario = fondos · secundario = superficies/texto · acento = resalte.
    function _setGlassLayers(baseHex, accentHex) {
        const b = Qt.color(baseHex)
        const f = Qt.color(root.fg)
        const card  = _mix(b, f, 0.14)
        const hover = _mix(b, f, 0.26)
        const input = _mix(b, f, 0.07)

        root.primary     = baseHex
        root.secondary   = root.fg
        root.bgShell     = Qt.rgba(b.r, b.g, b.b, 0.86)
        root.bgCard      = Qt.rgba(card.r, card.g, card.b, 0.80)
        root.bgCardHover = Qt.rgba(hover.r, hover.g, hover.b, 0.92)
        root.bgInput     = Qt.rgba(input.r, input.g, input.b, 0.90)
        root.bgSurface   = Qt.rgba(f.r, f.g, f.b, 0.10)
        root.bgOverlay   = Qt.rgba(b.r, b.g, b.b, 0.55)

        root._syncExternalTheme()
    }

    // ═══════════════════════════════════════════════════════════════
    //  SINCRONIZACIÓN EXTERNA — Hyprland + Wofi
    //  Escribe la paleta activa en ~/.cache/quickshell_theme_colors y
    //  lanza scripts/sync-theme-external.sh, que pinta los bordes de las
    //  ventanas de Hyprland y genera la hoja de estilos de Wofi.
    // ═══════════════════════════════════════════════════════════════
    function _hexColor(c) {
        const col = Qt.color(c)
        const h = v => ("0" + Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16)).slice(-2)
        return "#" + h(col.r) + h(col.g) + h(col.b)
    }

    function _syncExternalTheme() {
        const p = root._hexColor(root.primary)
        const f = root._hexColor(root.fg)
        const a = root._hexColor(root.accent)
        const cmd = "mkdir -p \"$HOME/.cache\"; " +
            "printf 'PRIMARY=%s\\nFG=%s\\nACCENT=%s\\n' '" + p + "' '" + f + "' '" + a + "' " +
            "> \"$HOME/.cache/quickshell_theme_colors\"; " +
            "\"$HOME/.config/quickshell/scripts/sync-theme-external.sh\" >/dev/null 2>&1 || true"
        syncExternalProc.command = ["bash", "-c", cmd]
        syncExternalTimer.restart()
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

    function _accentScore(c, background) {
        const dr = c.r - background.r
        const dg = c.g - background.g
        const db = c.b - background.b
        const hueDifference = Math.abs(c.hsvHue - background.hsvHue)
        const hueContrast = background.hsvSaturation > 0.15 && c.hsvHue >= 0 && background.hsvHue >= 0
            ? 1 + 2 * Math.min(hueDifference, 1 - hueDifference) : 1
        return c.hsvSaturation * Math.sqrt(dr * dr + dg * dg + db * db) * hueContrast
    }

    function _selectAccent(colors, background) {
        const bg = Qt.color(background)
        let best = null
        let score = 0
        for (const value of colors) {
            if (!/^#[0-9a-f]{6}$/i.test(value)) continue
            const c = Qt.color(value)
            const candidateScore = _accentScore(c, bg)
            if (candidateScore > score) {
                best = c
                score = candidateScore
            }
        }
        return best
    }

    // Construye la paleta completa desde colores hex extraídos del wallpaper
    function _applyWallpaperPalette(hexLines, accentBackground) {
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

        // Acento base: el color más vivaz en rango medio
        let accs = cols.filter(p =>
            p.hex !== bgHex && p.hex !== fgHex &&
            p.sat > 0.22 && p.lum > (isLight ? 0.35 : 0.18) && p.lum < 0.92)
            .sort((x, y) => _accentScore(y.c, accentBackground || b) - _accentScore(x.c, accentBackground || b))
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

        // Un único acento: no se inventan tonos fuera de la paleta.
        const A = accs[0].c
        root.accent = _shifted(A, 0, isLight ? 0.60 : 0.70, isLight ? 0.55 : 0.85)
        root.gold   = root.accent
        root.rose   = root.accent
        root.pine   = root.accent
        root.foam   = root.accent
        root.iris   = root.accent

        root._setGlassLayers(bgHex, root.accent)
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
                if (Math.abs(d.r - col.r) * 2 + Math.abs(d.g - col.g) * 3 + Math.abs(d.b - col.b) < 90 / 255) {
                    separated = false
                    break
                }
            }
            if (separated) hexes.push(col.toString())
        }
        // Include vivid colors outside the most common background shades.
        const base = Qt.color(hexes[0] || darkest.hex)
        const vivid = freq.filter(c => c.n >= 2).map(c => _toHex(c.r / c.n, c.g / c.n, c.b / c.n))
            .sort((a, b) => _accentScore(Qt.color(b), base) - _accentScore(Qt.color(a), base))
        for (const hex of vivid.slice(0, 5)) hexes.push(hex)
        if (!hexes.includes(brightest.hex)) hexes.push(brightest.hex)
        if (!hexes.includes(darkest.hex)) hexes.push(darkest.hex)
        root._applyWallpaperPalette(hexes, base)
    }

    function applyTheme(themeId, saveToDisk = true) {
        if (themeId === "pywal") {
            root.currentTheme = "pywal"
            root.usePywal = true
            walProc.running = true
            if (saveToDisk) {
                savedThemeFile.setText("pywal")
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

        _setGlassLayers(p.bgBase, p.accent)
        root.ready = true

        if (saveToDisk) {
            savedThemeFile.setText(root.currentTheme)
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
        onTriggered: {
            savedThemeFile.reload()
            const saved = savedThemeFile.text().trim()
            if (saved !== root.currentTheme && (saved === "pywal" || (saved in root.palettes)))
                root.applyTheme(saved, false)
        }
    }

    FileView {
        id: savedThemeFile
        path: Quickshell.env("HOME") + "/.cache/quickshell_theme"
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        printErrors: false
    }

    // Debounce + proceso para volcar el tema a Hyprland/Wofi.
    Timer {
        id: syncExternalTimer
        interval: 120
        repeat: false
        onTriggered: syncExternalProc.running = true
    }

    Process {
        id: syncExternalProc
        command: ["bash", "-c", "true"]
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
                if (!root.usePywal) return
                const t = (this.text || "").trim()
                if (t === "") {
                    root.applyTheme(root.defaultTheme, false)
                    root.ready = true
                    return
                }

                // Cache de pywal real (JSON)
                if (t.startsWith("{")) {
                    try {
                        const data = JSON.parse(t)
                        const c = data.colors
                        const sp = data.special
                        let baseHex = "#1B4532"

                        if (sp && sp.background)
                            baseHex = sp.background
                        if (sp && sp.foreground) {
                            root.fg = sp.foreground
                            const f = Qt.color(sp.foreground)
                            root.fgDim    = _mix(f, Qt.color(baseHex), 0.32)
                            root.fgMute   = _mix(f, Qt.color(baseHex), 0.52)
                            root.fgSubtle = _mix(f, Qt.color(baseHex), 0.74)
                        }
                        const candidates = c ? Object.keys(c).map(key => c[key]) : []
                        const accent = root._selectAccent(candidates, baseHex)
                        if (accent) root.accent = accent
                        // Los antiguos tokens de color son alias del acento.
                        root.gold = root.accent
                        root.rose = root.accent
                        root.pine = root.accent
                        root.foam = root.accent
                        root.iris = root.accent
                        root._setGlassLayers(baseHex, root.accent)
                    } catch (e) {
                        root.applyTheme(root.defaultTheme, false)
                    }
                    root.ready = true
                    return
                }

                // Extracción nativa: píxeles RGB de ffmpeg
                root._applyWallpaperPixels(t, 40, 22)
                root.ready = true
            }
        }
    }

    Component.onCompleted: {
        const saved = savedThemeFile.text().trim()
        applyTheme(saved, false)
        if (!root.usePywal) root.ready = true
    }
}
