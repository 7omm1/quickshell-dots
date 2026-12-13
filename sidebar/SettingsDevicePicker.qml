import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../services"

ColumnLayout {
    id: picker
    property string label
    property string fallbackName
    property var devices
    property var currentDevice
    signal deviceSelected(var node)
    Layout.fillWidth: true
    spacing: 5

    SettingsCaption {
        text: picker.label
    }
    Controls.ComboBox {
        Layout.fillWidth: true
        Accessible.name: picker.label
        model: picker.devices.map(node => Audio.displayName(node))
        currentIndex: picker.devices.indexOf(picker.currentDevice)
        displayText: currentIndex >= 0 ? currentText : picker.fallbackName
        enabled: count > 0
        palette.button: Theme.bgCard
        palette.buttonText: Theme.fg
        onActivated: index => picker.deviceSelected(picker.devices[index])
    }
}
