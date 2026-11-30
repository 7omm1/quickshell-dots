import QtQuick
import QtQuick.Layouts
import "../services"

// Fila del mezclador por aplicación: icono + nombre de la app y la misma
// barra de volumen del panel de audio, con mute al pulsar el icono.
Item {
    id: root

    property var stream: null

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
                color: root.stream && root.stream.muted ? Theme.rose : Theme.accent
                font.family: Theme.font
                font.pixelSize: 13
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
            }

            Text {
                Layout.fillWidth: true
                text: root.stream ? root.stream.name : ""
                color: root.stream && root.stream.muted ? Theme.fgMute : Theme.fgDim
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
            value: root.stream ? root.stream.volume : 0
            muted: root.stream ? root.stream.muted : false
            accent: Theme.foam
            icon: "󰕾"
            onMoved: (v) => { if (root.stream) Audio.setStreamVolume(root.stream.index, v) }
            onMutePressed: { if (root.stream) Audio.toggleStreamMute(root.stream.index) }
        }
    }
}
