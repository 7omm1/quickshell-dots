pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick

// Servicio de audio sobre PipeWire.
//
// Expone la salida y la entrada por defecto, sus niveles de volumen, la lista
// de dispositivos disponibles (se actualiza sola al conectar/desconectar
// auriculares, micrófonos, HDMI, Bluetooth, etc.) y funciones para cambiar
// el dispositivo por defecto.
Singleton {
    id: root

    // Mantiene enlazados todos los nodos: sin esto PipeWire puede entregar
    // objetos con `properties` vacías y los filtros por `media.class` se
    // evalúan antes de tiempo (desaparecerían salidas como los parlantes).
    readonly property var trackedNodes: Pipewire.nodes.values

    PwObjectTracker {
        objects: root.trackedNodes
    }

    readonly property var output: Pipewire.defaultAudioSink
    readonly property var input: Pipewire.defaultAudioSource

    readonly property bool hasOutput: output !== null
    readonly property bool hasInput: input !== null

    readonly property real outputVolume: output && output.audio ? output.audio.volume : 0
    readonly property bool outputMuted: output && output.audio ? output.audio.muted : false
    readonly property real inputVolume: input && input.audio ? input.audio.volume : 0
    readonly property bool inputMuted: input && input.audio ? input.audio.muted : false

    readonly property string outputName: root.output ? root.displayName(root.output) : "Sin salida"
    readonly property string inputName: root.input ? root.displayName(root.input) : "Sin entrada"

    // ── Disponibilidad real de los dispositivos ─────────────────────
    // PipeWire crea igualmente los sinks de salidas que existen a nivel de
    // hardware pero no están conectadas (por ejemplo los tres HDMI de una
    // laptop sin monitor enchufado). El nodo no basta para saber si el puerto
    // está disponible; `pactl` sí lo indica en `ports[].availability`, así que
    // se usa para ocultar esas salidas fantasma del panel.
    property var deviceAvailability: ({})

    function parseDeviceAvailability(text) {
        let arr = []
        try { arr = JSON.parse(String(text || "[]")) } catch (e) { arr = [] }
        if (!Array.isArray(arr)) arr = []

        const map = Object.assign({}, root.deviceAvailability)
        for (let i = 0; i < arr.length; i++) {
            const d = arr[i]
            if (!d || !d.name) continue
            const ports = d.ports || {}
            const portNames = Object.keys(ports)
            const active = String(d.active_port || "")
            let available = true

            if (active !== "" && ports[active])
                available = String(ports[active].availability || "") !== "not available"
            else if (portNames.length > 0)
                available = portNames.some(function (p) {
                    return String((ports[p] || {}).availability || "") !== "not available"
                })

            map[String(d.name)] = available
        }
        root.deviceAvailability = map
    }

    function isDeviceAvailable(node) {
        if (!node) return false
        const name = String(node.name || "")
        const map = root.deviceAvailability
        if (name === "" || !map.hasOwnProperty(name)) return true
        return map[name] === true
    }

    // ── Listas de dispositivos ──────────────────────────────────────
    // Se filtran los monitores, los streams de aplicaciones y las salidas
    // cuyo puerto físico no está conectado en este equipo.
    readonly property var outputs: {
        const nodes = Pipewire.nodes.values
        const list = []
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i]
            if (!n || !n.ready || n.isStream) continue
            const cls = String((n.properties || {})["media.class"] || "")
            if (cls === "Audio/Sink" && root.isDeviceAvailable(n)) list.push(n)
        }
        return list
    }

    readonly property var inputs: {
        const nodes = Pipewire.nodes.values
        const list = []
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i]
            if (!n || !n.ready || n.isStream) continue
            const cls = String((n.properties || {})["media.class"] || "")
            const name = String(n.name || "")
            if (cls === "Audio/Source" && !name.endsWith(".monitor")
                    && root.isDeviceAvailable(n)) list.push(n)
        }
        return list
    }

    // ── Perfiles de tarjeta (UCM) ─────────────────────────────────────
    // En varias laptops (Intel SOF/SoundWire) los parlantes y los audífonos
    // viven en perfiles excluyentes de la tarjeta: al enchufar audífonos el
    // nodo de Speaker desaparece de PipeWire y no queda forma de volver a los
    // parlantes sin cambiar el perfil. Se escanea `pactl -f json list cards`
    // para exponer esas salidas como pseudo-dispositivos en el panel.
    property var cardData: []

    // Tras cambiar de perfil, el nuevo sink puede tardar en aparecer; si el
    // nombre coincide con este token se selecciona como salida por defecto.
    property string pendingDefaultToken: ""

    // Snapshot reactivo de los nodos: cada cambio (enchufar/desenchufar) re
    // lanza el escaneo de tarjetas, sinks y sources, con un pequeño debounce.
    readonly property var _nodeValues: Pipewire.nodes.values

    Timer {
        id: rescanDebounce
        interval: 300
        onTriggered: root.rescanDevices()
    }

    on_NodeValuesChanged: rescanDebounce.restart()

    function rescanDevices() {
        cardScan.running = true
        sinkScan.running = true
        sourceScan.running = true
    }

    Process {
        id: cardScan
        command: ["sh", "-c", "LC_ALL=C pactl -f json list cards"]
        // OJO: streamFinished() no pasa argumentos; el texto se lee con .text
        stdout: StdioCollector {
            onStreamFinished: root.parseCards(text)
        }
    }

    // Disponibilidad de los puertos de cada sink/source. Se consulta aparte
    // de PipeWire porque los nodos no exponen el estado del jack/HDMI.
    Process {
        id: sinkScan
        command: ["sh", "-c", "LC_ALL=C pactl -f json list sinks"]
        stdout: StdioCollector {
            onStreamFinished: root.parseDeviceAvailability(text)
        }
    }

    Process {
        id: sourceScan
        command: ["sh", "-c", "LC_ALL=C pactl -f json list sources"]
        stdout: StdioCollector {
            onStreamFinished: root.parseDeviceAvailability(text)
        }
    }

    Component.onCompleted: {
        rescanDevices()
        disableAutoMute()
    }

    function parseCards(text) {
        let arr = []
        try { arr = JSON.parse(String(text || "[]")) } catch (e) { arr = [] }
        if (!Array.isArray(arr)) arr = []

        const cards = []
        for (let i = 0; i < arr.length; i++) {
            const c = arr[i]
            if (!c) continue
            const profiles = {}
            const raw = c.profiles || {}
            for (const name in raw) {
                const p = raw[name] || {}
                const sinks = parseInt(p.sinks || 0)
                if (sinks <= 0) continue
                profiles[name] = {
                    name: name,
                    sinks: sinks,
                    available: p.available === true
                }
            }
            cards.push({
                name: String(c.name || ""),
                active: String(c.active_profile || ""),
                profiles: profiles
            })
        }
        root.cardData = cards
    }

    // Salidas que existen en otro perfil de la tarjeta y que no están
    // expuestas ahora como sinks (el clásico Speaker ↔ Headphones de UCM).
    readonly property var profileEntries: {
        const list = []
        const sinkNames = []
        for (let i = 0; i < outputs.length; i++) {
            const n = outputs[i]
            sinkNames.push(String(n.description || n.nickname || n.name || "").toLowerCase())
        }
        for (let c = 0; c < cardData.length; c++) {
            const card = cardData[c]
            // card.profiles es un objeto { nombre: { name, sinks, available } }
            for (const profName in card.profiles) {
                const prof = card.profiles[profName]
                if (!prof || profName === card.active) continue
                // Un perfil no disponible significa que su conector no está
                // conectado (jack vacío, HDMI sin monitor, etc.): no debe
                // aparecer como si fuera un dispositivo presente.
                if (!prof.available) continue
                if (profName.toLowerCase().indexOf("pro-audio") !== -1) continue
                const m = profName.match(/\(([^)]*)\)/)
                if (!m) continue
                // Solo dispositivos de salida reales (no HDMI, que siempre
                // existe como sink cuando está disponible, ni micrófonos).
                const tokens = m[1].split(",").map(t => t.trim()).filter(t =>
                    t.length > 0 && t.indexOf("Mic") !== 0 && t.indexOf("HDMI") !== 0
                    && t.indexOf("DisplayPort") !== 0)
                for (let t = 0; t < tokens.length; t++) {
                    const tok = tokens[t].toLowerCase()
                    const exists = sinkNames.some(n => n.indexOf(tok) !== -1)
                    if (!exists) {
                        list.push({ card: card.name, profile: profName,
                                    label: root.friendlyName(tokens[t]),
                                    token: tokens[t] })
                        break // una sola entrada por perfil
                    }
                }
            }
        }
        return list
    }

    function friendlyName(token) {
        const t = token.toLowerCase()
        if (t.indexOf("speaker") !== -1) return "Altavoces de la laptop"
        if (t.indexOf("headphone") !== -1 || t.indexOf("headset") !== -1) return "Audífonos"
        return token
    }

    function setCardProfile(entry) {
        if (!entry || !entry.card || !entry.profile) return
        // Token crudo (Speaker/Headphones) para reconocer el sink nuevo,
        // la descripción del nodo viene en inglés.
        pendingDefaultToken = entry.token || ""
        Quickshell.execDetached(["pactl", "set-card-profile", entry.card, entry.profile])
        disableAutoMute()
    }

    // Algunos codecs HDA (ej. Realtek ALC256) silencian los parlantes
    // automáticamente al insertar el jack de audífonos ("Auto-Mute Mode").
    // Eso impide alternar parlantes/audífonos desde el panel sin
    // desenchufar nada: se desactiva en todas las tarjetas.
    function disableAutoMute() {
        Quickshell.execDetached(["sh", "-c",
            "AM=$(command -v amixer || find /nix/store -maxdepth 3 -path '*alsa-utils*/bin/amixer' 2>/dev/null | head -1); "
            + "[ -n \"$AM\" ] || exit 0; "
            + "for c in /proc/asound/card[0-9]*; do \"$AM\" -c \"${c##*/card}\" sset 'Auto-Mute Mode' Disabled >/dev/null 2>&1; done"])
    }

    // ── Utilidades de presentación ──────────────────────────────────
    function displayName(node) {
        if (!node) return "Dispositivo"
        return node.description || node.nickname || node.name || "Dispositivo"
    }

    function iconFor(node) {
        if (!node) return "󰕾"
        const icon = String((node.properties || {})["device.icon-name"] || "")
        const desc = String(node.description || node.nickname || node.name || "").toLowerCase()

        if (icon.indexOf("headphone") !== -1 || icon.indexOf("headset") !== -1
                || desc.indexOf("headphone") !== -1 || desc.indexOf("headset") !== -1
                || desc.indexOf("auricular") !== -1
                || desc.indexOf("audifono") !== -1 || desc.indexOf("audífono") !== -1)
            return "󰋋"
        if (icon.indexOf("microphone") !== -1 || desc.indexOf("micro") !== -1)
            return "󰍬"
        if (desc.indexOf("hdmi") !== -1 || desc.indexOf("displayport") !== -1
                || desc.indexOf("television") !== -1 || desc.indexOf("televisor") !== -1)
            return "󰍹"
        if (icon.indexOf("bluetooth") !== -1 || desc.indexOf("bluetooth") !== -1
                || desc.indexOf("buds") !== -1 || desc.indexOf("airpods") !== -1)
            return "󰂯"
        return node.isSink ? "󰓃" : "󰍬"
    }

    function volumeIcon(volume, muted) {
        if (muted || volume <= 0.001) return "󰝟"
        if (volume < 0.35) return "󰕿"
        if (volume < 0.70) return "󰖀"
        return "󰕾"
    }

    function microphoneIcon(muted) {
        return muted ? "󰍭" : "󰍬"
    }

    function isDefaultOutput(node) {
        return node !== null && root.output !== null && node.id === root.output.id
    }

    function isDefaultInput(node) {
        return node !== null && root.input !== null && node.id === root.input.id
    }

    // ── Acciones de salida ──────────────────────────────────────────
    function setOutputVolume(value) {
        if (!root.output || !root.output.audio) return
        root.output.audio.volume = Math.max(0, Math.min(1, value))
    }

    function changeOutputVolume(delta) {
        setOutputVolume(root.outputVolume + delta)
    }

    function setOutputMuted(muted) {
        if (!root.output || !root.output.audio) return
        root.output.audio.muted = muted
    }

    function toggleOutputMute() {
        setOutputMuted(!root.outputMuted)
    }

    // ── Acciones de entrada ─────────────────────────────────────────
    function setInputVolume(value) {
        if (!root.input || !root.input.audio) return
        root.input.audio.volume = Math.max(0, Math.min(1, value))
    }

    function changeInputVolume(delta) {
        setInputVolume(root.inputVolume + delta)
    }

    function setInputMuted(muted) {
        if (!root.input || !root.input.audio) return
        root.input.audio.muted = muted
    }

    function toggleInputMute() {
        setInputMuted(!root.inputMuted)
    }

    // ── Selección de dispositivo por defecto ────────────────────────
    function setDefaultOutput(node) {
        if (!node) return
        Pipewire.preferredDefaultAudioSink = node
    }

    // Tras un cambio de perfil (ej. audífonos → parlantes) el sink nuevo
    // aparece poco después; se selecciona como salida por defecto apenas se
    // ve, para que el audio migre sin tocar nada más.
    onOutputsChanged: {
        if (pendingDefaultToken === "") return
        const tok = pendingDefaultToken.toLowerCase()
        for (let i = 0; i < outputs.length; i++) {
            const n = outputs[i]
            const d = String(n.description || n.nickname || n.name || "").toLowerCase()
            if (d.indexOf(tok) !== -1) {
                pendingDefaultToken = ""
                setDefaultOutput(n)
                // El cambio de perfil de UCM puede restaurar el auto-mute
                // del codec; re-aplicar cuando el sink nuevo ya está vivo.
                disableAutoMute()
                return
            }
        }
    }

    function setDefaultInput(node) {
        if (!node) return
        Pipewire.preferredDefaultAudioSource = node
    }
}
