import QtQuick
import QtQuick.Layouts
import "../services"

Rectangle {
    id: capsule

    required property string icon
    required property string label
    required property string value
    property string sub: ""
    property real progress: -1
    property bool pulse: false

    implicitHeight: 64
    radius: height / 2
    color: Qt.alpha(Theme.primary, 0.82)
    border.color: Theme.borderCard

    RowLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        Item {
            Layout.preferredWidth: 34
            Layout.preferredHeight: 34
            visible: capsule.width >= 125

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.color: Theme.accent
                visible: capsule.pulse
                opacity: 0

                ParallelAnimation {
                    running: capsule.pulse
                    loops: Animation.Infinite
                    NumberAnimation { target: halo; property: "scale"; from: 0.85; to: 1.32; duration: 1450; easing.type: Easing.OutCubic }
                    NumberAnimation { target: halo; property: "opacity"; from: 0.65; to: 0; duration: 1450 }
                }
                id: halo
            }

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Theme.accentSoft

                Text {
                    anchors.centerIn: parent
                    text: capsule.icon
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 17
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: capsule.label
                color: Theme.fgDim
                font.family: Theme.font
                font.pixelSize: 10
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: capsule.value
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: capsule.sub
                color: Theme.fgDim
                font.family: Theme.font
                font.pixelSize: 9
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 3
                radius: 1.5
                color: Theme.track
                visible: capsule.progress >= 0

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, capsule.progress))
                    height: parent.height
                    radius: 1.5
                    color: Theme.accent
                    Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
}
