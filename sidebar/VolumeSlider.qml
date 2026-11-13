import QtQuick
import QtQuick.Layouts
import "../services"

RowLayout {
    id: root
    spacing: 10

    Rectangle {
        width: 28; height: 28; radius: 8
        color: muteMa.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
        Text {
            anchors.centerIn: parent
            text: System.muted || System.volume <= 0 ? "󰖁" : (System.volume < 0.35 ? "󰕿" : (System.volume < 0.70 ? "󰖀" : "󰕾"))
            color: System.muted ? Theme.rose : Theme.foam
            font.family: Theme.font
            font.pixelSize: 16
        }
        MouseArea {
            id: muteMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: System.toggleMute()
        }
    }

    Item {
        Layout.fillWidth: true
        implicitHeight: 22

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: 6; radius: 3
            color: Qt.rgba(1, 1, 1, 0.10)

            Rectangle {
                width: parent.width * (System.muted ? 0 : System.volume)
                height: parent.height; radius: 3
                color: System.muted ? Theme.rose : Theme.foam
                Behavior on width { NumberAnimation { duration: 90 } }
            }
        }

        Rectangle {
            x: Math.max(0, Math.min((System.muted ? 0 : System.volume) * parent.width - 8, parent.width - 16))
            anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16; radius: 8
            color: Theme.fg
            Behavior on x { NumberAnimation { duration: 90 } }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onPositionChanged: (m) => { if (pressed) System.setVolume(m.x / parent.width) }
            onClicked: (m) => System.setVolume(m.x / parent.width)
        }
    }

    Text {
        text: System.muted ? "Mute" : Math.round(System.volume * 100) + "%"
        color: Theme.fgDim
        font.family: Theme.font
        font.pixelSize: 11
        font.bold: true
        Layout.preferredWidth: 38
        horizontalAlignment: Text.AlignRight
    }
}
