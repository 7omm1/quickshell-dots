import QtQuick
import QtQuick.Layouts
import "../services"

// Botón que despliega su contenido al pasar el mouse (y opcionalmente queda
// fijado al hacer clic), igual que el selector de grabación.
ColumnLayout {
    id: root
    property string icon: ""
    property string label: ""
    property color ink: Theme.foam
    property bool pinned: false
    property bool pinOnClick: true
    property bool menuEnabled: true
    property bool forceOpen: false
    property bool active: false
    property int closeDelay: 240
    signal act
    default property alias content: body.data

    readonly property bool opened: menuEnabled && (forceOpen || pinned || hoverOpen)
    property bool hoverOpen: false

    Layout.fillWidth: true
    spacing: 6

    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (!root.menuEnabled) {
                root.hoverOpen = false
                return
            }
            if (hovered) {
                closeTimer.stop()
                root.hoverOpen = true
            } else {
                closeTimer.restart()
            }
        }
    }

    Timer {
        id: closeTimer
        interval: root.closeDelay
        onTriggered: if (!hover.hovered) root.hoverOpen = false
    }

    PillBtn {
        id: btn
        Layout.fillWidth: true
        icon: root.icon
        label: root.label
        ink: root.ink
        active: root.active || root.pinned || root.forceOpen
        onAct: {
            if (root.pinOnClick) root.pinned = !root.pinned
            root.act()
        }
    }

    Rectangle {
        id: card
        Layout.fillWidth: true
        visible: openF > 0.005
        property real openF: root.opened ? 1 : 0
        implicitHeight: Math.round((body.implicitHeight + 20) * openF)
        clip: true
        radius: Theme.radiusLg
        color: Theme.bgInput
        border.width: 1
        border.color: Theme.borderCard

        Behavior on openF { NumberAnimation { duration: 230; easing.type: Easing.OutCubic } }

        ColumnLayout {
            id: body
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 10
            }
            spacing: 8
        }
    }
}
