pragma Singleton
import Quickshell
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

    // Mantiene vivos los objetos de los nodos por defecto para que sus
    // propiedades (volumen/mute) lleguen de forma reactiva.
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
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

    // ── Listas de dispositivos ──────────────────────────────────────
    // Se filtran los monitores y los streams de aplicaciones: solo
    // interesan los dispositivos físicos/lógicos de audio.
    readonly property var outputs: {
        const nodes = Pipewire.nodes.values
        const list = []
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i]
            if (!n || n.isStream) continue
            const cls = String((n.properties || {})["media.class"] || "")
            if (cls === "Audio/Sink") list.push(n)
        }
        return list
    }

    readonly property var inputs: {
        const nodes = Pipewire.nodes.values
        const list = []
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i]
            if (!n || n.isStream) continue
            const cls = String((n.properties || {})["media.class"] || "")
            const name = String(n.name || "")
            if (cls === "Audio/Source" && !name.endsWith(".monitor")) list.push(n)
        }
        return list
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
                || desc.indexOf("auricular") !== -1)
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

    function setDefaultInput(node) {
        if (!node) return
        Pipewire.preferredDefaultAudioSource = node
    }
}
