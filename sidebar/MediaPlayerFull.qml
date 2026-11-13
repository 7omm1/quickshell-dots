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
    property string lyricKey:         ""   // clave de la búsqueda en curso (descarta respuestas viejas)
    property int    lyricGen:         0    // generación: cada nueva búsqueda invalida las anteriores
    property int    lyricPending:     0    // peticiones HTTP activas
    property bool   lyricsDone:       false
    property bool   gotLyricsResponse: false
    property string plainFallback:    ""
    property bool   lyricsEstimated:  false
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
            return
        }
        let idx = -1
        for (let i = 0; i < root.syncedLines.length; i++) {
            if (root.position + 0.25 >= root.syncedLines[i].time) idx = i
            else break
        }
        if (idx !== root.currentLineIndex) {
            root.currentLineIndex = idx
            root.scrollToLine(idx)
            recenterTimer.restart()
        }
    }

    // Centra la línea actual animando el scroll (estilo Apple Music)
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
            const target = Math.max(0, Math.min(maxY, item.y - (karaokeList.height - item.height) / 2))
            lyricsScrollAnim.stop()
            lyricsScrollAnim.to = target
            lyricsScrollAnim.start()
        })
    }

    NumberAnimation {
        id: lyricsScrollAnim
        target: karaokeList
        property: "contentY"
        duration: 420
        easing.type: Easing.OutCubic
    }

    // Re-centra la línea actual cuando termina de crecer (el alto cambia durante la animación)
    Timer {
        id: recenterTimer
        interval: 300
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

    function parseLrc(lrcText) {
        const lines = lrcText.split(/\r?\n/)
        let parsed = []
        const timeRe = /\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]/g
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i]
            const times = []
            let m
            timeRe.lastIndex = 0
            while ((m = timeRe.exec(line)) !== null) {
                const min = parseInt(m[1]) || 0
                const sec = parseInt(m[2]) || 0
                const ms  = m[3] ? parseFloat("0." + m[3]) : 0
                times.push(min * 60 + sec + ms)
            }
            // Quita timestamps [..] y marcas de palabra <..> que a veces vienen en el LRC
            const txt = line.replace(/\[[^\]]*\]/g, "").replace(/<[^>]*>/g, "").trim()
            if (txt === "" || times.length === 0) continue
            // Descarta créditos que algunos proveedores meten como si fueran letra
            if (/^[℗©]/.test(txt)) continue
            if (/^(lyrics|composed|produced|arranged|written|mixed|mastered|recorded|performed|vocals|music|words|op|sp)\s*(by)?\s*[:：]/i.test(txt)) continue
            if (/^(作词|作曲|编曲|制作人|混音|母带|和声|录音|监制|出品|发行)\s*[:：]/.test(txt)) continue
            for (let j = 0; j < times.length; j++)
                parsed.push({ time: times[j], text: txt })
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

        const total = duration > 0 ? duration : lines.length * 3.2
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
        root.currentLineIndex = -1
        root.isLoadingLrc     = true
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
        let best = cands[0], bestScore = 1e9
        for (let i = 0; i < cands.length; i++) {
            const d = cands[i].duration || 0
            const score = (dur > 0 && d > 0) ? Math.abs(d - dur) : 0
            if (score < bestScore) { bestScore = score; best = cands[i] }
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

    function acceptSynced(parsed, prio) {
        if (parsed.length === 0 || root.lyricsDone) return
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
            // La búsqueda da el songmid; con él se pide el LRC en un slot libre
            let mid = ""
            try {
                const list = data && data.data && data.data.song && data.data.song.list
                if (list && list.length > 0) mid = list[0].songmid || ""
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

    ColumnLayout {
        id: body
        anchors { left: parent.left; right: parent.right }
        spacing: 14
        // Cuando el karaoke está abierto, este contenido se reemplaza por completo
        opacity: root.showLyrics ? 0.0 : 1.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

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
                    color: "black"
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
                    color: artImg.status !== Image.Ready ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
                    border.color: Theme.borderCard
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰝚"
                        color: Qt.rgba(1, 1, 1, 0.18)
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
                        color: Qt.rgba(1, 1, 1, 0.08)
                        border.width: 1
                        border.color: progressMa.containsMouse ? Theme.borderFocus : Theme.borderCard
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        Rectangle {
                            id: progressFill
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.margins: progressBg.border.width
                            width: (parent.width - 2 * progressBg.border.width) * Math.max(0, Math.min(1, root.length > 0 ? (root.position / root.length) : 0))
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
                            if (root.player && root.player.canSeek && root.length > 0)
                                root.player.position = (mouse.x / width) * root.length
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
                    color: root.showLyrics ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.05)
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
        color: Theme.bgCard
        radius: Theme.radiusMd
        clip: true

        ListView {
            id: karaokeList
            visible: root.syncedLines.length > 0
            anchors { fill: parent; topMargin: 44; leftMargin: 12; rightMargin: 12; bottomMargin: 12 }
            model: root.syncedLines
            spacing: 10
            clip: true
            onCountChanged: root.scrollToLine(root.currentLineIndex)
            onMovementStarted: lyricsScrollAnim.stop()

            delegate: Item {
                required property var modelData
                required property int index
                readonly property bool isCurrent: index === root.currentLineIndex
                readonly property bool isPast:    index < root.currentLineIndex
                readonly property bool isLong:    modelData.text.length > 64

                width: karaokeList.width
                height: lineTxt.implicitHeight + 16

                // El alto cambia suave cuando la línea crece (párrafos re-wrapeados)
                Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                // Las frases de arriba y abajo se ven desenfocadas
                layer.enabled: !isCurrent
                layer.effect: GaussianBlur {
                    radius: 5
                    samples: 11
                    transparentBorder: true
                }

                Text {
                    id: lineTxt
                    width: parent.width
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.text
                    font.family: Theme.font
                    // Párrafos largos crecen menos para que el re-wrapeo no sea tan brusco
                    font.pixelSize: parent.isCurrent ? (parent.isLong ? 18 : 24) : 12
                    font.bold: parent.isCurrent
                    color: parent.isCurrent ? "#ffffff" : (parent.isPast ? Theme.fgSubtle : Theme.fgMute)
                    opacity: parent.isCurrent ? 1.0 : (parent.isPast ? 0.38 : 0.58)
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    Behavior on color { ColorAnimation { duration: 220 } }
                    Behavior on font.pixelSize { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                    scale: parent.isCurrent ? 1.05 : 1.0
                    Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
                    Behavior on opacity { NumberAnimation { duration: 220 } }

                    // Resplandor blanco tipo neón en la frase que se canta
                    layer.enabled: isCurrent
                    layer.effect: Glow {
                        color: "#ffffff"
                        radius: 10
                        samples: 21
                        spread: 0.15
                        transparentBorder: true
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

        Flickable {
            visible: root.syncedLines.length === 0
            anchors { fill: parent; topMargin: 44; leftMargin: 14; rightMargin: 14; bottomMargin: 14 }
            contentHeight: fallbackTxt.contentHeight
            clip: true

            Text {
                id: fallbackTxt
                width: parent.width
                text: root.plainLyrics !== "" ? root.plainLyrics : "Reproduce una canción para cargar el Karaoke..."
                color: Theme.fgDim
                font.family: Theme.font
                font.pixelSize: 12
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                lineHeight: 1.5
            }
        }

        // Aviso: la letra es plana y los tiempos se repartieron por duración
        Text {
            visible: root.lyricsEstimated && root.syncedLines.length > 0
            anchors { bottom: parent.bottom; right: parent.right; margins: 10 }
            text: "Sincronía aproximada"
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
            color: Qt.rgba(1, 1, 1, 0.18)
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
