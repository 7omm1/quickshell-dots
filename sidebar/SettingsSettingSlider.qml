import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../services"

ColumnLayout {
    id: setting
    property string label
    property real level
    signal changed(real level)
    Layout.fillWidth: true

    Text {
        text: setting.label + " · " + Math.round(setting.level * 100) + "%"
        color: Theme.fg
        font.family: Theme.font
    }
    Controls.Slider {
        Layout.fillWidth: true
        palette.highlight: Theme.accent
        palette.windowText: Theme.fg
        value: setting.level
        Accessible.name: setting.label
        onMoved: setting.changed(value)
    }
}
