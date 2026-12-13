import QtQuick
import QtQuick.Controls as Controls
import "../services"

Controls.TextField {
    id: field
    implicitHeight: 46
    padding: 13
    hoverEnabled: true
    selectByMouse: true
    color: Theme.fg
    selectionColor: Theme.accentMedium
    selectedTextColor: Theme.fg
    font.family: Theme.font
    font.pixelSize: 14

    background: Rectangle {
        radius: Theme.radiusMd
        color: field.hovered || field.activeFocus ? Theme.tintHover : Theme.bgInput
        border.color: field.activeFocus ? Theme.accent : field.hovered ? Theme.borderFocus : Theme.borderCard
        Behavior on color {
            ColorAnimation {
                duration: 140
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: 140
            }
        }
    }
}
