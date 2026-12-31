import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQml
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../services"

Item {
    id: root
    required property Item backgroundItem
    readonly property bool sidebarEffects: GraphicsInfo.api !== GraphicsInfo.Software
    readonly property bool artworkReady: artImg.status === Image.Ready || karaokeArt.status === Image.Ready
    readonly property bool hasAurora: artworkReady && (sidebarCanvas.item?.gradients.length ?? 0) > 0

    // --- ESTADO DEL REPRODUCTOR (MPRIS nativo) ---
    readonly property var player: {
        const ps = Mpris.players.values
        // Preferimos uno reproduciendo y con título; si no, cualquiera con título
        for (let i = 0; i < ps.length; i++)
            if (ps[i].playbackState === MprisPlaybackState.Playing && ps[i].trackTitle) return ps[i]
        for (let i = 0; i < ps.length; i++)
            if (ps[i].playbackState === MprisPlaybackState.Playing) return ps[i]
        for (let i = 0; i < ps.length; i++)
            if (ps[i].trackTitle) return ps[i]
        return ps.length > 0 ? ps[0] : null
    }
    readonly property bool   hasPlayer:   player !== null
    readonly property string trackTitle:  player?.trackTitle  || ""
    readonly property string trackArtist: player?.trackArtist || ""
    readonly property string trackArt:    player?.trackArtUrl || ""
    readonly property bool   isPlaying:   player?.playbackState === MprisPlaybackState.Playing
    readonly property real   position:    player?.position ?? 0
    readonly property real   length:      player?.length ?? 0
    // Algunos reproductores reportan temporalmente una posición vieja o mayor
    // que la duración actual (por ejemplo al cambiar de video/live). Evitamos
    // que ese valor pinte la barra completa hasta que MPRIS se sincronice.
    readonly property real   progressRatio: {
        const maxTime = Number(root.length)
        const currentTime = Number(root.position)
        if (!Number.isFinite(maxTime) || maxTime <= 0 || !Number.isFinite(currentTime) || currentTime <= 0)
            return 0
        return Math.max(0, Math.min(1, currentTime / maxTime))
    }

    // URL real de la pista (YouTube y la mayoría de reproductores la exponen)
    readonly property string trackUrl: {
        const md = (root.player && root.player.metadata) ? root.player.metadata : ({})
        let u = md["xesam:url"] || ""
        if (Array.isArray(u)) u = u[0] || ""
        return String(u || "")
    }

    // YouTube suele dar el canal como artista ("... - Topic", "...VEVO",
    // "YouTube Music") y "Artista - Canción" dentro del título. Detectarlo
    // permite buscar la letra con el artista y el título correctos.
    function looksLikeChannel(name) {
        const s = (name || "").toLowerCase().trim()
        if (s === "" || s === "—" || s === "youtube" || s === "youtube music"
                || s === "various artists" || s === "topic")
            return true
        if (/\s-\s*topic$/.test(s) || /vevo$/.test(s))
            return true
        return false
    }

    function splitTrackInfo(rawTitle, rawArtist) {
        let t = (rawTitle || "").trim()
        let a = (rawArtist || "").trim()
        const hasA = a !== "" && a !== "—"
        const parts = t.split(/\s+[-–—]\s+/)
        if (parts.length >= 2) {
            const first = parts[0].trim()
            const rest = parts.slice(1).join(" - ").trim()
            // "Canción - Artista" (canales que invierten el orden).
            if (hasA && root.textMatches(a, rest) && !root.textMatches(a, first)
                    && first.length >= 2) {
                t = first
            // "Artista - Canción" también cuando el canal coincide con el artista.
            } else if (hasA && root.textMatches(a, first) && rest.length >= 2) {
                t = rest
            // Canal de YouTube sin artista útil: el título trae "Artista - Canción".
            } else if (!hasA || root.looksLikeChannel(a)) {
                if (first.length >= 2 && first.length <= 60) {
                    a = first
                    t = rest
                }
            }
        }
        // Sufijos de canal que no forman parte del nombre del artista.
        a = a.replace(/\s*-\s*topic$/i, "").replace(/vevo$/i, "").trim()
        return { title: t, artist: a }
    }

    readonly property var trackInfo: root.splitTrackInfo(root.trackTitle, root.trackArtist)
    readonly property string displayTitle:  trackInfo.title !== "" ? trackInfo.title : "Sin reproducción"
    readonly property string displayArtist: (trackInfo.artist !== "" && trackInfo.artist !== "—") ? trackInfo.artist : "—"

    // Carátula: si el reproductor no la da, intenta sacarla de YouTube
    readonly property string artRemoteUrl: {
        if (root.trackArt !== "") return root.trackArt
        const md = (root.player && root.player.metadata) ? root.player.metadata : ({})
        return root.youtubeThumb(md["xesam:url"] || md["mpris:artUrl"] || "")
    }
    property string artSource:       ""
    property string pendingArtUrl:   ""
    property string artDownloadPath: ""
    property int    artSeq:          0
    property int    artGen:          0
    property string artFallbackUrl: ""

    // --- ESTADO DE KARAOKE / LETRAS ---
    property bool   showLyrics:       false
    property bool   isLoadingLrc:     false
    property string lastFetchedKey:   ""
    property string lyricsRetryKey:   ""
    property int    lyricsRetryCount: 0
    property var    syncedLines:      []   // { time: segundos, text: "verso" }
    property string plainLyrics:      ""
    readonly property bool hasLyrics: root.hasPlayer
        && root.lyricKey === root.versionKey
        && (root.syncedLines.length > 0
            || (root.lyricsDone && root.plainFallback !== "" && root.plainLyrics === root.plainFallback))
    property int    currentLineIndex: -1
    property real   karaokeProgress:  0    // 0..1 dentro del verso activo
    property var    lineDurations:    []    // duración de relleno por verso (LRC sin "end")
    property int    instrumentalIndex: -2  // -1: intro; >= 0: pausa tras ese verso
    property real   instrumentalProgress: 0
    readonly property bool hasInstrumentalIntro: syncedLines.length > 0
        && syncedLines[0].time + lyricDelay >= 2
    readonly property var instrumentalPauses: root.findInstrumentalPauses(root.syncedLines, root.lineDurations, root.length)
    // Desfase manual (s) por canción. Positivo = la letra va más tarde.
    property real   lyricDelay:       0
    LyricsCache { id: cache }
    property int syncMode: 1
    property bool fullscreen: false
    readonly property bool stageVisible: stage.visible
    readonly property bool karaokeActive: showLyrics && (fullscreen || (visible && Window.window?.visible === true))
    onKaraokeActiveChanged: {
        if (karaokeActive) {
            updateKaraokeLine()
            maybeAlign()
        } else if (alignProc.sampling && alignRunning) cancelAlignment()
    }
    property var translations: []
    readonly property string versionKey: Qt.md5(JSON.stringify([root.displayTitle, root.displayArtist,
        Math.round(root.length || 0), root.player?.desktopEntry || root.player?.identity || "",
        root.trackUrl || String(root.player?.metadata?.["mpris:trackid"] || "")]))
    readonly property string profile: Quickshell.env("HOME") + "/.local/share/quickshell-lyrics/profile/bin/"
    readonly property string scripts: Quickshell.env("HOME") + "/.config/quickshell/scripts/"
    onVersionKeyChanged: {
        fetchDebounce.restart()
        if (root.alignRunning) root.cancelAlignment()
        if (!root.hasPlayer) {
            root.showLyrics = false
            root.lastFetchedKey = ""
        }
    }
    onShowLyricsChanged: {
        if (!showLyrics) fullscreen = false
        updateKaraokeLine()
    }
    function saveLyrics() {
        if (lyricKey && lyricKey === versionKey && syncedLines.length)
            cache.save(lyricKey, {lines: syncedLines, delay: lyricDelay, estimated: lyricsEstimated,
                aligned: lyricsAligned, priority: acceptedPrio, translations: translations})
    }
    function changeMode() {
        syncMode = (syncMode + 1) % 3
        cache.save("mode", {value: syncMode})
        if (!syncMode) cancelAlignment()
        else maybeAlign()
    }
    function maybeAlign() {
        if (!karaokeActive || !syncMode || !lyricsDone || lyricsAligned || alignRunning
                || lyricKey !== versionKey || !/^(file|https?):/.test(trackUrl)
                || /open\.spotify\.com/i.test(trackUrl)) return
        if (syncMode === 2 || lyricsEstimated || (syncedLines.length && acceptedPrio >= 3)) {
            autoAlignProbe.targetKey = lyricKey
            autoAlignProbe.running = true
        }
    }
    function cancelAlignment() {
        alignProc.targetKey = ""
        alignProc.running = false
        alignRunning = false
        alignStatus = ""
    }
    function translateLyrics() {
        if (translations.length) {
            translations = []
            saveLyrics()
            return
        }
        if (!syncedLines.length || extra.running) return
        runExtra("translate", JSON.stringify(syncedLines.map(l => l.text)))
    }
    function makeInstrumental() {
        if (!extra.running) runExtra("instrumental", trackUrl)
    }
    function runExtra(action, input) {
        extra.targetKey = lyricKey
        extra.action = action
        extra.sourceLines = syncedLines
        extra.command = ["python3", scripts + "karaoke_extra.py", action, input]
        alignStatus = action === "translate" ? "Traduciendo al español…" : "Separando voces…"
        extra.running = true
    }
    Process {
        id: extra
        property string targetKey
        property string action
        property var sourceLines
        stdout: StdioCollector { id: extraOut; waitForEnd: true }
        onExited: (code, status) => {
            if (targetKey !== root.versionKey || sourceLines !== root.syncedLines) return
            root.alignStatus = extraOut.text.trim()
            if (code === 0 && action === "translate") {
                try {
                    root.translations = JSON.parse(extraOut.text)
                    root.alignStatus = ""
                    root.saveLyrics()
                } catch (e) { root.alignStatus = "No se pudo traducir." }
            }
            alignMsgTimer.restart()
        }
    }
    Window {
        id: stage
        // A transient window would be hidden when the hover panel closes.
        transientParent: null
        visibility: root.fullscreen ? Window.FullScreen : Window.Hidden
        objectName: "karaokeStage"
        title: "Karaoke"
        Loader {
            id: stageCanvas
            anchors.fill: parent
            active: root.fullscreen
            sourceComponent: lights
        }
        Item {
            id: stageLayout
            anchors.fill: parent
            readonly property bool stacked: width < 720 || height > width * 1.1
            readonly property real inset: Math.max(20, Math.min(width * 0.085, 190))
            readonly property real deckWidth: Math.min(width * 0.32, height * 0.58, 630)
            readonly property real lyricLeft: stacked ? inset : inset + deckWidth + width * 0.085
            readonly property real lyricTop: stacked ? deckLoader.y + deckLoader.height + 12 : height * 0.07

            Loader {
                id: deckLoader
                active: root.fullscreen
                x: stageLayout.inset
                y: stageLayout.stacked ? 58 : parent.height * 0.08
                width: stageLayout.stacked ? parent.width - x * 2 : stageLayout.deckWidth
                height: stageLayout.stacked ? Math.min(220, parent.height * 0.27) : parent.height * 0.84
                sourceComponent: KaraokeDeck {
                    media: root
                    stacked: stageLayout.stacked
                }
            }

            Rectangle {
                visible: root.fullscreen
                anchors { top: parent.top; right: parent.right; margins: 18 }
                z: 5
                width: 38
                height: 38
                radius: 19
                color: exitArea.containsMouse ? "#38ffffff" : "#15ffffff"
                Accessible.name: "Salir de pantalla completa"
                Accessible.role: Accessible.Button
                Accessible.onPressAction: root.fullscreen = false
                Text { anchors.centerIn: parent; text: "×"; font.pixelSize: 24; color: "white" }
                MouseArea {
                    id: exitArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.fullscreen = false
                }
            }

            Loader {
                id: stageLyrics
                objectName: "stageLyrics"
                active: root.fullscreen
                anchors.fill: parent
                anchors.topMargin: stageLayout.lyricTop
                anchors.bottomMargin: parent.height * 0.06
                anchors.leftMargin: stageLayout.lyricLeft
                anchors.rightMargin: stageLayout.inset
                sourceComponent: lyricsView
            }
        }
        color: "#0b0b16"
        Shortcut { sequence: "Space"; enabled: root.fullscreen && !!root.player?.canTogglePlaying; onActivated: root.player.togglePlaying() }
        onClosing: event => { event.accepted = false; root.fullscreen = false }
        Shortcut { sequence: "Escape"; enabled: root.fullscreen; onActivated: root.fullscreen = false }
        Shortcut { sequence: "Ctrl+M"; enabled: root.fullscreen; onActivated: root.changeMode() }
        Shortcut { sequence: "Ctrl+R"; enabled: root.fullscreen; onActivated: root.fetchLyrics(true) }
        Shortcut { sequence: "Ctrl+L"; enabled: root.fullscreen; onActivated: root.alignRunning ? root.cancelAlignment() : root.startAlignment(false) }
        Shortcut { sequence: "Ctrl+Shift+C"; enabled: root.fullscreen && root.syncedLines.length > 0; onActivated: root.startAlignment(true) }
        Shortcut { sequence: "Ctrl+Shift+T"; enabled: root.fullscreen; onActivated: root.translateLyrics() }
        Shortcut { sequence: "Ctrl+Shift+I"; enabled: root.fullscreen && root.trackUrl.startsWith("file://"); onActivated: root.makeInstrumental() }
        Shortcut { sequence: "Ctrl+0"; enabled: root.fullscreen; onActivated: root.nudgeLyricDelay(-root.lyricDelay) }
    }


    property string lyricKey:         ""   // clave de la búsqueda en curso (descarta respuestas viejas)
    property int    lyricGen:         0    // generación: cada nueva búsqueda invalida las anteriores
    property var pendingLyrics: []
    property int    lyricPending:     0    // peticiones HTTP activas
    property bool   lyricsDone:       false
    property bool   gotLyricsResponse: false
    property string plainFallback:    ""
    property bool   lyricsEstimated:  false
    property bool   lyricsAligned:    false
    property bool   alignRunning:     false
    property string alignStatus:      ""
    property string alignError:       ""
    property int    acceptedPrio:     99   // prioridad del LRC ya aceptado (menor = mejor)

    implicitHeight: body.implicitHeight

    // MPRIS interpola position, pero hay que notificar para actualizar la vista.
    // El karaoke necesita más cuadros que la barra de progreso normal.
    Timer {
        interval: root.karaokeActive && root.syncMode ? 33 : 200
        running: root.isPlaying
        repeat: true
        onTriggered: root.player?.positionChanged()
    }

    // Al cambiar de canción, busca la letra de inmediato (prefetch) para que
    // esté lista cuando abras el karaoke en vez de empezar a buscar entonces.
    Timer { id: fetchDebounce; interval: 250; onTriggered: root.maybeFetch() }
    Timer {
        id: lyricsRetryTimer
        interval: 5000
        onTriggered: {
            if (!root.hasPlayer || root.hasLyrics || !root.lyricsDone) return
            root.lyricsRetryCount++
            root.lastFetchedKey = ""
            root.maybeFetch()
        }
    }
    onTrackTitleChanged:  fetchDebounce.restart()
    onTrackArtistChanged: fetchDebounce.restart()
    onHasPlayerChanged: if (root.hasPlayer) fetchDebounce.restart()
    Component.onCompleted: { syncMode = cache.read("mode").value ?? 1; fetchDebounce.restart(); root.refreshArt() }
    onArtRemoteUrlChanged: root.refreshArt()

    function maybeFetch() {
        if (!root.hasPlayer) return
        if (root.cleanQuery(root.trackInfo.title) === "") return
        const key = root.versionKey
        if (key !== root.lyricsRetryKey) {
            lyricsRetryTimer.stop()
            root.lyricsRetryKey = key
            root.lyricsRetryCount = 0
        }
        if (key === root.lastFetchedKey) return
        if (lyricPool.count === 0) {
            fetchDebounce.restart()
            return
        }
        root.fetchLyrics()
    }

    function youtubeThumb(url) {
        if (!url || url.indexOf("youtu") === -1) return ""
        const m = url.match(/[?&]v=([A-Za-z0-9_-]{11})/)
               || url.match(/youtu\.be\/([A-Za-z0-9_-]{11})/)
               || url.match(/shorts\/([A-Za-z0-9_-]{11})/)
               || url.match(/embed\/([A-Za-z0-9_-]{11})/)
        return m ? "https://i.ytimg.com/vi/" + m[1] + "/hqdefault.jpg" : ""
    }

    function bestArtworkUrl(url) {
        const video = url.match(/^https?:\/\/(?:i\d*\.)?ytimg\.com\/vi(?:_webp)?\/([A-Za-z0-9_-]{11})\//i)
        if (video) return "https://i.ytimg.com/vi/" + video[1] + "/maxresdefault.jpg"
        if (/^https?:\/\/lh\d+\.googleusercontent\.com\//i.test(url))
            return url.replace(/=(?:w\d+-h\d+|s\d+)(?=-|$|\?)/, "=s1600")
        if (/^https?:\/\/is\d+(-ssl)?\.mzstatic\.com\//i.test(url))
            return url.replace(/\/\d+x\d+(?=[a-z]*\.(?:jpg|png|webp))/i, "/1600x1600")
        return url
    }

    function refreshArt() {
        root.artGen++
        const originalUrl = root.artRemoteUrl
        const url = root.bestArtworkUrl(originalUrl)
        root.artFallbackUrl = url !== originalUrl ? originalUrl : ""
        if (url === "") {
            root.pendingArtUrl = ""
            root.artSource = ""
            return
        }
        if (url.indexOf("http") === 0) {
            root.pendingArtUrl = url
            if (!artProc.running) root.startArtDownload()
        } else {
            root.pendingArtUrl = ""
            root.artSource = url
        }
    }

    function startArtDownload() {
        if (root.pendingArtUrl === "") return
        const url = root.pendingArtUrl
        root.pendingArtUrl = ""
        const extMatch = url.match(/\.(jpe?g|png|webp|gif|bmp)(?:[?#]|$)/i)
        const ext = extMatch ? "." + extMatch[1].toLowerCase() : ".img"
        const path = "/tmp/quickshell-cover-" + (root.artSeq++) + ext
        root.artDownloadPath = path
        artProc.gen = root.artGen
        artProc.command = ["curl", "-fsSL", "--max-time", "10", "-o", path, url]
        artProc.running = true
    }

    onPositionChanged: if (karaokeActive) updateKaraokeLine()
    onSyncedLinesChanged: root.lineDurations = root.computeLineDurations(root.syncedLines, root.length)
    onLengthChanged: {
        if (root.syncedLines.length > 0)
            root.lineDurations = root.computeLineDurations(root.syncedLines, root.length)
        else if (root.length > 0 && root.lyricsDone && !root.hasLyrics) {
            root.lastFetchedKey = ""
            fetchDebounce.restart()
        }
    }

    function medianOf(arr) {
        if (!arr || arr.length === 0) return 0
        const a = arr.slice().sort((x, y) => x - y)
        return a[Math.floor(a.length / 2)]
    }

    // Duración con la que se "pinta" cada verso cuando la letra solo trae el
    // instante de inicio de cada línea (LRC clásico). Se precalcula una vez por
    // canción para no repetir el cálculo en cada fotograma.
    //
    // En un tramo continuo el verso se canta hasta que empieza el siguiente,
    // así que se rellena durante casi todo el hueco: nunca termina antes de
    // tiempo (efecto "se apresura"). Cuando el hueco es mucho mayor de lo
    // normal (fin de estrofa, interludio instrumental) el verso se canta a
    // ritmo normal y el resto del hueco queda como pausa visible entre
    // párrafos, en vez de estirar el texto lentamente por todo el silencio.
    function computeLineDurations(lines, total) {
        const n = lines.length
        const durs = new Array(n)
        if (n === 0) return durs
        const gaps = new Array(n)
        for (let i = 0; i < n; i++) {
            const s = lines[i].time
            const nx = i + 1 < n
                ? lines[i + 1].time
                : (total > s ? total : s + Math.max(3, (lines[i].text || "").length * 0.25))
            let gap = nx - s
            if (!(gap > 0.2)) gap = Math.max(0.6, (lines[i].text || "").length * 0.2)
            gaps[i] = gap
        }
        // El tiempo hasta el final del audio no es la duración del último verso:
        // puede incluir un outro largo. No lo usamos para calcular el ritmo.
        const referenceGaps = n > 1 ? gaps.slice(0, n - 1) : []
        const mg = root.medianOf(referenceGaps) || 3
        // Hueco "normal" = el de un verso continuo. Los claramente mayores
        // corresponden a pausas entre estrofas o interludios.
        const breakGap = Math.max(mg * 1.6, mg + 1.5)
        const denseRates = []
        for (let i = 0; i < n - 1; i++) {
            const len = (lines[i].text || "").length
            if (len > 0 && gaps[i] <= breakGap)
                denseRates.push(len / gaps[i])
        }
        const rate = root.medianOf(denseRates)   // caracteres/segundo al cantar
        for (let i = 0; i < n; i++) {
            const len = (lines[i].text || "").length
            if (len === 0) { durs[i] = 0; continue }
            if (i === n - 1) {
                // Para el último verso estima su duración con el ritmo anterior,
                // no con la duración del outro.
                const natural = rate > 0 ? len / rate : Math.max(1, len * 0.15)
                durs[i] = Math.min(gaps[i] * 0.94, Math.max(0.4, natural))
            } else if (gaps[i] <= breakGap) {
                durs[i] = gaps[i] * 0.94
            } else {
                const natural = rate > 0 ? len / rate : gaps[i] * 0.6
                durs[i] = Math.min(gaps[i] * 0.94, Math.max(0.4, natural))
            }
        }
        return durs
    }

    // Identifica pausas largas a partir del final del verso o de su duración
    // estimada. Con LRC por línea son aproximaciones, no detección de voz.
    function findInstrumentalPauses(lines, durations, total) {
        const pauses = []
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i]
            const next = i + 1 < lines.length ? lines[i + 1].time : total
            if (!isFinite(next) || next <= line.time) { pauses.push(null); continue }
            let end = Number(line.end)
            const words = line.words || []
            if (!(end > line.time) && words.length > 0) {
                const last = words[words.length - 1]
                end = Number(last.end)
                if (!(end > last.time)) end = Math.max(Number(last.time) + 0.3,
                    line.time + (durations[i] || 0))
            }
            if (!(end > line.time)) end = line.time + (durations[i] || 0)
            pauses.push(isFinite(end) && end > line.time && next - end >= 3.5
                ? { start: end, end: next } : null)
        }
        return pauses
    }

    function updateKaraokeLine() {
        if (!root.showLyrics || root.syncedLines.length === 0) {
            root.currentLineIndex = -1
            root.karaokeProgress = 0
            root.instrumentalIndex = -2
            return
        }
        const pos = root.position - root.lyricDelay
        let low = 0, high = root.syncedLines.length
        while (low < high) {
            const mid = (low + high) >>> 1
            if (root.syncedLines[mid].time <= pos) low = mid + 1
            else high = mid
        }
        const idx = low - 1
        const pause = idx >= 0 ? root.instrumentalPauses[idx] : null
        const instrumental = idx < 0 && root.hasInstrumentalIntro ? -1
            : (pause && pos >= pause.start && pos < pause.end ? idx : -2)
        root.instrumentalIndex = instrumental
        root.instrumentalProgress = instrumental === -1
            ? Math.max(0, Math.min(1, root.position / Math.max(0.001, root.syncedLines[0].time + root.lyricDelay)))
            : (instrumental >= 0 ? Math.max(0, Math.min(1, (pos - pause.start) / (pause.end - pause.start))) : 0)
        root.currentLineIndex = idx
        // Progreso continuo dentro de la línea actual: se usa para rellenar
        // el texto de izquierda a derecha sin cortes.
        if (idx >= 0) {
            const line = root.syncedLines[idx]
            const start = line.time
            const next = idx + 1 < root.syncedLines.length ? root.syncedLines[idx + 1].time : 0
            const gap = next > start ? next - start : (root.length > start ? root.length - start : 4)
            const ws = line.words
            if (ws && ws.length > 0) {
                // Usa el final de cada palabra para no pintar durante las pausas.
                let i = 0
                while (i + 1 < ws.length && pos >= ws[i + 1].time) i++
                const t0 = ws[i].time
                const nextTime = i + 1 < ws.length ? ws[i + 1].time : start + gap
                const wordEnd = Number(ws[i].end)
                const estimatedEnd = start + (root.lineDurations[idx] || gap * 0.94)
                const fallbackEnd = i + 1 < ws.length ? nextTime
                    : (line.end > t0 ? line.end : Math.max(t0 + 0.3, estimatedEnd))
                const t1 = Math.min(nextTime, isFinite(wordEnd) && wordEnd > t0 ? wordEnd : fallbackEnd)
                const c0 = ws[i].offset
                const text = line.text || ""
                const total = Math.max(1, text.length)
                let c1 = i + 1 < ws.length ? ws[i + 1].offset : total
                while (c1 > c0 && /\s/.test(text.charAt(c1 - 1))) c1--
                const frac = Math.max(0, Math.min(1, (pos - t0) / Math.max(0.001, t1 - t0)))
                root.karaokeProgress = Math.max(0, Math.min(1,
                    (c0 + frac * Math.max(0, c1 - c0)) / total))
            } else {
                let est = 0
                // lyricsfile incluye start/end de cada verso: se rellena en el
                // tiempo exacto en que se canta esa línea.
                if (isFinite(line.end) && line.end > start) {
                    est = line.end - start
                } else {
                    // LRC normal: duración precalculada teniendo en cuenta las
                    // pausas entre estrofas (ver computeLineDurations).
                    const d = root.lineDurations[idx]
                    est = (d && d > 0) ? d : gap * 0.94
                }
                // El verso nunca dura más que el hueco hasta la línea siguiente.
                const dur = Math.min(gap * 0.98, Math.max(0.35, est))
                root.karaokeProgress = Math.max(0, Math.min(1,
                    (pos - start) / Math.max(0.3, dur)))
            }
        } else {
            root.karaokeProgress = 0
        }
    }

    function nudgeLyricDelay(delta) {
        root.lyricDelay = Math.round((root.lyricDelay + delta) * 10) / 10
        root.saveLyrics()
        root.updateKaraokeLine()
    }

    function currentLrcText() {
        const out = []
        for (let i = 0; i < root.syncedLines.length; i++) {
            const l = root.syncedLines[i]
            const t = Math.round(Math.max(0, l.time) * 100) / 100
            const m = Math.floor(t / 60)
            const s = t - m * 60
            const ss = (s < 10 ? "0" : "") + s.toFixed(2)
            out.push("[" + (m < 10 ? "0" : "") + m + ":" + ss + "]" + l.text)
        }
        return out.join("\n")
    }

    // Alineación real con WhisperX: descarga el audio de la pista, transcribe
    // para detectar el desfase y ajusta palabra por palabra la letra conocida.
    function startAlignment(sample) {
        if (alignRunning || alignProc.running || lyricKey !== versionKey || !lyricsDone) return
        lyricsRetryTimer.stop()
        const app = player?.desktopEntry || player?.identity || ""
        if (sample && (!app || !isPlaying || Math.abs((player.rate || 1) - 1) > 0.01)) {
            alignStatus = "Reproduce la canción a velocidad normal."
            return
        }
        if (!sample && (!/^(file|https?):/.test(trackUrl) || /open\.spotify\.com/i.test(trackUrl))) {
            alignStatus = "Audio no disponible. Usa Capturar 18 s con una letra."
            return
        }
        alignRunning = true
        alignError = ""
        alignStatus = "Preparando alineación…"
        alignProc.targetKey = lyricKey
        alignProc.sampling = sample
        alignProc.started = Date.now()
        alignProc.initial = position
        const command = ["bash", "-c", 'if [ ! -x "$1" ]; then echo "ERROR:Instala el entorno de alineación." >&2; exit 1; fi; exec "$@"',
            "karaoke", profile + "python", scripts + "align_lyrics.py",
            "--title", trackInfo.title, "--artist", trackInfo.artist,
            "--duration", String(Math.round(length || 0)), "--url", trackUrl,
            "--lrc-text", currentLrcText(), "--model", syncMode === 2 ? "small" : "base"]
        if (sample) command.push("--capture", app, "--position", String(position))
        if (lyricsEstimated) command.push("--estimated")
        if (!syncedLines.length) command.push("--generate")
        alignProc.command = command
        alignProc.running = true
    }

    Process {
        id: autoAlignProbe
        property string targetKey: ""
        command: ["test", "-x", root.profile + "python"]
        onExited: (code, status) => {
            if (!code && root.karaokeActive && root.syncMode && targetKey === root.versionKey
                    && !root.lyricsAligned && root.lyricsDone) root.startAlignment(false)
        }
    }
    Timer {
        interval: 200
        repeat: true
        running: root.alignRunning && alignProc.sampling
        onTriggered: {
            if (!root.isPlaying || Math.abs(root.position - alignProc.initial - (Date.now() - alignProc.started) / 1000) > 1) {
                root.cancelAlignment()
                root.alignStatus = "Captura cancelada por cambio de reproducción."
                alignMsgTimer.restart()
            }
        }
    }

    // Limpia títulos sucios de YouTube para que lrclib encuentre la canción.
    // Los videos suelen añadir "(Official Music Video)", "Video Oficial",
    // "Lyric Video", "En Vivo", "HD", etc. que no forman parte del título.
    function cleanQuery(str) {
        return (str || "")
            .replace(/[\(\[][^\)\]]*(official|oficial|video|audio|lyrics?|letra|hd|4k|8k|visuali[sz]er|remaster(?:ed)?|subtitulad[oa]|color coded|audio only|music video|videoclip|con letra)[^\)\]]*[\)\]]/gi, " ")
            .replace(/\b(official\s+(?:music\s+)?video|official\s+audio|oficial\s+(?:music\s+)?video|video\s+oficial|audio\s+oficial|lyric\s+video|lyrics?\s+video|con\s+letra|letra\s+oficial|music\s+video|videoclip|visuali[sz]er|remaster(?:ed)?|audio\s+only|color\s+coded|subtitulad[oa]|full\s+video)\b/gi, " ")
            .replace(/\s*[|]\s*/g, " ")
            .replace(/\s+-\s+/g, " ")
            .replace(/\b(?:official|oficial)\b/gi, " ")
            .replace(/\b(?:feat|ft)\.?\s+/gi, " ")
            .replace(/^[\s\-–—:]+|[\s\-–—:]+$/g, "")
            .replace(/\s+/g, " ")
            .trim()
            // Algunos navegadores solo exponen el nombre de la app.
            .replace(/^(youtube|youtube music|music|video|audio|unknown)$/i, "")
            .trim()
    }

    function lrcTsToSec(min, sec, frac) {
        return (parseInt(min) || 0) * 60 + (parseInt(sec) || 0) + (frac ? parseFloat("0." + frac) : 0)
    }

    function parseLrc(lrcText) {
        const lines = lrcText.split(/\r?\n/)
        const parsed = []
        // Ajuste global estándar del formato LRC: [offset:+/- milisegundos]
        let globalOffset = 0
        const offMatch = lrcText.match(/\[offset:\s*([+-]?\d+)\s*\]/i)
        if (offMatch) globalOffset = (parseInt(offMatch[1]) || 0) / 1000

        const timeRe = /\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]/g
        const wordRe = /<(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?>/g
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i]
            const times = []
            let m
            timeRe.lastIndex = 0
            while ((m = timeRe.exec(line)) !== null)
                times.push(lrcTsToSec(m[1], m[2], m[3]) + globalOffset)

            // Quita los [..] y conserva los <mm:ss.xx>, que en el LRC
            // enriquecido marcan el inicio de cada palabra. Guardamos el
            // desplazamiento en caracteres para rellenar con precisión.
            const role = line.match(/\[(chorus|coro|backing vocals|voz [12]|v[12])\]/i)
            const body = line.replace(/\[[^\]]*\]/g, "")
            let raw = ""
            const words = []
            let last = 0
            let wm
            wordRe.lastIndex = 0
            while ((wm = wordRe.exec(body)) !== null) {
                raw += body.slice(last, wm.index)
                words.push({ offset: raw.length,
                             time: lrcTsToSec(wm[1], wm[2], wm[3]) + globalOffset })
                last = wordRe.lastIndex
            }
            raw += body.slice(last)
            const lead = raw.length - raw.replace(/^\s+/, "").length
            const txt = raw.trim()
            if (lead > 0) {
                for (let k = 0; k < words.length; k++)
                    words[k].offset = Math.max(0, words[k].offset - lead)
            }
            if (txt === "" || times.length === 0) continue
            // Descarta créditos que algunos proveedores meten como si fueran letra
            if (/^[℗©]/.test(txt)) continue
            if (/^(lyrics|composed|produced|arranged|written|mixed|mastered|recorded|performed|vocals|music|words|op|sp)\s*(by)?\s*[:：]/i.test(txt)) continue
            if (/^(作词|作曲|编曲|制作人|混音|母带|和声|录音|监制|出品|发行)\s*[:：]/.test(txt)) continue
            for (let j = 0; j < times.length; j++) {
                const entry = { time: times[j], text: txt }
                if (role) entry.voice = role[1]
                if (words.length > 1) entry.words = words.map(w => ({
                    offset: w.offset, time: w.time + times[j] - times[0]
                }))
                parsed.push(entry)
            }
        }
        parsed.sort((a, b) => a.time - b.time)
        return parsed
    }

    // Cuando no hay LRC sincronizado, reparte las frases por duración para
    // que la letra avance igual (sincronía aproximada por longitud de frase).
    function estimateTimings(plain, duration) {
        const raw = (plain || "").split(/\r?\n/)
        const lines = []
        const breaks = []      // 1 si el verso abre una estrofa nueva
        let pendingBreak = false
        const artist = (root.trackInfo.artist || "").toLowerCase().trim()
        for (let i = 0; i < raw.length; i++) {
            const s = raw[i].trim()
            if (s === "" || /^\[.*\]$/.test(s)) {
                pendingBreak = true
                continue
            }
            if (lines.length === 0 && artist !== "") {
                const low = s.toLowerCase()
                // lyrics.ovh suele anteponer el nombre del artista (a veces truncado)
                if (low === artist || (low.length >= 4 && artist.indexOf(low + " ") === 0)) continue
            }
            lines.push(s)
            breaks.push(pendingBreak && lines.length > 1 ? 1 : 0)
            pendingBreak = false
        }
        if (lines.length === 0) return []

        let total = duration > 0 ? duration : lines.length * 3.2
        // Si la duración recibida es imposible para la cantidad de versos
        // (p. ej. milisegundos leídos como segundos), usa la estimación por
        // longitud de frase en vez de comprimir toda la letra en segundos.
        if (total < lines.length * 0.9) total = lines.length * 3.2
        // La voz casi nunca empieza en el segundo 4: los videos de YouTube
        // suelen tener una intro. Estimar un arranque corto hacía que toda la
        // letra plana se adelantara (efecto "se apresura").
        const intro = Math.max(5, Math.min(20, total * 0.06))
        const outro = Math.max(5, Math.min(20, total * 0.05))
        const start = Math.min(intro, total * 0.15)
        const end = Math.max(start + 1, total - Math.min(outro, total * 0.10))
        const usable = end - start

        const weights = []
        let sum = 0
        for (let i = 0; i < lines.length; i++) {
            const w = Math.max(8, lines[i].length)
            weights.push(w)
            sum += w
        }
        // Pausa entre estrofas: un silencio aproximado del tamaño de una frase
        // media, para que no se salte de párrafo en párrafo sin respiro.
        const avg = sum / lines.length
        const breakPause = avg * 0.8
        let breakCount = 0
        for (let i = 0; i < breaks.length; i++) if (breaks[i]) breakCount++
        const totalWeight = sum + breakPause * breakCount

        const out = []
        let t = start
        let unit = usable / totalWeight
        for (let i = 0; i < lines.length; i++) {
            if (breaks[i]) t += breakPause * unit
            out.push({ time: t, text: lines[i] })
            t += weights[i] * unit
        }
        return out
    }

    function fetchLyrics(refresh = false) {
        if (!root.hasPlayer) return
        broaderSearch.stop()
        lyricsRetryTimer.stop()
        root.stopAllLyricReqs()
        root.syncedLines      = []
        root.plainLyrics      = "Buscando letra sincronizada..."
        root.plainFallback    = ""
        root.lyricsEstimated  = false
        root.lyricsAligned    = false
        root.currentLineIndex = -1
        root.isLoadingLrc     = true
        root.alignStatus      = ""
        root.alignError       = ""
        if (alignProc.running) root.cancelAlignment()
        root.lyricsDone       = false
        root.gotLyricsResponse = false
        root.lyricPending     = 0
        root.acceptedPrio     = 99
        root.lyricGen++
        root.pendingLyrics = []

        root.lyricKey = root.versionKey
        root.lastFetchedKey = root.lyricKey
        const saved = cache.read(root.lyricKey)
        root.lyricDelay = saved.delay || 0
        root.translations = []
        if (!refresh && saved.lines && root.alignedPlausible(saved.lines)) {
            root.syncedLines = saved.lines
            root.translations = saved.translations || []
            root.lyricsEstimated = !!saved.estimated
            root.lyricsAligned = !!saved.aligned
            root.acceptedPrio = saved.priority ?? 99
            root.isLoadingLrc = false
            root.lyricsDone = true
            root.updateKaraokeLine()
            root.maybeAlign()
            return
        }
        const cleanT = cleanQuery(root.trackInfo.title)
        let cleanA = cleanQuery(root.trackInfo.artist === "—" ? "" : root.trackInfo.artist)
        if (root.looksLikeChannel(cleanA)) cleanA = ""
        const base = "https://lrclib.net/api"
        const dur = Math.round(root.length || 0)
        const reqs = []
        const seen = ({})

        function addReq(r) {
            if (!r || !r.url || seen[r.url]) return
            seen[r.url] = true
            reqs.push(r)
        }

        // Coincidencia exacta en lrclib: lo más rápido y preciso cuando hay duración
        if (cleanT !== "" && cleanA !== "" && dur > 30)
            addReq({ prio: 0, kind: "lrclib",
                     url: base + "/get?artist_name=" + encodeURIComponent(cleanA)
                          + "&track_name=" + encodeURIComponent(cleanT)
                          + "&album_name=&duration=" + dur })

        if (cleanT !== "") {
            if (cleanA !== "")
                addReq({ prio: 1, kind: "lrclib", url: base + "/search?track_name=" + encodeURIComponent(cleanT)
                         + "&artist_name=" + encodeURIComponent(cleanA) })
            addReq({ prio: 2, kind: "lrclib", url: base + "/search?q="
                     + encodeURIComponent((cleanT + " " + cleanA).trim()) })
            // Sin artista: imprescindible cuando YouTube solo da el canal y el
            // artista real viene dentro del título.
            addReq({ prio: 3, kind: "lrclib", url: base + "/search?track_name="
                     + encodeURIComponent(cleanT) })
            addReq({ prio: 4, kind: "lrclib", url: base + "/search?q="
                     + encodeURIComponent(cleanT) })
            // Variante sin paréntesis/corchetes (feat., oficial, etc.) para títulos sucios
            const bareT = cleanT.replace(/\s*[\(\[].*?[\)\]]/g, "").replace(/\s+/g, " ").trim()
            if (bareT !== "" && bareT !== cleanT)
                addReq({ prio: 5, kind: "lrclib", url: base + "/search?q="
                         + encodeURIComponent((bareT + " " + cleanA).trim()) })
        }

        // QQ Music suele tener LRC sincronizado aunque lrclib no tenga la canción
        if (cleanT !== "")
            addReq({ prio: 6, kind: "qq-search", url: "https://c.y.qq.com/soso/fcgi-bin/client_search_cp?w="
                     + encodeURIComponent((cleanT + " " + cleanA).trim()) + "&format=json&n=5" })

        // Último recurso: letra plana (sin sincronizar)
        if (cleanT !== "" && cleanA !== "")
            addReq({ prio: 9, kind: "lyricsovh", url: "https://api.lyrics.ovh/v1/"
                     + encodeURIComponent(cleanA) + "/" + encodeURIComponent(cleanT) })

        // Give the precise lookup a head start before broader searches.
        if (reqs.length && reqs[0].prio === 0) {
            root.launchLyricReq(reqs.shift())
            root.pendingLyrics = reqs
            broaderSearch.restart()
        } else {
            for (const request of reqs) root.launchLyricReq(request)
        }
        if (reqs.length === 0) root.finalizeLyrics()
    }
    Timer {
        id: broaderSearch
        interval: 450
        onTriggered: root.searchRemaining()
    }
    function searchRemaining() {
        if (lyricKey !== versionKey || lyricsDone) return
        const remaining = pendingLyrics
        pendingLyrics = []
        for (const request of remaining) launchLyricReq(request)
    }

    // Quita la línea de cabecera tipo "Canción - Artista" que ponen algunos LRC
    function dropHeaderLines(parsed) {
        const base = (root.trackInfo.title || "").split(/[\(\[]/)[0].trim().toLowerCase()
        const artist = (root.trackInfo.artist === "—" ? "" : root.trackInfo.artist || "").toLowerCase().trim()
        if (base === "" && artist === "") return parsed
        return parsed.filter(function(l) {
            if (l.time >= 2) return true
            const txt = l.text.toLowerCase()
            if (base !== "" && txt.indexOf(base) !== -1) return false
            if (artist !== "" && txt.indexOf(artist) !== -1) return false
            return true
        })
    }

    function decodeEntities(str) {
        return (str || "")
            .replace(/&#(\d+);/g, (m, n) => String.fromCharCode(parseInt(n)))
            .replace(/&amp;/g, "&")
            .replace(/&quot;/g, "\"")
            .replace(/&#39;/g, "'")
            .replace(/&lt;/g, "<")
            .replace(/&gt;/g, ">")
    }

    // Broader searches share a bounded pool after the exact lookup.
    Instantiator {
        id: lyricPool
        model: 10
        delegate: Process {
            id: poolProc
            property string purl:  ""
            property string pkind: ""
            property int    pprio: 9
            property string pkey:  ""
            property int    pgen:  -1
            stdout: StdioCollector {
                onStreamFinished: {
                    root.onLyricReply(poolProc.purl, poolProc.pkind, poolProc.pprio,
                                      poolProc.pkey, poolProc.pgen, this.text)
                }
            }
        }
    }

    function launchLyricReq(req) {
        let slot = null
        for (let i = 0; i < lyricPool.count; i++) {
            const p = lyricPool.objectAt(i)
            if (p && !p.running) { slot = p; break }
        }
        if (!slot) return   // pool lleno: las consultas restantes son redundantes
        slot.purl  = req.url
        slot.pkind = req.kind
        slot.pprio = req.prio
        slot.pkey  = root.lyricKey
        slot.pgen  = root.lyricGen
        // --compressed: las respuestas de LRCLIB incluyen la letra con tiempos
        // por palabra (lyricsfile) y sin gzip pesan varios MB por búsqueda.
        slot.command = ["curl", "-s", "--compressed", "--connect-timeout", "3", "--max-time", "10",
                        "-H", "Referer: https://y.qq.com/",
                        "-A", "quickshell-media-widget", req.url]
        root.lyricPending++
        slot.running = true
    }

    function stopAllLyricReqs() {
        for (let i = 0; i < lyricPool.count; i++) {
            const p = lyricPool.objectAt(i)
            if (p && p.running) p.running = false
        }
    }

    // Normaliza texto para comparar títulos/artistas sin acentos ni signos.
    function normText(str) {
        let v = String(str || "").toLowerCase()
        try { v = v.normalize("NFD").replace(/[\u0300-\u036f]/g, "") } catch (e) {}
        return v.replace(/\b(feat|ft|featuring)\b.*$/, "")
                .replace(/[^a-z0-9]+/g, " ")
                .trim()
    }

    function textMatches(want, have) {
        const a = root.normText(want)
        const b = root.normText(have)
        if (a === "" || b === "") return true
        if (a === b || b.indexOf(a) !== -1 || a.indexOf(b) !== -1) return true
        const at = a.split(" "), bt = b.split(" ")
        let hits = 0
        for (let i = 0; i < at.length; i++)
            if (bt.indexOf(at[i]) !== -1) hits++
        return hits / Math.max(1, at.length) >= 0.6
    }

    // Convierte un escalar YAML sencillo (texto entre comillas o plano).
    function yamlScalar(value) {
        let s = String(value || "").trim()
        if (s.length >= 2 && s.charAt(0) === "'" && s.charAt(s.length - 1) === "'")
            return s.substring(1, s.length - 1).replace(/''/g, "'")
        if (s.length >= 2 && s.charAt(0) === '"' && s.charAt(s.length - 1) === '"')
            return s.substring(1, s.length - 1)
                    .replace(/\\n/g, "\n").replace(/\\"/g, "\"")
                    .replace(/\\\\/g, "\\")
        return s
    }

    // Calcula el desplazamiento de cada palabra dentro del texto del verso.
    function wordOffsets(text, words) {
        const low = String(text || "").toLowerCase()
        let pos = 0
        for (let i = 0; i < words.length; i++) {
            const key = String(words[i].text || "").trim()
            if (key === "") {
                words[i].offset = Math.min(pos, Math.max(0, low.length - 1))
                continue
            }
            const k = key.toLowerCase()
            let idx = low.indexOf(k, pos)
            if (idx < 0) idx = low.indexOf(k)
            if (idx < 0) idx = Math.min(pos, Math.max(0, low.length - 1))
            words[i].offset = idx
            pos = Math.max(pos, idx + key.length)
        }
    }

    // LRCLIB entrega "lyricsfile": la letra con tiempo de inicio de CADA
    // palabra. Al usarla, el relleno del karaoke sigue exactamente el ritmo
    // real de la canción (rápido o lento según cada palabra), sin estimar.
    function parseLyricsFile(src) {
        const rows = String(src || "").split(/\r?\n/)
        const entries = []
        let cur = null
        let word = null
        let lineIndent = -1
        for (let i = 0; i < rows.length; i++) {
            const raw = rows[i]
            const t = raw.trim()
            if (t === "" || t.charAt(0) === "#") continue
            const indent = raw.length - raw.replace(/^\s+/, "").length
            let m = raw.match(/^\s*-\s+text:\s*(.*)$/)
            if (m) {
                if (lineIndent < 0) lineIndent = indent
                if (indent <= lineIndent) {
                    if (cur) entries.push(cur)
                    cur = { time: 0, text: root.yamlScalar(m[1]), words: [] }
                    word = null
                } else if (cur) {
                    word = { text: root.yamlScalar(m[1]), offset: 0, time: 0 }
                    cur.words.push(word)
                }
                continue
            }
            m = raw.match(/^\s+(start|end)_ms:\s*(-?[0-9.]+)/)
            if (m && cur) {
                const sec = (parseFloat(m[2]) || 0) / 1000
                if (word) {
                    if (m[1] === "start") word.time = sec
                    else word.end = sec
                } else if (m[1] === "start") {
                    cur.time = sec
                } else {
                    cur.end = sec
                }
            }
        }
        if (cur) entries.push(cur)
        const out = []
        for (let i = 0; i < entries.length; i++) {
            const l = entries[i]
            if (!l.text || !isFinite(l.time) || l.time < 0) continue
            if (/^[>|][+-]?$/.test(l.text)) continue   // escalar YAML plegado
            if (/^[℗©]/.test(l.text)) continue
            if (/^(lyrics|composed|produced|arranged|written|mixed|mastered|recorded|performed|vocals|music|words|op|sp)\s*(by)?\s*[:：]/i.test(l.text)) continue
            let ws = null
            if (l.words.length > 0) {
                ws = l.words.filter(function(w) {
                    return String(w.text || "").trim() !== "" && isFinite(w.time)
                })
                if (ws.length > 0) root.wordOffsets(l.text, ws)
                else ws = null
            }
            const entry = { time: l.time, text: l.text }
            if (isFinite(l.end) && l.end > l.time) entry.end = l.end
            if (ws) entry.words = ws
            out.push(entry)
        }
        return out
    }

    // Elige, entre los resultados de lrclib, el mejor candidato sincronizado:
    // primero por título/artista y después por duración. Evita coger la letra
    // de otra canción solo porque dura algo parecido. /api/get responde con un
    // objeto único y /api/search con un array: se normaliza primero.
    function bestLrcFrom(arr) {
        if (!arr) return []
        if (!Array.isArray(arr)) arr = [arr]
        const cands = []
        for (let i = 0; i < arr.length; i++) {
            const c = arr[i]
            if (!c) continue
            const hasLrc = c.syncedLyrics && c.syncedLyrics.trim() !== ""
            const hasFile = c.lyricsfile && String(c.lyricsfile).indexOf("lines:") !== -1
            if (hasLrc || hasFile) cands.push(c)
        }
        if (cands.length === 0) return []
        const dur = root.length || 0
        // Un video de YouTube puede incluir una intro más larga que el audio de
        // estudio; damos más margen solo en ese caso.
        const isYt = /youtu\.?be/i.test(root.trackUrl)
        const tol = isYt ? Math.max(20, dur * 0.08) : Math.max(6, dur * 0.04)
        let pool = cands
        if (dur > 0) {
            pool = cands.filter(function(c) {
                return !(c.duration > 0) || Math.abs(c.duration - dur) <= tol
            })
            if (pool.length === 0) return []
        }
        // Si hay candidatos con el mismo título, no dejamos que uno de otra
        // canción gane solo por tener una duración más cercana.
        const named = pool.filter(function(c) {
            return root.textMatches(root.trackInfo.title, c.trackName)
        })
        if (named.length > 0) pool = named
        const artist = root.trackInfo.artist === "—" ? "" : root.trackInfo.artist
        if (artist !== "") {
            const byArtist = pool.filter(function(c) {
                return root.textMatches(artist, c.artistName)
            })
            if (byArtist.length > 0) pool = byArtist
        }
        const wantT = root.normText(root.trackInfo.title)
        let best = pool[0], bestScore = 1e9
        for (let i = 0; i < pool.length; i++) {
            const d = pool[i].duration || 0
            let score = (dur > 0 && d > 0) ? Math.abs(d - dur) : 0
            if (wantT !== "" && root.normText(pool[i].trackName) === wantT) score -= 3
            // La letra con tiempos por palabra se rellena exactamente igual
            // que se canta; vale la pena preferirla si hay varias.
            const lf = String(pool[i].lyricsfile || "")
            if (lf.indexOf("words:") !== -1) score -= 2
            if (score < bestScore) { bestScore = score; best = pool[i] }
        }
        // lyricsfile trae el inicio/fin de cada verso y, cuando existe, el
        // tiempo de cada palabra. Si no se puede usar, recurrimos al LRC
        // tradicional (solo tiempos de línea).
        const lf = String(best.lyricsfile || "")
        let parsed = []
        if (lf.indexOf("lines:") !== -1)
            parsed = root.dropHeaderLines(root.parseLyricsFile(lf))
        if (parsed.length === 0 && best.syncedLyrics)
            parsed = root.dropHeaderLines(root.parseLrc(best.syncedLyrics))
        return parsed
    }

    function plainFromLrclib(arr) {
        if (!arr) return ""
        if (!Array.isArray(arr)) arr = [arr]
        let fallback = ""
        for (let i = 0; i < arr.length; i++) {
            if (!arr[i] || !arr[i].plainLyrics || arr[i].plainLyrics.trim() === "") continue
            const plain = arr[i].plainLyrics.trim()
            if (fallback === "") fallback = plain
            if (root.textMatches(root.trackInfo.title, arr[i].trackName)) return plain
        }
        return fallback
    }

    // Un LRC es utilizable si sus tiempos caben en la canción. Uno que
    // termina en los primeros segundos hace que el karaoke salte al final.
    function lrcPlausible(parsed) {
        if (!parsed || parsed.length === 0) return false
        if (parsed.length === 1) return true
        const dur = root.length || 0
        const first = parsed[0].time
        const last = parsed[parsed.length - 1].time
        if (!isFinite(first) || !isFinite(last) || last < first) return false
        if (dur > 45) {
            if (last < dur * 0.20) return false
            if (first > dur * 0.85) return false
        }
        return true
    }

    // Validación extra para el JSON de WhisperX: ordenado y con una duración
    // coherente con la pista.
    function alignedPlausible(lines) {
        if (!Array.isArray(lines) || lines.length === 0) return false
        for (let i = 0; i < lines.length; i++) {
            if (!lines[i] || !isFinite(lines[i].time)) return false
            if (i > 0 && lines[i].time < lines[i - 1].time - 0.01) return false
        }
        return root.lrcPlausible(lines)
    }

    function acceptSynced(parsed, prio) {
        if (parsed.length === 0 || root.lyricsDone) return false
        // LRC de otra versión o truncado: se ignora y se deja que respondan
        // las demás fuentes (o la letra plana como último recurso).
        if (!root.lrcPlausible(parsed)) return false
        // Se muestra el primero que llega, pero si luego responde una fuente
        // con mejor prioridad (p. ej. la coincidencia exacta de lrclib) se
        // sustituye. Antes ganaba la primera respuesta y QQ Music podía pisar
        // la letra buena con otra versión.
        if (prio >= root.acceptedPrio) return false
        root.acceptedPrio = prio
        root.syncedLines      = parsed
        root.plainLyrics      = ""
        root.lyricsEstimated  = false
        root.lyricsAligned    = false
        root.isLoadingLrc     = false
        root.currentLineIndex = -1
        root.updateKaraokeLine()
        return true
    }

    // Cierra la búsqueda cuando ya no queda ninguna respuesta pendiente.
    function finalizeLyrics() {
        if (root.lyricPending > 0 || root.lyricsDone || root.lyricKey !== root.versionKey) return
        if (root.syncedLines.length > 0) {
            root.lyricsDone   = true
            root.saveLyrics()
            root.maybeAlign()
            root.isLoadingLrc = false
            return
        }
        root.finishWithoutSynced()
    }

    function finishWithoutSynced() {
        root.isLoadingLrc = false
        root.lyricsDone = true
        if (root.cleanQuery(root.trackInfo.title) === "") {
            root.syncedLines = []
            root.plainLyrics = "No se pudo identificar la canción de este reproductor."
            return
        }
        // Si no hubo LRC real, usa la letra plana con tiempos aproximados
        if (root.plainFallback !== "") {
            const estimated = root.estimateTimings(root.plainFallback, root.length)
            if (estimated.length > 0) {
                root.syncedLines      = estimated
                root.plainLyrics      = ""
                root.lyricsEstimated  = true
                root.currentLineIndex = -1
                root.updateKaraokeLine()
                root.saveLyrics()
                root.maybeAlign()
                return
            }
            root.syncedLines = []
            root.plainLyrics = root.plainFallback
            return
        }
        root.syncedLines = []
        root.plainLyrics = root.gotLyricsResponse
            ? "No se encontró letra para esta canción."
            : "No se pudo conectar con el servidor de letras. Reintenta en un momento."
        if (root.gotLyricsResponse && root.syncMode === 2 && root.showLyrics) root.maybeAlign()
        else if (root.lyricsRetryCount < 3) lyricsRetryTimer.restart()
    }

    function onLyricReply(purl, pkind, pprio, pkey, pgen, text) {
        if (pkey !== root.versionKey || pgen !== root.lyricGen) return   // respuesta de una búsqueda anterior
        root.lyricPending = Math.max(0, root.lyricPending - 1)
        if (root.lyricsDone) return

        let data = null
        try { data = JSON.parse(text) } catch (e) { data = null }

        if (pkind === "lrclib") {
            root.gotLyricsResponse = true
            const parsed = root.bestLrcFrom(data)
            if (parsed.length > 0) {
                if (root.acceptSynced(parsed, pprio) && pprio === 0) {
                    root.pendingLyrics = []
                    root.stopAllLyricReqs()
                    root.lyricPending = 0
                }
            } else if (root.plainFallback === "") {
                const plain = root.plainFromLrclib(data)
                if (plain !== "") root.plainFallback = plain
            }
        } else if (pkind === "qq-search") {
            // La búsqueda da el songmid; con él se pide el LRC en un slot libre.
            // Se elige el resultado cuya duración (interval) coincide con la
            // pista, para no traer la letra de otra versión.
            let mid = ""
            try {
                const list = data && data.data && data.data.song && data.data.song.list
                if (list && list.length > 0) {
                    const dur = root.length || 0
                    let best = null, bestDiff = 1e9
                    for (let i = 0; i < list.length; i++) {
                        const d = parseFloat(list[i].interval) || 0
                        const diff = (dur > 0 && d > 0) ? Math.abs(d - dur) : 0
                        if (diff < bestDiff) { bestDiff = diff; best = list[i] }
                    }
                    if (best) {
                        const d = parseFloat(best.interval) || 0
                        if (dur <= 0 || d <= 0 || bestDiff <= Math.max(6, dur * 0.04))
                            mid = best.songmid || ""
                    }
                }
            } catch (e) { mid = "" }
            if (mid !== "" && !root.lyricsDone)
                root.launchLyricReq({ prio: 7, kind: "qq-lyric",
                    url: "https://c.y.qq.com/lyric/fcgi-bin/fcg_query_lyric_new.fcg?songmid="
                         + encodeURIComponent(mid) + "&format=json&nobase64=1" })
        } else if (pkind === "qq-lyric") {
            root.gotLyricsResponse = true
            const lrc = (data && typeof data.lyric === "string") ? data.lyric : ""
            const parsed = lrc !== "" ? root.dropHeaderLines(root.parseLrc(root.decodeEntities(lrc))) : []
            if (parsed.length > 0) root.acceptSynced(parsed, pprio)
        } else if (pkind === "lyricsovh") {
            if (data && data.lyrics && data.lyrics.trim() !== "") {
                root.gotLyricsResponse = true
                if (root.plainFallback === "") root.plainFallback = data.lyrics.trim()
            }
        }

        // Cuando ya no queda nada en vuelo: si hubo LRC se conserva el mejor;
        // si no, se usa la letra plana como último recurso.
        if (root.lyricPending === 0 && root.pendingLyrics.length) root.searchRemaining()
        if (root.lyricPending === 0) root.finalizeLyrics()
    }

    Process {
        id: artProc
        property int gen: 0
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0 && artProc.gen === root.artGen)
                root.artSource = "file://" + root.artDownloadPath
            if (exitCode !== 0 && artProc.gen === root.artGen && root.artFallbackUrl !== "") {
                root.pendingArtUrl = root.artFallbackUrl
                root.artFallbackUrl = ""
            }
            if (root.pendingArtUrl !== "") root.startArtDownload()
        }
    }

    // Alineación real (WhisperX) en segundo plano. El script escribe el JSON
    // por stdout y el progreso por stderr con prefijos STATUS:/ERROR:.
    Process {
        id: alignProc
        property bool sampling
        property double started
        property real initial
        property string targetKey: ""
        stdout: StdioCollector {
            id: alignOut
            waitForEnd: true
        }
        stderr: SplitParser {
            onRead: (line) => {
                if (!line) return
                if (alignProc.targetKey !== root.lyricKey) return
                if (line === "STATUS:Muestra lista") alignProc.sampling = false
                if (line.indexOf("ERROR:") === 0) root.alignError = line.substring(6)
                else if (line.indexOf("STATUS:") === 0) root.alignStatus = line.substring(7)
            }
        }
        onExited: (exitCode, exitStatus) => {
            root.alignRunning = false
            if (alignProc.targetKey !== root.lyricKey) return
            if (exitCode !== 0) {
                root.alignStatus = root.alignError !== "" ? root.alignError
                                                          : "No se pudo alinear la letra"
                alignMsgTimer.restart()
                return
            }
            try {
                const raw = String(alignOut.text || "")
                const marker = "__ALIGN_JSON__"
                const at = raw.lastIndexOf(marker)
                if (at < 0) throw new Error("sin JSON")
                const data = JSON.parse(raw.substring(at + marker.length))
                if (data?.ok && Number.isFinite(data.delay)) {
                    root.nudgeLyricDelay(data.delay - root.lyricDelay)
                    root.alignStatus = "Desfase calibrado"
                    alignMsgTimer.restart()
                    return
                }
                if (!data || !data.ok || !Array.isArray(data.lines)
                        || data.lines.length === 0)
                    throw new Error("respuesta vacía")
                if (!root.alignedPlausible(data.lines)) {
                    root.alignStatus = "La alineación no cuadra con esta pista; se mantiene la letra actual"
                    alignMsgTimer.restart()
                    return
                }
                const sameText = data.lines.length === root.syncedLines.length
                    && data.lines.every((line, i) => line.text === root.syncedLines[i].text)
                if (sameText) {
                    for (let i = 0; i < data.lines.length; i++) {
                        const previous = root.syncedLines[i]
                        if (previous.voice) data.lines[i].voice = previous.voice
                        if (!data.lines[i].words && previous.words?.length) {
                            const shift = data.lines[i].time - previous.time
                            data.lines[i].words = previous.words.map(w => ({
                                offset: w.offset, time: w.time + shift,
                                end: Number.isFinite(w.end) ? w.end + shift : undefined
                            }))
                        }
                    }
                } else root.translations = []
                root.syncedLines = data.lines
                root.lyricsEstimated = false
                root.lyricsAligned = true
                root.lyricsDone = true
                root.isLoadingLrc = false
                root.stopAllLyricReqs()
                root.lyricDelay = 0
                root.saveLyrics()
                root.currentLineIndex = -1
                root.updateKaraokeLine()
                root.alignStatus = "Letra alineada con la voz"
                alignMsgTimer.restart()
            } catch (e) {
                root.alignStatus = "No se pudo leer la alineación"
                alignMsgTimer.restart()
            }
        }
    }

    Timer {
        id: alignMsgTimer
        interval: 8000
        onTriggered: if (!root.alignRunning) root.alignStatus = ""
    }

    // Si la descarga o el modelo se quedan colgados, libera el proceso.
    Timer {
        id: alignTimeout
        interval: 900000
        running: root.alignRunning
        onTriggered: {
            if (alignProc.running) {
                alignProc.running = false
                root.alignRunning = false
                root.alignStatus = "La alineación tardó demasiado; inténtalo de nuevo"
                alignMsgTimer.restart()
            }
        }
    }

    ColumnLayout {
        id: body
        anchors.fill: parent
        spacing: 14
        // La caja exterior ya proporciona el fondo del karaoke.
        enabled: !root.showLyrics
        visible: !root.showLyrics

        // ── 1. CARÁTULA + TÍTULO + ARTISTA + BARRA + CONTROLES (vertical) ──
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true

            // Carátula centrada
            Item {
                id: normalCover
                Layout.alignment: Qt.AlignHCenter
                width: 280
                height: 280
                opacity: karaokeTransition.running ? 0 : 1


                Image {
                    id: artImg
                    anchors.fill: parent
                    source: root.artSource
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                    visible: !root.sidebarEffects
                }

                Rectangle {
                    id: artMask
                    anchors.fill: parent
                    radius: Theme.radiusMd
                    color: Theme.bgShell
                    visible: false
                }

                OpacityMask {
                    anchors.fill: parent
                    source: artImg
                    maskSource: artMask
                    visible: root.sidebarEffects && artImg.status === Image.Ready
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusMd
                    color: artImg.status !== Image.Ready ? Theme.tint : "transparent"
                    border.color: Theme.borderCard
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰝚"
                        color: Theme.tintStrong
                        font.family: Theme.font
                        font.pixelSize: 56
                        visible: artImg.status !== Image.Ready
                    }
                }
            }

            // Título (blanco) con carrusel horizontal
            Item {
                id: titleClip
                opacity: karaokeTransition.running ? 0 : 1
                Layout.fillWidth: true
                Layout.topMargin: 46
                implicitHeight: titleText.implicitHeight
                clip: true

                Text {
                    id: titleText
                    text: root.displayTitle
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 15
                    font.bold: true
                    // Centrado cuando cabe; el marquee corre cuando desborda
                    width: titleMarquee.running ? implicitWidth : titleClip.width
                    horizontalAlignment: Text.AlignLeft

                    SequentialAnimation {
                        id: titleMarquee
                        running: titleText.implicitWidth > titleClip.width
                        onRunningChanged: if (!running) titleText.x = 0
                        loops: Animation.Infinite
                        PauseAnimation { duration: 1500 }
                        NumberAnimation {
                            target: titleText
                            property: "x"
                            from: 0
                            to: -(titleText.implicitWidth - titleClip.width + 16)
                            duration: Math.max(2500, (titleText.implicitWidth - titleClip.width) * 40)
                            easing.type: Easing.Linear
                        }
                        PauseAnimation { duration: 900 }
                        NumberAnimation { target: titleText; property: "x"; to: 0; duration: 400; easing.type: Easing.OutCubic }
                    }
                }
            }

            // Artista (gris)
            Text {
                id: normalArtist
                opacity: karaokeTransition.running ? 0 : 1
                text: root.displayArtist
                color: Theme.fgDim
                Layout.topMargin: 14
                font.family: Theme.font
                font.pixelSize: 11
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignLeft
                Layout.fillWidth: true
            }

            // Barra de duración
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 14
                spacing: 8

                // Tiempo actual corriendo (izquierda de la píldora)
                Text {
                    text: root.fmtFull(root.position)
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 9
                    font.bold: true
                }

                Item {
                    Layout.fillWidth: true
                    implicitHeight: 14

                    Rectangle {
                        id: progressBg
                        anchors.fill: parent
                        radius: height / 2
                        color: Theme.tintHover
                        border.width: 1
                        border.color: progressMa.containsMouse ? Theme.borderFocus : Theme.borderCard
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        Rectangle {
                            id: progressFill
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.margins: progressBg.border.width
                            width: (parent.width - 2 * progressBg.border.width) * root.progressRatio
                            radius: height / 2
                            color: Theme.accent
                            Behavior on width { NumberAnimation { duration: 200 } }
                        }
                    }

                    MouseArea {
                        id: progressMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (root.player && root.player.canSeek && root.length > 0) {
                                const fraction = Math.max(0, Math.min(1, mouse.x / width))
                                root.player.position = fraction * root.length
                            }
                        }
                    }
                }

                // Duración total del video (derecha de la píldora)
                Text {
                    text: root.fmtFull(root.length)
                    color: Theme.fgMute
                    font.family: Theme.font
                    font.pixelSize: 9
                }
            }

            // Botones centrados
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 16
                spacing: 4
                MCtrl { icon: "-10"; size: 40; fontSize: 12; onP: () => {
                    if (root.player && root.player.canSeek)
                        root.player.position = Math.max(0, root.position - 10)
                } }
                MCtrl { icon: "󰒮"; onP: () => root.player?.previous() }
                MCtrl { icon: root.isPlaying ? "󰏤" : "󰐊"; big: true; onP: () => root.player?.togglePlaying() }
                MCtrl { icon: "󰒭"; onP: () => root.player?.next() }
                MCtrl { icon: "+10"; size: 40; fontSize: 12; onP: () => {
                    if (root.player && root.player.canSeek)
                        root.player.position = Math.min(root.length > 0 ? root.length : Number.MAX_VALUE, root.position + 10)
                } }

                Rectangle {
                    visible: root.hasLyrics
                    width: 32
                    height: 32
                    radius: 9
                    color: root.showLyrics ? Theme.tintStrong : Theme.tint
                    border.color: root.showLyrics ? Theme.borderFocus : Theme.borderCard
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: root.showLyrics ? "󰍬" : "󰍭"
                        color: root.showLyrics ? Theme.accent : Theme.fgMute
                        font.family: Theme.font
                        font.pixelSize: 15
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.showLyrics = true
                    }
                }
            }
        }

    }

    component InstrumentalDots: Row {
        id: dotRow
        property real progress: 0
        property real fill: progress
        Behavior on fill {
            enabled: dotRow.visible && Math.abs(dotRow.progress - dotRow.fill) < 0.15
            NumberAnimation { duration: root.syncMode === 0 ? 200 : 50; easing.type: Easing.Linear }
        }
        spacing: 8
        Repeater {
            model: 3
            delegate: Rectangle {
                required property int index
                readonly property real phase: Math.max(0, Math.min(1, dotRow.fill * 3 - index))
                width: 10; height: 10; radius: 5
                color: root.fullscreen ? "white" : Theme.fg
                opacity: 0.28 + 0.72 * phase
                scale: 1 + 0.18 * Math.sin(Math.PI * phase)
                antialiasing: true
            }
        }
    }

    Item {
        id: coverGlow
        z: -1
        x: transitionLayer.coordinate(normalCover, "x")
        y: transitionLayer.coordinate(normalCover, "y")
        width: normalCover.width
        height: width

        Item {
            id: haloLayer
            // Stay below the sidebar blur threshold so bright spots have no hard contour.
            opacity: 0.76
            parent: root.backgroundItem
            anchors.fill: parent
            z: -1
            visible: root.artworkReady
            layer.enabled: root.sidebarEffects
            clip: !root.sidebarEffects
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: haloLayer.width
                    height: haloLayer.height
                    radius: Theme.radiusLg
                }
            }
            Loader {
                id: sidebarCanvas
                anchors.fill: parent
                sourceComponent: lights
            }
        }
    }

    // Both windows follow one meter, with separate graphics resources.
    property real audioLevel: 0
    Behavior on audioLevel { NumberAnimation { duration: 120 } }
    Process {
        id: audioMonitor
        command: ["python3", Quickshell.shellDir + "/scripts/aurora-audio.py"]
        running: root.isPlaying && root.artSource !== ""
            && (stage.visible || (haloLayer.visible && root.Window.window?.visible === true))
        stdout: SplitParser {
            onRead: line => {
                const value = Number(line)
                if (line.trim() !== "" && Number.isFinite(value))
                    root.audioLevel = Math.sqrt(Math.max(0, Math.min(1, value)))
            }
        }
        onExited: root.audioLevel = 0
    }

    Component {
        id: lights
        Item {
            readonly property alias gradients: aurora.gradients
            Canvas {
                id: aurora
                readonly property bool expanded: parent?.parent === stageCanvas
                // Only the diffuse light needs a small texture. Keep the mask at display resolution.
                readonly property int reduction: expanded ? Math.max(6, Math.ceil(parent.width / 210)) : 6
                readonly property bool active: visible && (expanded ? stage.visible : root.Window.window?.visible === true)
                width: Math.ceil(parent.width / reduction)
                height: Math.ceil(parent.height / reduction)
                transformOrigin: Item.TopLeft
                scale: reduction
                smooth: true
                layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
                layer.smooth: true
                layer.effect: FastBlur { radius: 56 / aurora.reduction }
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()
                property var gradients: []
                property real phase: 0
                readonly property real level: root.audioLevel

                onLevelChanged: if (active) requestPaint()

                property string loadedSource: ""

                function updateSource() {
                    gradients = []
                    if (loadedSource !== "") unloadImage(loadedSource)
                    loadedSource = root.artSource
                    if (loadedSource !== "") loadImage(loadedSource)
                    requestPaint()
                }

                Connections {
                    target: root
                    function onArtSourceChanged() { aurora.updateSource() }
                }
                Component.onCompleted: updateSource()
                onImageLoaded: requestPaint()
                onPhaseChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    if (gradients.length === 0 && loadedSource !== "" && isImageLoaded(loadedSource)) {
                        ctx.drawImage(loadedSource, 0, 0, 24, 24)
                        const pixels = ctx.getImageData(0, 0, 24, 24).data
                        const palette = []
                        // Sample inward from each edge so borders don't hide the artwork.
                        for (let side = 0; side < 4; side++) {
                            for (let n = 0; n < 8; n++) {
                                let red = 0, green = 0, blue = 0, total = 0
                                for (let depth = 0; depth < 12; depth++) {
                                    for (let p = n * 3; p < n * 3 + 3; p++) {
                                        const x = [p, 23 - depth, 23 - p, depth][side]
                                        const y = [depth, p, 23 - depth, 23 - p][side]
                                        const i = (y * 24 + x) * 4
                                        const r = pixels[i], g = pixels[i + 1], b = pixels[i + 2]
                                        const chroma = Math.max(r, g, b) - Math.min(r, g, b)
                                        // Retain neutral covers while giving vivid colors more weight.
                                        const weight = pixels[i + 3] * (16 + chroma)
                                        red += r * weight
                                        green += g * weight
                                        blue += b * weight
                                        total += weight
                                    }
                                }
                                const scale = 255 * Math.max(1, total)
                                // Cache unit gradients per cover. Only transforms and opacity change per frame.
                                const glow = ctx.createRadialGradient(0, 0, 0, 0, 0, 1)
                                for (let j = 0; j <= 10; j++) {
                                    const t = j / 10
                                    const alpha = Math.exp(-5 * t * t) * (1 - t * t)
                                    glow.addColorStop(t, Qt.rgba(red / scale, green / scale,
                                        blue / scale, total ? alpha : 0))
                                }
                                palette.push(glow)
                            }
                        }
                        gradients = palette
                    }
                    ctx.clearRect(0, 0, canvasSize.width, canvasSize.height)
                    if (!gradients.length || width <= 0 || height <= 0) return
                    if (expanded) {
                        // Separate pools of light stay soft at any aspect ratio.
                        const size = Math.max(width, height * 1.2)
                        for (let j = 0; j < 6; j++) {
                            const a = phase * 0.5 + j * 2.4
                            const x = width * ([0.12, 0.32, 0.62, 0.87, 0.45, 0.06][j] + 0.08 * Math.sin(a))
                            const y = height * ([0.13, 0.55, 0.93, 0.25, 0.1, 0.87][j] + 0.09 * Math.cos(a))
                            const r = size * (0.58 + 0.13 * Math.sin(a) + 0.12 * level)
                            ctx.setTransform(r, 0, 0, r, x, y)
                            ctx.globalAlpha = 0.53 + 0.13 * level
                            ctx.fillStyle = gradients[(j * 5 + 2) % gradients.length]
                            ctx.fillRect(-1, -1, 2, 2)
                        }
                        return
                    }
                    const left = root.x + coverGlow.x
                    const top = root.y + coverGlow.y
                    const span = coverGlow.width
                    if (span <= 0) return

                    // Adjacent samples travel together so the motion survives the blur.
                    const compact = transitionLayer.progress
                    const reach = 210 + 30 * compact + 55 * level
                    const belowCover = Math.max(0, haloLayer.height - top - span) * (1 - compact)
                    for (let i = 0; i < gradients.length; i++) {
                        const angle = i * Math.PI / 16
                        const wave = Math.sin(phase - 2 * angle)
                        const swell = Math.cos(phase * 1.5 + 3 * angle)
                        const position = (i + 32 + 2.6 * wave + 1.1 * swell) / 8
                        const side = Math.floor(position) % 4
                        const offset = position % 1
                        let x = left + span * (side === 0 ? offset : side === 1 ? 1 : side === 2 ? 1 - offset : 0)
                        let y = top + span * (side === 0 ? 0 : side === 1 ? offset : side === 2 ? 1 : 1 - offset)
                        // Stretch the lower glow through the controls without moving its origin.
                        const lowerWeight = Math.max(0, (y - top) / span * 3 - 2)
                        if (compact > 0) {
                            // Stagger the lights across the lyrics independently of the thumbnail.
                            const row = Math.floor(i / 4)
                            const u = (i % 4 + 0.35 + 0.3 * (row % 2)) / 4
                            const v = (row + 0.5) / 8
                            const targetX = haloLayer.width * (u + 0.13 * wave)
                            const targetY = haloLayer.height * (v + 0.09 * swell)
                            x += (targetX - x) * compact
                            y += (targetY - y) * compact
                        }
                        const radius = reach * (1 + 0.35 * wave + 0.2 * swell)
                        const intensity = (0.31 + 0.14 * level + 0.19 * wave + 0.08 * swell)
                            * (1 - 0.42 * compact)
                        const r = radius / reduction
                        const ry = r + 2.15 * belowCover * lowerWeight / reduction
                        ctx.setTransform(r, 0, 0, ry, x / reduction, y / reduction)
                        ctx.globalAlpha = intensity
                        ctx.fillStyle = gradients[i]
                        ctx.fillRect(-1, -1, 2, 2)
                    }
                }
                NumberAnimation on phase {
                    running: aurora.active
                    from: 0
                    to: Math.PI * 4
                    duration: 6200
                    loops: Animation.Infinite
                }
            }
        }
    }

    // ── 2. VISOR KARAOKE: se superpone sobre todo el reproductor (estilo Apple Music) ──
    Rectangle {
        id: karaokeOverlay
        objectName: "karaokeOverlay"
        anchors.fill: parent
        z: 10
        visible: opacity > 0.01
        opacity: root.showLyrics ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        color: "transparent"
        clip: true

        RowLayout {
            id: karaokeHeader
            anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 2; leftMargin: 10; rightMargin: 10 }
            height: 64
            spacing: 8

            Item {
                id: karaokeCover
                Layout.preferredWidth: 64
                Layout.preferredHeight: 64
                opacity: karaokeTransition.running ? 0 : 1

                Image {
                    id: karaokeArt
                    anchors.fill: parent
                    source: root.artSource
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                    visible: !root.sidebarEffects
                }
                Rectangle {
                    id: karaokeArtMask
                    anchors.fill: parent
                    radius: Theme.radiusMd
                    visible: false
                }
                OpacityMask {
                    anchors.fill: parent
                    source: karaokeArt
                    maskSource: karaokeArtMask
                    visible: root.sidebarEffects && karaokeArt.status === Image.Ready
                }
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusMd
                    color: karaokeArt.status === Image.Ready ? "transparent" : Theme.tint
                    border.color: Theme.borderCard
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        visible: karaokeArt.status !== Image.Ready
                        text: "󰝚"
                        color: Theme.tintStrong
                        font.family: Theme.font
                        font.pixelSize: 24
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    id: karaokeTitle
                    opacity: karaokeTransition.running ? 0 : 1
                    Layout.fillWidth: true
                    text: root.displayTitle
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 15
                    font.bold: true
                    elide: Text.ElideRight
                }
                Text {
                    id: karaokeArtist
                    opacity: karaokeTransition.running ? 0 : 1
                    Layout.fillWidth: true
                    text: root.displayArtist
                    color: Theme.fgDim
                    font.family: Theme.font
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                radius: 9
                color: expandMouse.containsMouse ? Theme.tintStrong : Theme.tint
                Accessible.role: Accessible.Button
                Accessible.name: root.fullscreen ? "Salir de pantalla completa" : "Pantalla completa"
                Accessible.onPressAction: root.fullscreen = !root.fullscreen
                Text {
                    anchors.centerIn: parent
                    text: root.fullscreen ? "󰊔" : "󰊓"
                    font.family: Theme.font
                    font.pixelSize: 16
                    color: Theme.fg
                }
                MouseArea {
                    id: expandMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.fullscreen = !root.fullscreen
                }
            }

            Rectangle {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                radius: 9
                color: Theme.tintStrong
                border.color: Theme.borderFocus
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: "󰍬"
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 15
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showLyrics = false
                }
            }
        }

        Loader {
            id: sidebarLyrics
            objectName: "sidebarLyrics"
            active: karaokeOverlay.visible
            anchors { top: karaokeHeader.bottom; bottom: parent.bottom; left: parent.left; right: parent.right; topMargin: 8; leftMargin: 32; rightMargin: 32 }
            sourceComponent: lyricsView
        }
    }

    Component {
        id: lyricsView
        Item {
            id: view
            readonly property bool expanded: parent === stageLyrics
            // Render fullscreen glyphs directly instead of scaling a masked texture.
            readonly property bool effects: !expanded && root.syncMode !== 0 && GraphicsInfo.api !== GraphicsInfo.Software
            readonly property int glyphRenderer: expanded && GraphicsInfo.api !== GraphicsInfo.Software
                ? Text.CurveRendering : Text.QtRendering
            // Reopening can recreate the list after the active line has already changed.
            property bool snapToLine: true
            function restoreFocus() {
                snapToLine = true
                Qt.callLater(view.scrollToLine)
            }
            Component.onCompleted: restoreFocus()
            onVisibleChanged: if (visible) restoreFocus()
            Connections {
                target: root
                function onKaraokeActiveChanged() { if (root.karaokeActive) view.restoreFocus() }
                function onFullscreenChanged() { if (!root.fullscreen) view.restoreFocus() }
                function onCurrentLineIndexChanged() { Qt.callLater(view.scrollToLine) }
                function onInstrumentalIndexChanged() { Qt.callLater(view.scrollToLine) }
            }
            function scrollToLine() {
                if (!view.visible || !root.showLyrics || !karaokeList.count || karaokeList.height <= 0 || karaokeList.dragging) return
                if (snapToLine) {
                    lyricsScrollAnim.stop()
                    karaokeList.cancelFlick()
                }
                karaokeList.forceLayout()
                const idx = root.currentLineIndex
                if (idx < 0) {
                    lyricsScrollAnim.stop()
                    snapToLine = false
                    karaokeList.positionViewAtBeginning()
                    return
                }
                if (idx >= karaokeList.count) return
                let item = karaokeList.itemAtIndex(idx)
                if (!item) {
                    lyricsScrollAnim.stop()
                    karaokeList.positionViewAtIndex(idx, ListView.Center)
                    item = karaokeList.itemAtIndex(idx)
                    if (!item) return
                }
                // ListView puts its inline header above originY, often at negative coordinates.
                const start = karaokeList.headerItem?.y ?? karaokeList.originY
                const end = Math.max(start, start + karaokeList.contentHeight - karaokeList.height)
                const focus = root.instrumentalIndex === idx ? item.pauseCenter
                    : Math.min(item.verseHeight / 2, karaokeList.height * 0.24)
                const target = Math.max(start, Math.min(end, item.y + focus - karaokeList.height * 0.42))
                if (snapToLine) {
                    snapToLine = false
                    karaokeList.contentY = target
                    return
                }
                if (lyricsScrollAnim.running && Math.abs(lyricsScrollAnim.to - target) < 0.5) return
                lyricsScrollAnim.stop()
                if (Math.abs(karaokeList.contentY - target) < 0.5) return
                lyricsScrollAnim.from = karaokeList.contentY
                lyricsScrollAnim.to = target
                lyricsScrollAnim.start()
            }

            NumberAnimation {
                id: lyricsScrollAnim
                target: karaokeList
                property: "contentY"
                duration: 540
                easing.type: Easing.Bezier
                easing.bezierCurve: [0.22, 0.68, 0.24, 1, 1, 1]
            }

            ListView {
                id: karaokeList
                objectName: "karaokeList"
                visible: root.syncedLines.length > 0
                anchors.fill: parent
                model: root.syncedLines
                spacing: 0
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                cacheBuffer: Math.max(0, height)
                onCountChanged: Qt.callLater(view.scrollToLine)
                onModelChanged: {
                    lyricsScrollAnim.stop()
                    view.restoreFocus()
                }
                onHeightChanged: Qt.callLater(view.scrollToLine)
                onWidthChanged: Qt.callLater(view.scrollToLine)
                onMovementStarted: lyricsScrollAnim.stop()

                // Máscara vertical: las letras aparecen/desaparecen difuminadas
                // en los extremos superior e inferior del lienzo.
                layer.enabled: view.effects
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: karaokeList.width
                        height: karaokeList.height
                        gradient: Gradient {
                            GradientStop { position: 0.0;  color: "#00000000" }
                            GradientStop { position: 0.18; color: "#FF000000" }
                            GradientStop { position: 0.82; color: "#FF000000" }
                            GradientStop { position: 1.0;  color: "#00000000" }
                        }
                    }
                }

                // Espacio superior/inferior para poder colocar el verso activo
                // siempre dentro del área visible, incluso en la primera/última línea.
                header: Item {
                    width: karaokeList.width
                    height: karaokeList.height * 0.42 + (root.hasInstrumentalIntro ? 42 : 0)

                    InstrumentalDots {
                        id: waitingDots
                        y: karaokeList.height * 0.42 - height / 2
                        progress: root.instrumentalIndex === -1 ? root.instrumentalProgress : 1
                        opacity: root.hasInstrumentalIntro && root.instrumentalIndex === -1 ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 250 } }
                    }
                }
                footer: Item {
                    width: karaokeList.width
                    height: karaokeList.height * 0.58
                }

                delegate: Item {
                    id: lineRoot
                    required property var modelData
                    required property int index
                    readonly property bool isCurrent: index === root.currentLineIndex
                    readonly property bool hasPause: !!root.instrumentalPauses[index]
                    readonly property real verseHeight: lineBody.height
                    readonly property real pauseCenter: lineBody.height + 24 + 5
                    // clamp(1.75rem, 4.5vw, 2.4rem) ≈ 28px … 38px
                    readonly property real fontSize: view.expanded
                        ? Math.max(24, Math.min(68, karaokeList.width * 0.074, karaokeList.height * 0.078))
                        : Math.max(28, Math.min(38, karaokeList.width * 0.045))
                    readonly property real rowHeight: Math.ceil(metrics.height * 1.25)
                    // Envolvemos el texto manualmente para poder revelar el relleno
                    // fila visual por fila (y no dos renglones a la vez).
                    readonly property var wrappedLines: lineRoot.wrapText(lineRoot.modelData.text)
                    readonly property var rowOffsets: {
                        const text = String(lineRoot.modelData.text || "")
                        const offsets = []
                        let pos = 0
                        for (let i = 0; i < lineRoot.wrappedLines.length; i++) {
                            const row = lineRoot.wrappedLines[i]
                            while (pos < text.length && /\s/.test(text.charAt(pos))) pos++
                            const chars = [pos]
                            for (let j = 0; j < row.length; j++) {
                                if (/\s/.test(row.charAt(j))) {
                                    while (pos < text.length && /\s/.test(text.charAt(pos))) pos++
                                } else {
                                    pos = Math.min(text.length, pos + 1)
                                }
                                chars.push(pos)
                            }
                            offsets.push(chars)
                        }
                        return offsets
                    }

                    FontMetrics {
                        id: metrics
                        font.family: "Inter"
                        font.weight: Font.Bold
                        font.pixelSize: lineRoot.fontSize
                    }

                    function wrapText(raw) {
                        // Reserva espacio para el crecimiento de la línea activa y
                        // los trazos que sobresalen del ancho de avance de la fuente.
                        const maxW = Math.max(1, lineRoot.width / 1.03 - 12)
                        const fh = metrics.height // dependencia del tamaño de fuente
                        const words = String(raw || "").split(/\s+/).filter(w => w.length > 0)
                        if (words.length === 0) return [""]

                        const out = []
                        let cur = ""
                        for (let i = 0; i < words.length; i++) {
                            const word = words[i]
                            const cand = cur === "" ? word : cur + " " + word
                            if (metrics.advanceWidth(cand) <= maxW) {
                                cur = cand
                                continue
                            }
                            if (cur !== "") {
                                out.push(cur)
                                cur = ""
                            }
                            if (metrics.advanceWidth(word) <= maxW) {
                                cur = word
                                continue
                            }
                            // Palabra más ancha que el contenedor: corte por caracteres
                            let chunk = ""
                            for (let c = 0; c < word.length; c++) {
                                const test = chunk + word.charAt(c)
                                if (chunk === "" || metrics.advanceWidth(test) <= maxW)
                                    chunk = test
                                else {
                                    out.push(chunk)
                                    chunk = word.charAt(c)
                                }
                            }
                            if (chunk !== "") cur = chunk
                        }
                        if (cur !== "") out.push(cur)
                        return out.length > 0 ? out : [""]
                    }

                    // Convierte la posición en caracteres al ancho real de la fuente.
                    function revealWidth(row) {
                        const text = lineRoot.wrappedLines[row] || ""
                        const offsets = lineRoot.rowOffsets[row] || [0]
                        const progress = root.karaokeProgress * String(lineRoot.modelData.text || "").length
                        let whole = 0
                        while (whole < text.length && progress >= offsets[whole + 1]) whole++
                        const left = metrics.advanceWidth(text.substring(0, whole))
                        if (whole >= text.length || progress <= offsets[whole]) return left
                        const right = metrics.advanceWidth(text.substring(0, whole + 1))
                        const fraction = (progress - offsets[whole]) / Math.max(1, offsets[whole + 1] - offsets[whole])
                        return left + (right - left) * fraction
                    }

                    width: karaokeList.width
                    height: lineBody.height + 28 + (hasPause ? 42 : 0)
                    opacity: {
                        if (!view.expanded || lineRoot.isCurrent) return 1
                        const center = y - karaokeList.contentY + lineBody.height / 2
                        const edge = Math.min(center, karaokeList.height - center)
                        return Math.max(0, Math.min(1, edge / Math.max(1, karaokeList.height * 0.19)))
                    }

                    Item {
                        id: lineBody
                        width: parent.width
                        height: rowsColumn.height + translated.height
                        layer.enabled: view.effects && distance > 1 && !karaokeList.moving
                        readonly property int distance: Math.abs(lineRoot.index - root.currentLineIndex)
                        layer.effect: FastBlur { radius: Math.min(6, (lineBody.distance - 1) * 2) }
                        Text {
                            id: translated
                            renderType: view.glyphRenderer
                            anchors.top: rowsColumn.bottom
                            width: rowsColumn.width
                            text: [lineRoot.modelData.voice, root.translations[lineRoot.index]].filter(Boolean).join(" · ")
                            height: text ? implicitHeight : 0
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            color: view.expanded ? "#bfffffff" : Theme.fgDim
                            font.pixelSize: view.expanded ? 22 : 16
                        }
                        // El crecimiento de la línea activa nace a la izquierda,
                        // así nunca empuja el texto fuera del margen derecho.
                        transformOrigin: Item.Left
                        scale: lineRoot.isCurrent && !view.expanded ? 1.03 : 1.0
                        Behavior on scale {
                            NumberAnimation {
                                duration: 500
                                easing.type: Easing.Bezier
                                easing.bezierCurve: [0.22, 1, 0.36, 1]
                            }
                        }

                        Column {
                            id: rowsColumn
                            x: 3
                            width: Math.max(1, parent.width / 1.03 - 6)
                            spacing: 0

                            Repeater {
                                model: lineRoot.wrappedLines

                                delegate: Item {
                                    id: visRow
                                    required property string modelData
                                    required property int index
                                    readonly property real rowReveal: lineRoot.isCurrent
                                        ? lineRoot.revealWidth(index) : 0

                                    width: rowsColumn.width
                                    height: lineRoot.rowHeight

                                    // Texto base: verso pendiente o inactivo
                                    Text {
                                        id: lineBase
                                        width: parent.width
                                        height: lineRoot.rowHeight
                                        text: visRow.modelData
                                        renderType: view.glyphRenderer
                                        color: view.expanded
                                            ? (lineRoot.isCurrent ? "#afffffff" : "#72ffffff")
                                            : (lineRoot.isCurrent ? Theme.fgDim : Theme.fgMute)
                                        font.family: "Inter"
                                        font.weight: Font.Bold
                                        font.pixelSize: lineRoot.fontSize
                                        lineHeight: 1.25
                                        lineHeightMode: Text.ProportionalHeight
                                        wrapMode: Text.NoWrap
                                        textFormat: Text.PlainText
                                        horizontalAlignment: Text.AlignLeft
                                        verticalAlignment: Text.AlignTop
                                        transformOrigin: Item.Left
                                        Behavior on color { ColorAnimation { duration: 400; easing.type: Easing.OutCubic } }
                                    }

                                    // Relleno karaoke de esta fila visual
                                    Item {
                                        id: sungRow
                                        width: Math.min(parent.width, Math.max(0, visRow.rowReveal + (root.karaokeProgress >= 1 ? 3 : 0)))
                                        height: parent.height
                                        clip: true
                                        opacity: lineRoot.isCurrent ? 1.0 : 0.0
                                        visible: opacity > 0.01
                                        Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

                                        Text {
                                            width: visRow.width
                                            height: lineRoot.rowHeight
                                            text: visRow.modelData
                                            renderType: view.glyphRenderer
                                            color: view.expanded ? "white" : Theme.fg
                                            font.family: "Inter"
                                            font.weight: Font.Bold
                                            font.pixelSize: lineRoot.fontSize
                                            lineHeight: 1.25
                                            lineHeightMode: Text.ProportionalHeight
                                            wrapMode: Text.NoWrap
                                            textFormat: Text.PlainText
                                            horizontalAlignment: Text.AlignLeft
                                            verticalAlignment: Text.AlignTop

                                            // Brillo ambiental suave sólo en la parte ya cantada.
                                            layer.enabled: view.effects
                                            layer.effect: Glow {
                                                color: "#59FFFFFF"
                                                radius: 16
                                                samples: 25
                                                spread: 0.18
                                                transparentBorder: true
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    InstrumentalDots {
                        y: lineBody.height + 24
                        progress: root.instrumentalIndex === lineRoot.index ? root.instrumentalProgress : 1
                        opacity: root.instrumentalIndex === lineRoot.index ? 1 : 0
                        visible: lineRoot.hasPause && opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 250 } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton)
                                root.nudgeLyricDelay(root.position - modelData.time - root.lyricDelay)
                            else if (root.player && root.player.canSeek)
                                root.player.position = Math.max(0, Math.min(root.length || Infinity, modelData.time + root.lyricDelay))
                        }
                    }
                }
            }

            Flickable {
                visible: root.syncedLines.length === 0
                anchors.fill: karaokeList
                anchors.topMargin: view.expanded ? karaokeList.height * 0.15 : 0
                contentHeight: fallbackTxt.contentHeight
                clip: true

                Text {
                    id: fallbackTxt
                    width: parent.width
                    text: root.plainLyrics !== "" ? root.plainLyrics : "Reproduce una canción para cargar el Karaoke..."
                    color: view.expanded ? "#bbffffff" : Theme.fgDim
                    font.family: "Inter"
                    font.weight: Font.Bold
                    font.pixelSize: view.expanded ? 26 : 16
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                    horizontalAlignment: Text.AlignLeft
                    lineHeight: 1.25
                    lineHeightMode: Text.ProportionalHeight
                }
            }

        }
    }

    Item {
        id: transitionLayer
        anchors.fill: parent
        z: 20
        visible: karaokeTransition.running
        property real progress: root.showLyrics ? 1 : 0
        Behavior on progress {
            NumberAnimation { id: karaokeTransition; duration: 360; easing.type: Easing.InOutCubic }
        }

        function coordinate(item, axis) {
            // Read every ancestor position so layout changes update the binding.
            let position = 0
            for (let current = item; current && current !== root; current = current.parent)
                position += axis === "x" ? current.x : current.y
            return position
        }
        function interpolate(from, to) { return from + (to - from) * progress }

        Item {
            x: transitionLayer.interpolate(transitionLayer.coordinate(normalCover, "x"), transitionLayer.coordinate(karaokeCover, "x"))
            y: transitionLayer.interpolate(transitionLayer.coordinate(normalCover, "y"), transitionLayer.coordinate(karaokeCover, "y"))
            width: transitionLayer.interpolate(normalCover.width, karaokeCover.width)
            height: width
            Image {
                id: transitionArt
                anchors.fill: parent
                source: root.artSource
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
                visible: !root.sidebarEffects
            }
            Rectangle { id: transitionMask; anchors.fill: parent; radius: Theme.radiusMd; visible: false }
            OpacityMask { anchors.fill: parent; source: transitionArt; maskSource: transitionMask; visible: root.sidebarEffects && transitionArt.status === Image.Ready }
            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusMd
                color: transitionArt.status === Image.Ready ? "transparent" : Theme.tint
                border.color: Theme.borderCard
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    visible: transitionArt.status !== Image.Ready
                    text: "󰝚"
                    color: Theme.tintStrong
                    font.family: Theme.font
                    font.pixelSize: transitionLayer.interpolate(56, 24)
                }
            }
        }
        Text {
            x: transitionLayer.interpolate(transitionLayer.coordinate(titleClip, "x"), transitionLayer.coordinate(karaokeTitle, "x"))
            y: transitionLayer.interpolate(transitionLayer.coordinate(titleClip, "y"), transitionLayer.coordinate(karaokeTitle, "y"))
            width: transitionLayer.interpolate(titleClip.width, karaokeTitle.width)
            text: root.displayTitle
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 15
            font.bold: true
            elide: Text.ElideRight
        }
        Text {
            x: transitionLayer.interpolate(transitionLayer.coordinate(normalArtist, "x"), transitionLayer.coordinate(karaokeArtist, "x"))
            y: transitionLayer.interpolate(transitionLayer.coordinate(normalArtist, "y"), transitionLayer.coordinate(karaokeArtist, "y"))
            width: transitionLayer.interpolate(normalArtist.width, karaokeArtist.width)
            text: root.displayArtist
            color: Theme.fgDim
            font.family: Theme.font
            font.pixelSize: 11
            elide: Text.ElideRight
        }
    }

    function fmt(sec) {
        if (!sec || sec <= 0) return "0:00"
        return Math.floor(sec / 60) + ":" + String(Math.floor(sec % 60)).padStart(2, "0")
    }

    // Formato hh:mm:ss para los tiempos junto a la píldora
    function fmtFull(sec) {
        if (!sec || sec <= 0) return "00:00:00"
        const t = Math.floor(sec)
        const h = Math.floor(t / 3600)
        const m = Math.floor((t % 3600) / 60)
        const s = t % 60
        return (h < 10 ? "0" + h : "" + h) + ":" + (m < 10 ? "0" + m : m) + ":" + (s < 10 ? "0" + s : s)
    }
}
