import QtQuick
import QtQuick.Layouts
import "../services"

Rectangle {
    id: meter
    property string icon
    property string label
    property string detail
    property int usage
    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.preferredWidth: 1
    implicitHeight: 110
    radius: Theme.radiusLg
    color: Theme.bgSurface
    border.color: Theme.borderCard

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 5

        RowLayout {
            Layout.fillWidth: true
            SettingsInfoLabel {
                text: meter.icon
                font.pixelSize: 18
            }
            SettingsInfoLabel {
                Layout.fillWidth: true
                text: meter.label
                color: Theme.fgDim
            }
        }
        SettingsInfoLabel {
            text: meter.usage < 0 ? "—" : meter.usage + "%"
            font.pixelSize: 21
            font.bold: true
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 5
            radius: 3
            color: Theme.track
            Rectangle {
                height: parent.height
                width: parent.width * Math.max(0, Math.min(100, meter.usage)) / 100
                radius: parent.radius
                color: Theme.accent
                Behavior on width {
                    NumberAnimation {
                        duration: 360
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
        SettingsInfoLabel {
            Layout.fillWidth: true
            text: meter.detail
            color: Theme.fgDim
            font.pixelSize: 10
        }
    }
}
