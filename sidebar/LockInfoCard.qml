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
    property real cardRadius: progress >= 0 ? 18 : height / 2

    implicitHeight: 64
    radius: cardRadius
    gradient: Gradient {
        GradientStop { position: 0; color: "#252c41" }
        GradientStop { position: 1; color: "#191d2c" }
    }
    border.color: "#3a4259"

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
                border.color: "#c9b5ff"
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
                color: "#302640"

                Text {
                    anchors.centerIn: parent
                    text: capsule.icon
                    color: "#c9b5ff"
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
                color: "#c1b8cb"
                font.family: Theme.font
                font.pixelSize: 10
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: capsule.value
                color: "#f4edf9"
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: capsule.sub
                color: "#c1b8cb"
                font.family: Theme.font
                font.pixelSize: 9
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 3
                radius: 1.5
                color: "#443953"
                visible: capsule.progress >= 0

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, capsule.progress))
                    height: parent.height
                    radius: 1.5
                    color: "#91e1d6"
                    Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
}
