import QtQuick
import QtQuick.Controls.Basic

Button {
    id: control

    property bool primary: false
    property string symbol: ""
    implicitHeight: 42
    padding: 10
    icon.source: symbol ? "icons/" + symbol + ".svg" : ""
    icon.width: 17
    icon.height: 17
    icon.color: primary ? "#20112e" : "#e8d6ff"
    display: text ? AbstractButton.TextBesideIcon : AbstractButton.IconOnly
    palette.buttonText: primary ? "#20112e" : "#f6eeff"
    font.weight: primary ? Font.DemiBold : Font.Normal

    background: Rectangle {
        radius: 11
        color: control.primary ? (control.down ? "#ae81e0" : control.hovered ? "#e0c6ff" : "#caa4ff")
                               : (control.hovered || control.activeFocus ? "#49345f" : "#e021162f")
        border.color: control.activeFocus ? "#e4caff" : "#66547c"
        opacity: control.enabled ? 1 : 0.55
        Behavior on color { ColorAnimation { duration: 150 } }
    }
}
