import QtQuick
import QtQuick.Layouts
import "../services"

RowLayout {
    id: root
    spacing: 10

    // Brightness icon — changes based on level
    Rectangle {
        width: 28; height: 28; radius: 8
        color: briMa.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
        Text {
            anchors.centerIn: parent
            text: System.brightness < 0.3 ? "󰃞" : (System.brightness < 0.7 ? "󰃟" : "󰃠")
            color: Theme.gold
            font.family: Theme.font
            font.pixelSize: 16
        }
        MouseArea {
            id: briMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: System.setBrightness(System.brightness > 0.5 ? 0.1 : 1.0)
        }
    }

    // Slider track
    Item {
        Layout.fillWidth: true
        implicitHeight: 22

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: 6; radius: 3
            color: Qt.rgba(1, 1, 1, 0.10)

            Rectangle {
                width: parent.width * System.brightness
                height: parent.height; radius: 3
                color: Theme.gold
                Behavior on width { NumberAnimation { duration: 90 } }
            }
        }

        // Thumb
        Rectangle {
            x: Math.max(0, Math.min(System.brightness * parent.width - 8, parent.width - 16))
            anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16; radius: 8
            color: Theme.fg
            Behavior on x { NumberAnimation { duration: 90 } }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onPositionChanged: (m) => { if (pressed) System.setBrightness(m.x / parent.width) }
            onClicked: (m) => System.setBrightness(m.x / parent.width)
        }
    }

    // Percentage label
    Text {
        text: Math.round(System.brightness * 100) + "%"
        color: Theme.fgDim
        font.family: Theme.font
        font.pixelSize: Theme.fontSm
        font.bold: true
        Layout.preferredWidth: 38
        horizontalAlignment: Text.AlignRight
    }
}
