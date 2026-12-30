import QtQuick
import QtQuick.Layouts
import "../services"

// Fila de control de volumen usada por el módulo de audio: botón de mute,
// barra deslizante y porcentaje.
Item {
    id: root

    property real value: 0
    property bool muted: false
    property color accent: Theme.foam
    property string icon: "󰕾"

    signal moved(real value)
    signal mutePressed()

    readonly property real clampedValue: Math.max(0, Math.min(1, value))

    implicitHeight: 28

    RowLayout {
        anchors.fill: parent
        spacing: 8

        Rectangle {
            id: muteBtn
            property real jellyX: 1
            property real jellyY: 1
            width: 28; height: 28; radius: Theme.radiusSm
            color: muteMa.containsMouse ? Theme.bgCardHover : "transparent"
            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            transform: Scale {
                origin.x: muteBtn.width / 2
                origin.y: muteBtn.height / 2
                xScale: muteBtn.jellyX
                yScale: muteBtn.jellyY
            }

            Text {
                anchors.centerIn: parent
                text: root.muted ? "󰝟" : root.icon
                color: root.muted ? Theme.rose : (muteMa.containsMouse ? Theme.accent : Theme.fgMute)
                font.family: Theme.font
                font.pixelSize: 15
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
            }

            GummyMouseArea {
                id: muteMa
                anchors.fill: parent
                onClicked: root.mutePressed()
            }
        }

        Item {
            Layout.fillWidth: true
            implicitHeight: 22

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 6; radius: 3
                color: Theme.track
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * (root.muted ? 0 : root.clampedValue)
                height: 6; radius: 3
                color: root.muted ? Theme.rose : root.accent
                Behavior on width { NumberAnimation { duration: 80 } }
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
            }

            Rectangle {
                x: Math.max(0, Math.min((root.muted ? 0 : root.clampedValue) * parent.width - 8,
                                       parent.width - 16))
                anchors.verticalCenter: parent.verticalCenter
                width: 16; height: 16; radius: 8
                color: Theme.fg
                Behavior on x { NumberAnimation { duration: 80 } }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                // Evita que el Flickable del panel robe el gesto al arrastrar
                // el slider (el de las apps vive dentro de una lista con scroll).
                preventStealing: true
                onPressed: (m) => root.moved(m.x / width)
                onPositionChanged: (m) => { if (pressed) root.moved(m.x / width) }
                onClicked: (m) => root.moved(m.x / width)
            }
        }

        Text {
            text: root.muted ? "Mute" : Math.round(root.clampedValue * 100) + "%"
            color: Theme.fgDim
            font.family: Theme.font
            font.pixelSize: Theme.fontSm
            font.bold: true
            Layout.preferredWidth: 40
            horizontalAlignment: Text.AlignRight
        }
    }
}
