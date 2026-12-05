import QtQuick
import QtQuick.Layouts
import "../services"

// Fila del mezclador por aplicación: icono + nombre de la app y la misma
// barra de volumen del panel de audio, con mute al pulsar el icono.
Item {
    id: root

    property var stream: null

    readonly property var node: root.stream ? root.stream.node : null
    readonly property var player: root.stream ? root.stream.player : null
    readonly property bool usesPlayer: player !== null && player.volumeSupported

    // Si hay reproductor MPRIS (Firefox, VLC, etc.) se muestra su volumen, que
    // es el mismo que el control interno de la app (YouTube, Spotify...). Si
    // no, se usa el volumen del stream de PipeWire.
    readonly property real streamVolume: usesPlayer
        ? Math.max(0, Math.min(1, player.volume))
        : (node && node.audio ? node.audio.volume : 0)
    readonly property bool streamMuted: usesPlayer
        ? player.volume <= 0.001
        : (node && node.audio ? node.audio.muted : false)

    implicitHeight: col.implicitHeight

    ColumnLayout {
        id: col
        anchors.fill: parent
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            spacing: 7

            Text {
                text: root.stream ? root.stream.icon : "󰝚"
                color: root.streamMuted ? Theme.rose : Theme.accent
                font.family: Theme.font
                font.pixelSize: 13
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
            }

            Text {
                Layout.fillWidth: true
                text: root.stream ? root.stream.name : ""
                color: root.streamMuted ? Theme.fgMute : Theme.fgDim
                font.family: Theme.font
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            Text {
                visible: root.stream && root.stream.media !== ""
                Layout.maximumWidth: 90
                text: root.stream ? root.stream.media : ""
                color: Theme.fgSubtle
                font.family: Theme.font
                font.pixelSize: 9
                elide: Text.ElideRight
            }
        }

        AudioSlider {
            Layout.fillWidth: true
            value: root.streamVolume
            muted: root.streamMuted
            accent: Theme.foam
            icon: "󰕾"
            onMoved: (v) => Audio.setStreamVolume(root.stream, v)
            onMutePressed: Audio.toggleStreamMute(root.stream)
        }
    }
}
