import Quickshell.Io
import Quickshell.Services.Mpris
import QtQml
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../services"

Item {
    id: root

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

    // Separa "Artista - Canción" cuando el reproductor no da artista
    readonly property var trackInfo: {
        let t = root.trackTitle
        let a = root.trackArtist
        if ((a === "" || a === "—") && t.indexOf(" - ") !== -1) {
            const parts = t.split(" - ")
            a = parts[0].trim()
            t = parts.slice(1).join(" - ").trim()
        }
        return { title: t, artist: a }
    }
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

    // --- ESTADO DE KARAOKE / LETRAS ---
    property bool   showLyrics:       false
    property bool   isLoadingLrc:     false
    property string lastFetchedKey:   ""
    property var    syncedLines:      []   // { time: segundos, text: "verso" }
    property string plainLyrics:      ""
    property int    currentLineIndex: -1
    property real   karaokeProgress:  0    // 0..1 dentro del verso activo
    // Desfase manual (s) por canción. Positivo = la letra va más tarde.
    property real   lyricDelay:       0
    property var    lyricDelays:      ({})
    property string lyricKey:         ""   // clave de la búsqueda en curso (descarta respuestas viejas)
    property int    lyricGen:         0    // generación: cada nueva búsqueda invalida las anteriores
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

    // MPRIS no actualiza "position" solo: hay que pedirlo mientras suena
    Timer {
        interval: 200
        running: root.isPlaying
        repeat: true
        onTriggered: root.player?.positionChanged()
    }

    // Al cambiar de canción, busca la letra de inmediato (prefetch) para que
    // esté lista cuando abras el karaoke en vez de empezar a buscar entonces.
    Timer { id: fetchDebounce; interval: 250; onTriggered: root.maybeFetch() }
    onTrackTitleChanged:  fetchDebounce.restart()
    onTrackArtistChanged: fetchDebounce.restart()
    Component.onCompleted: { fetchDebounce.restart(); root.refreshArt() }
    onArtRemoteUrlChanged: root.refreshArt()

    function maybeFetch() {
        if (!root.hasPlayer) return
        const key = root.displayTitle + "__" + root.displayArtist
        if (key === root.lastFetchedKey) return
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

    function refreshArt() {
        root.artGen++
        const url = root.artRemoteUrl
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
        artProc.command = ["curl", "-sL", "--max-time", "10", "-o", path, url]
        artProc.running = true
    }

    onPositionChanged: updateKaraokeLine()

    function updateKaraokeLine() {
        if (!root.showLyrics || root.syncedLines.length === 0) {
            root.currentLineIndex = -1
            root.karaokeProgress = 0
            return
        }
        const pos = root.position - root.lyricDelay
        let idx = -1
        for (let i = 0; i < root.syncedLines.length; i++) {
            if (pos + 0.25 >= root.syncedLines[i].time) idx = i
            else break
        }
        if (idx !== root.currentLineIndex) {
            root.currentLineIndex = idx
            root.scrollToLine(idx)
            recenterTimer.restart()
        }
        // Progreso continuo dentro de la línea actual: se usa para rellenar
        // el texto de izquierda a derecha sin cortes.
        if (idx >= 0) {
            const line = root.syncedLines[idx]
            const start = line.time
            const next = idx + 1 < root.syncedLines.length ? root.syncedLines[idx + 1].time : 0
            const gap = next > start ? next - start : (root.length > start ? root.length - start : 4)
            const ws = line.words
            if (ws && ws.length > 1) {
                // LRC enriquecido: avance exacto por palabra.
                let i = 0
                while (i + 1 < ws.length && pos >= ws[i + 1].time) i++
                const t0 = ws[i].time
                const t1 = i + 1 < ws.length
                    ? ws[i + 1].time
                    : Math.max(t0 + 0.3, (ws[i].end || (start + gap)))
                const c0 = ws[i].offset
                const total = Math.max(1, (line.text || "").length)
                const c1 = i + 1 < ws.length ? ws[i + 1].offset : total
                const frac = Math.max(0, Math.min(1, (pos - t0) / Math.max(0.12, t1 - t0)))
                root.karaokeProgress = Math.max(0, Math.min(1,
                    (c0 + frac * Math.max(0, c1 - c0)) / total))
            } else {
                // Sin tiempos por palabra: no estires el relleno durante un
                // silencio instrumental. Se estima la duración cantada por
                // longitud del verso y se limita al hueco real hasta la
                // siguiente línea (nunca dos líneas a la vez).
                const txtLen = (line.text || "").length
                const est = Math.min(gap, Math.max(1.4, txtLen * 0.12))
                root.karaokeProgress = Math.max(0, Math.min(1,
                    (pos - start) / Math.max(0.35, est)))
            }
        } else {
            root.karaokeProgress = 0
        }
    }

    // Ajuste fino manual del desfase (positivo retrasa la letra). Se guarda
    // por canción durante la sesión.
    function nudgeLyricDelay(delta) {
        const key = root.lyricKey || (root.displayTitle + "__" + root.displayArtist)
        const d = Math.round((root.lyricDelay + delta) * 10) / 10
        root.lyricDelay = d
        const copy = Object.assign({}, root.lyricDelays)
        if (d === 0) delete copy[key]
        else copy[key] = d
        root.lyricDelays = copy
        root.updateKaraokeLine()
    }

    function currentLrcText() {
        const out = []
        for (let i = 0; i < root.syncedLines.length; i++) {
            const l = root.syncedLines[i]
            const t = Math.max(0, l.time)
            const m = Math.floor(t / 60)
            const s = t - m * 60
            const ss = (s < 10 ? "0" : "") + s.toFixed(2)
            out.push("[" + (m < 10 ? "0" : "") + m + ":" + ss + "]" + l.text)
        }
        return out.join("\n")
    }

    // Alineación real con WhisperX: descarga el audio de la pista, transcribe
    // para detectar el desfase y ajusta palabra por palabra la letra conocida.
    function startAlignment() {
        if (root.alignRunning || root.syncedLines.length === 0) return
        const md = (root.player && root.player.metadata) ? root.player.metadata : ({})
        let url = md["xesam:url"] || ""
        if (Array.isArray(url)) url = url[0] || ""
        if (url === "") {
            root.alignStatus = "Esta pista no expone una URL de audio (¿Spotify?)"
            alignMsgTimer.restart()
            return
        }
        const home = Quickshell.env("HOME") || ""
        const py = home + "/.local/share/quickshell-lyrics/profile/bin/python"
        const script = home + "/.config/quickshell/scripts/align_lyrics.py"
        root.alignRunning = true
        root.alignError = ""
        root.alignStatus = "Preparando alineación…"
        alignProc.targetKey = root.lyricKey
        alignProc.command = [py, script,
            "--title", root.trackInfo.title,
            "--artist", (root.trackInfo.artist === "—" ? "" : root.trackInfo.artist),
            "--duration", String(Math.round(root.length || 0)),
            "--url", url,
            "--lrc-text", root.currentLrcText(),
            "--model", "base"]
        alignProc.running = true
    }

    // Mantiene el verso activo a ~35 % desde la parte superior de la pantalla
    function scrollToLine(idx) {
        if (idx < 0) return
        Qt.callLater(function() {
            if (!karaokeList || idx >= karaokeList.count) return
            const kids = karaokeList.contentItem ? karaokeList.contentItem.children : []
            let item = null
            for (let i = 0; i < kids.length; i++) {
                if (kids[i].index === idx) { item = kids[i]; break }
            }
            // Si el delegate aún no existe (salto lejano), posiciona directo
            if (!item) {
                karaokeList.positionViewAtIndex(idx, ListView.Center)
                return
            }
            const maxY = Math.max(0, karaokeList.contentHeight - karaokeList.height)
            const target = Math.max(0, Math.min(maxY, item.y + item.height / 2 - karaokeList.height * 0.35))
            lyricsScrollAnim.stop()
            lyricsScrollAnim.to = target
            lyricsScrollAnim.start()
        })
    }

    NumberAnimation {
        id: lyricsScrollAnim
        target: karaokeList
        property: "contentY"
        duration: 620
        easing.type: Easing.InOutCubic
    }

    // Re-centra la línea actual cuando termina de crecer (el alto cambia durante la animación)
    Timer {
        id: recenterTimer
        interval: 420
        onTriggered: root.scrollToLine(root.currentLineIndex)
    }

    // Limpia títulos sucios de YouTube para que lrclib encuentre la canción
    function cleanQuery(str) {
        return (str || "")
            .replace(/\(.*?(official|video|audio|lyrics|letra|hd|4k|visualizer|remastered).*?\)/gi, "")
            .replace(/\[.*?(official|video|audio|lyrics|letra|hd|4k|visualizer|remastered).*?\]/gi, "")
            .replace(/ft\.|feat\./gi, "")
            .replace(/[-|]/g, " ")
            .replace(/\s+/g, " ")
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
                if (words.length > 1) entry.words = words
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
        const artist = (root.trackInfo.artist || "").toLowerCase().trim()
        for (let i = 0; i < raw.length; i++) {
            const s = raw[i].trim()
            if (s === "" || /^\[.*\]$/.test(s)) continue
            if (lines.length === 0 && artist !== "") {
                const low = s.toLowerCase()
                // lyrics.ovh suele anteponer el nombre del artista (a veces truncado)
                if (low === artist || (low.length >= 4 && artist.indexOf(low + " ") === 0)) continue
            }
            lines.push(s)
        }
        if (lines.length === 0) return []

        let total = duration > 0 ? duration : lines.length * 3.2
        // Si la duración recibida es imposible para la cantidad de versos
        // (p. ej. milisegundos leídos como segundos), usa la estimación por
        // longitud de frase en vez de comprimir toda la letra en segundos.
        if (total < lines.length * 0.9) total = lines.length * 3.2
        const start = Math.min(4, total * 0.06)
        const end = Math.max(start + 1, total - Math.min(4, total * 0.06))
        const usable = end - start

        const weights = []
        let sum = 0
        for (let i = 0; i < lines.length; i++) {
            const w = Math.max(8, lines[i].length)
            weights.push(w)
            sum += w
        }

        const out = []
        let t = start
        for (let i = 0; i < lines.length; i++) {
            out.push({ time: t, text: lines[i] })
            t += usable * (weights[i] / sum)
        }
        return out
    }

    function fetchLyrics() {
        if (!root.hasPlayer) return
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
        if (alignProc.running) alignProc.running = false
        root.lyricsDone       = false
        root.gotLyricsResponse = false
        root.lyricPending     = 0
        root.acceptedPrio     = 99
        root.lyricGen++

        const cleanT = cleanQuery(root.trackInfo.title)
        const cleanA = cleanQuery(root.trackInfo.artist === "—" ? "" : root.trackInfo.artist)
        const base = "https://lrclib.net/api"
        const dur = Math.round(root.length || 0)
        const reqs = []

        // Coincidencia exacta en lrclib: lo más rápido y preciso cuando hay duración
        if (cleanT !== "" && cleanA !== "" && dur > 30)
            reqs.push({ prio: 0, kind: "lrclib",
                        url: base + "/get?artist_name=" + encodeURIComponent(cleanA)
                             + "&track_name=" + encodeURIComponent(cleanT)
                             + "&album_name=&duration=" + dur })

        if (cleanT !== "") {
            reqs.push({ prio: 1, kind: "lrclib", url: base + "/search?track_name=" + encodeURIComponent(cleanT)
                        + (cleanA !== "" ? "&artist_name=" + encodeURIComponent(cleanA) : "") })
            reqs.push({ prio: 2, kind: "lrclib", url: base + "/search?q="
                        + encodeURIComponent((cleanT + " " + cleanA).trim()) })
            // Variante sin paréntesis/corchetes (feat., oficial, etc.) para títulos sucios
            const bareT = cleanT.replace(/\s*[\(\[].*?[\)\]]/g, "").replace(/\s+/g, " ").trim()
            if (bareT !== "" && bareT !== cleanT)
                reqs.push({ prio: 3, kind: "lrclib", url: base + "/search?q="
                            + encodeURIComponent((bareT + " " + cleanA).trim()) })
        }

        // QQ Music suele tener LRC sincronizado aunque lrclib no tenga la canción
        if (cleanT !== "")
            reqs.push({ prio: 5, kind: "qq-search", url: "https://c.y.qq.com/soso/fcgi-bin/client_search_cp?w="
                        + encodeURIComponent((cleanT + " " + cleanA).trim()) + "&format=json&n=5" })

        // Último recurso: letra plana (sin sincronizar)
        if (cleanT !== "" && cleanA !== "")
            reqs.push({ prio: 9, kind: "lyricsovh", url: "https://api.lyrics.ovh/v1/"
                        + encodeURIComponent(cleanA) + "/" + encodeURIComponent(cleanT) })

        root.lyricKey = root.displayTitle + "__" + root.displayArtist
        root.lastFetchedKey = root.lyricKey
        // Recupera el desfase manual que ya tuviera esta canción.
        root.lyricDelay = root.lyricDelays[root.lyricKey] || 0
        root.isLoadingLrc = true
        for (let i = 0; i < reqs.length; i++) root.launchLyricReq(reqs[i])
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

    // Pool de peticiones HTTP concurrentes: todas las consultas salen a la vez
    // y la primera LRC sincronizada buena gana (race). Los fallos de una
    // consulta ya no retrasan a las demás.
    Instantiator {
        id: lyricPool
        model: 7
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
        slot.command = ["curl", "-s", "--connect-timeout", "3", "--max-time", "6",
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

    // Elige, entre los resultados de lrclib, el mejor candidato sincronizado
    // (con duración más cercana a la de la pista actual). /api/get responde con
    // un objeto único y /api/search con un array: se normaliza primero.
    function bestLrcFrom(arr) {
        if (!arr) return []
        if (!Array.isArray(arr)) arr = [arr]
        const cands = []
        for (let i = 0; i < arr.length; i++)
            if (arr[i] && arr[i].syncedLyrics && arr[i].syncedLyrics.trim() !== "") cands.push(arr[i])
        if (cands.length === 0) return []
        const dur = root.length || 0
        const tol = Math.max(5, dur * 0.03)
        // Descarta versiones distintas (directo, remix, video con intro…):
        // una letra con otra duración casi nunca cuadra con la voz.
        let pool = cands
        if (dur > 0) {
            pool = cands.filter(function(c) {
                return !(c.duration > 0) || Math.abs(c.duration - dur) <= tol
            })
            if (pool.length === 0) return []
        }
        let best = pool[0], bestScore = 1e9
        for (let i = 0; i < pool.length; i++) {
            const d = pool[i].duration || 0
            const score = (dur > 0 && d > 0) ? Math.abs(d - dur) : 0
            if (score < bestScore) { bestScore = score; best = pool[i] }
        }
        return root.dropHeaderLines(root.parseLrc(best.syncedLyrics))
    }

    function plainFromLrclib(arr) {
        if (!arr) return ""
        if (!Array.isArray(arr)) arr = [arr]
        for (let i = 0; i < arr.length; i++)
            if (arr[i] && arr[i].plainLyrics && arr[i].plainLyrics.trim() !== "")
                return arr[i].plainLyrics.trim()
        return ""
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
        if (parsed.length === 0 || root.lyricsDone) return
        // LRC de otra versión o truncado: se ignora y se deja que respondan
        // las demás fuentes (o la letra plana como último recurso).
        if (!root.lrcPlausible(parsed)) return
        // Si ya se aceptó un LRC mejor colocado no hay nada que mejorar
        if (prio >= root.acceptedPrio) { root.lyricsDone = true; root.stopAllLyricReqs(); return }
        root.acceptedPrio = prio
        root.syncedLines      = parsed
        root.plainLyrics      = ""
        root.lyricsEstimated  = false
        root.isLoadingLrc     = false
        root.currentLineIndex = -1
        root.lyricsDone       = true
        root.stopAllLyricReqs()
        root.updateKaraokeLine()
    }

    function finishWithoutSynced() {
        root.isLoadingLrc = false
        root.lyricsDone = true
        // Si no hubo LRC real, usa la letra plana con tiempos aproximados
        if (root.plainFallback !== "") {
            const estimated = root.estimateTimings(root.plainFallback, root.length)
            if (estimated.length > 0) {
                root.syncedLines      = estimated
                root.plainLyrics      = ""
                root.lyricsEstimated  = true
                root.currentLineIndex = -1
                root.updateKaraokeLine()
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
    }

    function onLyricReply(purl, pkind, pprio, pkey, pgen, text) {
        if (pgen !== root.lyricGen) return   // respuesta de una búsqueda anterior
        if (root.lyricsDone) return
        root.lyricPending = Math.max(0, root.lyricPending - 1)

        let data = null
        try { data = JSON.parse(text) } catch (e) { data = null }

        if (pkind === "lrclib") {
            root.gotLyricsResponse = true
            const parsed = root.bestLrcFrom(data)
            if (parsed.length > 0) { root.acceptSynced(parsed, pprio); return }
            if (root.plainFallback === "") {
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
                root.launchLyricReq({ prio: 6, kind: "qq-lyric",
                    url: "https://c.y.qq.com/lyric/fcgi-bin/fcg_query_lyric_new.fcg?songmid="
                         + encodeURIComponent(mid) + "&format=json&nobase64=1" })
        } else if (pkind === "qq-lyric") {
            root.gotLyricsResponse = true
            const lrc = (data && typeof data.lyric === "string") ? data.lyric : ""
            const parsed = lrc !== "" ? root.dropHeaderLines(root.parseLrc(root.decodeEntities(lrc))) : []
            if (parsed.length > 0) { root.acceptSynced(parsed, pprio); return }
        } else if (pkind === "lyricsovh") {
            if (data && data.lyrics && data.lyrics.trim() !== "") {
                root.gotLyricsResponse = true
                if (root.plainFallback === "") root.plainFallback = data.lyrics.trim()
            }
        }

        // Sin resultados: decide el fallback cuando ya no queda nada en vuelo
        if (root.lyricPending === 0 && !root.lyricsDone) root.finishWithoutSynced()
    }

    Process {
        id: artProc
        property int gen: 0
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0 && artProc.gen === root.artGen)
                root.artSource = "file://" + root.artDownloadPath
            if (root.pendingArtUrl !== "") root.startArtDownload()
        }
    }

    // Alineación real (WhisperX) en segundo plano. El script escribe el JSON
    // por stdout y el progreso por stderr con prefijos STATUS:/ERROR:.
    Process {
        id: alignProc
        property string targetKey: ""
        stdout: StdioCollector {
            id: alignOut
            waitForEnd: true
        }
        stderr: SplitParser {
            onRead: (line) => {
                if (!line) return
                if (alignProc.targetKey !== root.lyricKey) return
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
                if (!data || !data.ok || !Array.isArray(data.lines)
                        || data.lines.length === 0)
                    throw new Error("respuesta vacía")
                if (!root.alignedPlausible(data.lines)) {
                    root.alignStatus = "La alineación no cuadra con esta pista; se mantiene la letra actual"
                    alignMsgTimer.restart()
                    return
                }
                root.syncedLines = data.lines
                root.lyricsEstimated = false
                root.lyricsAligned = true
                root.lyricsDone = true
                root.isLoadingLrc = false
                root.stopAllLyricReqs()
                root.lyricDelay = 0
                const copy = Object.assign({}, root.lyricDelays)
                delete copy[root.lyricKey]
                root.lyricDelays = copy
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
        // El reproductor queda detrás del karaoke como fondo desenfocado
        // (cristal esmerilado). Se desactiva para no capturar clics.
        enabled: !root.showLyrics
        layer.enabled: root.showLyrics
        layer.effect: FastBlur {
            radius: 56
            transparentBorder: true
        }

        // ── 1. CARÁTULA + TÍTULO + ARTISTA + BARRA + CONTROLES (vertical) ──
        ColumnLayout {
            spacing: 10
            Layout.fillWidth: true

            // Carátula centrada
            Item {
                Layout.alignment: Qt.AlignHCenter
                width: 200
                height: 200

                Image {
                    id: artImg
                    anchors.fill: parent
                    source: root.artSource
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                    visible: false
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
                    visible: artImg.status === Image.Ready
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
                Layout.fillWidth: true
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
                text: root.displayArtist
                color: Theme.fgDim
                font.family: Theme.font
                font.pixelSize: 11
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignLeft
                Layout.fillWidth: true
            }

            // Barra de duración
            RowLayout {
                Layout.fillWidth: true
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

                // Botón de karaoke: muestra/oculta la letra; si ya se buscó
                // al cambiar de canción (prefetch) solo se muestra, y si
                // terminó sin letra reintenta la búsqueda.
                Rectangle {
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
                        onClicked: {
                            root.showLyrics = !root.showLyrics
                            if (root.showLyrics) {
                                if (root.syncedLines.length === 0 && !root.isLoadingLrc)
                                    root.fetchLyrics()   // reintento: si no encontró nada
                                else
                                    root.updateKaraokeLine()
                            }
                        }
                    }
                }
            }
        }

    }

    // ── 2. VISOR KARAOKE: se superpone sobre todo el reproductor (estilo Apple Music) ──
    Rectangle {
        id: karaokeOverlay
        anchors.fill: parent
        z: 10
        visible: opacity > 0.01
        opacity: root.showLyrics ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        scale: root.showLyrics ? 1.0 : 0.96
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        // Velo neutro mínimo sobre el fondo desenfocado para legibilidad
        color: Qt.rgba(0, 0, 0, 0.18)
        clip: true

        ListView {
            id: karaokeList
            visible: root.syncedLines.length > 0
            anchors.fill: parent
            anchors.leftMargin: 32
            anchors.rightMargin: 32
            model: root.syncedLines
            spacing: 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            onCountChanged: root.scrollToLine(root.currentLineIndex)
            onMovementStarted: lyricsScrollAnim.stop()

            // Máscara vertical: las letras aparecen/desaparecen difuminadas
            // en los extremos superior e inferior del lienzo.
            layer.enabled: true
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
            // siempre al 35 % de la altura, incluso en la primera/última línea.
            header: Item {
                width: karaokeList.width
                height: karaokeList.height * 0.35
            }
            footer: Item {
                width: karaokeList.width
                height: karaokeList.height * 0.65
            }

            delegate: Item {
                id: lineRoot
                required property var modelData
                required property int index
                readonly property bool isCurrent: index === root.currentLineIndex
                // clamp(1.75rem, 4.5vw, 2.4rem) ≈ 28px … 38px
                readonly property real fontSize: Math.max(28, Math.min(38, karaokeList.width * 0.045))
                readonly property real rowHeight: Math.ceil(metrics.height * 1.25)
                // Envolvemos el texto manualmente para poder revelar el relleno
                // fila visual por fila (y no dos renglones a la vez).
                readonly property var wrappedLines: lineRoot.wrapText(lineRoot.modelData.text)
                readonly property var lineWidths: {
                    const fh = metrics.height // dependencia del tamaño de fuente
                    const lines = lineRoot.wrappedLines
                    const widths = []
                    let total = 0
                    for (let i = 0; i < lines.length; i++) {
                        const w = Math.max(1, metrics.advanceWidth(lines[i]))
                        widths.push(w)
                        total += w
                    }
                    return { widths: widths, total: Math.max(1, total) }
                }

                FontMetrics {
                    id: metrics
                    font.family: "Inter"
                    font.weight: Font.Bold
                    font.pixelSize: lineRoot.fontSize
                }

                function wrapText(raw) {
                    const maxW = Math.max(1, lineRoot.width)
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

                // Reparte el progreso entre las filas visuales según su ancho,
                // de modo que primero se completa la fila de arriba y luego la
                // de abajo, siguiendo el orden de lectura.
                function revealFraction(row) {
                    const widths = lineRoot.lineWidths.widths
                    let before = 0
                    for (let i = 0; i < row; i++) before += widths[i]
                    const w = Math.max(1, widths[row] || 1)
                    const revealed = root.karaokeProgress * lineRoot.lineWidths.total
                    return Math.max(0, Math.min(1, (revealed - before) / w))
                }

                width: karaokeList.width
                height: lineBody.height + 28   // separación vertical generosa entre versos

                Behavior on height { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

                Item {
                    id: lineBody
                    width: parent.width
                    height: rowsColumn.height
                    // El crecimiento de la línea activa nace a la izquierda,
                    // así nunca empuja el texto fuera del margen derecho.
                    transformOrigin: Item.Left
                    scale: lineRoot.isCurrent ? 1.03 : 1.0
                    Behavior on scale {
                        NumberAnimation {
                            duration: 500
                            easing.type: Easing.Bezier
                            easing.bezierCurve: [0.22, 1, 0.36, 1]
                        }
                    }

                    Column {
                        id: rowsColumn
                        width: parent.width
                        spacing: 0

                        Repeater {
                            model: lineRoot.wrappedLines

                            delegate: Item {
                                id: visRow
                                required property string modelData
                                required property int index
                                readonly property real rowReveal: lineRoot.isCurrent
                                    ? lineRoot.revealFraction(index) * (lineRoot.lineWidths.widths[index] || 0)
                                    : 0

                                width: rowsColumn.width
                                height: lineRoot.rowHeight

                                // Texto base: verso pendiente o inactivo
                                Text {
                                    id: lineBase
                                    width: parent.width
                                    height: lineRoot.rowHeight
                                    text: visRow.modelData
                                    color: lineRoot.isCurrent ? Qt.rgba(1, 1, 1, 0.35)
                                                              : Qt.rgba(1, 1, 1, 0.25)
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
                                    width: Math.min(parent.width, Math.max(0, visRow.rowReveal))
                                    height: parent.height
                                    clip: true
                                    opacity: lineRoot.isCurrent ? 1.0 : 0.0
                                    visible: opacity > 0.01
                                    Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.Linear } }
                                    Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

                                    Text {
                                        width: visRow.width
                                        height: lineRoot.rowHeight
                                        text: visRow.modelData
                                        color: "#FFFFFF"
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
                                        layer.enabled: true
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

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.player && root.player.canSeek)
                            root.player.position = modelData.time
                    }
                }
            }
        }

        // Indicador de espera: aparece cuando la música ya suena pero la
        // primera línea de la letra todavía no ha empezado.
        Item {
            id: waitingDots
            z: 5
            visible: root.showLyrics && root.syncedLines.length > 0 && root.currentLineIndex < 0
            anchors.left: parent.left
            anchors.leftMargin: 32
            anchors.top: parent.top
            anchors.topMargin: Math.max(0, parent.height * 0.35 - height / 2)
            width: dotsText.implicitWidth
            height: dotsText.implicitHeight

            Text {
                id: dotsText
                text: "•••"
                color: Qt.rgba(1, 1, 1, 0.55)
                font.family: "Inter"
                font.weight: Font.Bold
                font.pixelSize: 30
                font.letterSpacing: 5

                SequentialAnimation on opacity {
                    running: waitingDots.visible
                    loops: Animation.Infinite
                    NumberAnimation { from: 0.25; to: 1.0; duration: 750; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 1.0; to: 0.25; duration: 750; easing.type: Easing.InOutSine }
                }
            }
        }

        Flickable {
            visible: root.syncedLines.length === 0
            anchors { fill: parent; topMargin: 44; leftMargin: 32; rightMargin: 32; bottomMargin: 32 }
            contentHeight: fallbackTxt.contentHeight
            clip: true

            Text {
                id: fallbackTxt
                width: parent.width
                text: root.plainLyrics !== "" ? root.plainLyrics : "Reproduce una canción para cargar el Karaoke..."
                color: Qt.rgba(1, 1, 1, 0.35)
                font.family: "Inter"
                font.weight: Font.Bold
                font.pixelSize: 16
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignLeft
                lineHeight: 1.25
                lineHeightMode: Text.ProportionalHeight
            }
        }

        // Estado de la alineación automática
        Text {
            visible: root.alignStatus !== ""
            anchors { left: parent.left; bottom: parent.bottom; leftMargin: 12; bottomMargin: 40 }
            width: parent.width - 24
            text: root.alignStatus
            color: "#B3FFFFFF"
            font.family: "Inter"
            font.pixelSize: 9
            wrapMode: Text.WordWrap
        }

        // Ajuste fino del desfase de la letra (positivo = letra más tarde).
        // Sirve para intros instrumentales o versiones con duración distinta.
        Row {
            id: delayRow
            visible: root.syncedLines.length > 0
            anchors { left: parent.left; bottom: parent.bottom; margins: 10 }
            spacing: 2
            opacity: 0.85

            Rectangle {
                width: 24; height: 24; radius: 12
                color: Qt.rgba(1, 1, 1, 0.10)
                Text {
                    anchors.centerIn: parent
                    text: "−"
                    color: "#D9FFFFFF"
                    font.family: "Inter"
                    font.pixelSize: 15
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.nudgeLyricDelay(-1.0)
                }
            }

            Rectangle {
                width: delayTxt.implicitWidth + 14
                height: 24
                radius: 12
                color: Qt.rgba(1, 1, 1, 0.06)

                Text {
                    id: delayTxt
                    anchors.centerIn: parent
                    text: (root.lyricDelay > 0 ? "+" : "") + root.lyricDelay.toFixed(1) + " s"
                    color: "#B3FFFFFF"
                    font.family: "Inter"
                    font.pixelSize: 10
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: (wheel) => root.nudgeLyricDelay(wheel.angleDelta.y > 0 ? 0.5 : -0.5)
                }
            }

            Rectangle {
                width: 24; height: 24; radius: 12
                color: Qt.rgba(1, 1, 1, 0.10)
                Text {
                    anchors.centerIn: parent
                    text: "+"
                    color: "#D9FFFFFF"
                    font.family: "Inter"
                    font.pixelSize: 15
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.nudgeLyricDelay(1.0)
                }
            }

            Item { width: 6; height: 1 }

            // Alineación real con WhisperX
            Rectangle {
                width: alignLabel.implicitWidth + 16
                height: 24
                radius: 12
                color: root.alignRunning ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(1, 1, 1, 0.10)

                Text {
                    id: alignLabel
                    anchors.centerIn: parent
                    text: root.alignRunning ? "Alineando…" : "Alinear"
                    color: root.alignRunning ? "#80FFFFFF" : "#D9FFFFFF"
                    font.family: "Inter"
                    font.pixelSize: 10
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.alignRunning
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.startAlignment()
                }
            }
        }

        // Aviso: la letra es plana y los tiempos se repartieron por duración
        Text {
            visible: root.lyricsEstimated && !root.lyricsAligned && root.syncedLines.length > 0
            anchors { bottom: parent.bottom; right: parent.right; margins: 10 }
            text: "Sincronía aproximada"
            color: Theme.fgMute
            font.family: Theme.font
            font.pixelSize: 9
            opacity: 0.7
        }

        // Sello de letra alineada con la voz
        Text {
            visible: root.lyricsAligned && root.syncedLines.length > 0
            anchors { bottom: parent.bottom; right: parent.right; margins: 10 }
            text: "Alineada con la voz"
            color: Theme.fgMute
            font.family: Theme.font
            font.pixelSize: 9
            opacity: 0.7
        }

        // Botón para cerrar el karaoke y volver a la carátula
        Rectangle {
            width: 32
            height: 32
            radius: 9
            anchors { top: parent.top; right: parent.right; margins: 10 }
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
