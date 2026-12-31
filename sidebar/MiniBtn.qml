import QtQuick
import QtQuick.Layouts
import "../services"

// Botón compacto para acciones dentro de los paneles. Borde neutro, sin
// resaltado celeste de hover.
Rectangle {
    property real jellyX: 1
    property real jellyY: 1
    id: root
    property string icon: ""
    property string label: ""
    property string detail: ""
    property color ink: Theme.foam
    property bool active: false
    signal act

    implicitHeight: 40
    implicitWidth: row.implicitWidth + 20

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        xScale: root.jellyX
        yScale: root.jellyY
    }

    radius: 8
    opacity: root.enabled ? 1 : 0.45
    color: !root.enabled
        ? Theme.bgInput
        : (root.active
            ? Theme.tintActive
            : (ma.containsMouse ? Theme.bgCardHover : Theme.bgSurface))
    border.width: 1
    border.color: Theme.borderCard
    Behavior on color { ColorAnimation { duration: 130 } }
    Behavior on opacity { NumberAnimation { duration: 130 } }

    RowLayout {
        id: row
        anchors.centerIn: parent
        width: Math.min(implicitWidth, Math.max(0, root.width - 20))
        spacing: 5

        Text {
            visible: root.icon !== ""
            text: root.icon
            color: root.active ? root.ink : Theme.fgMute
            font.family: Theme.font
            font.pixelSize: 15
        }
        Text {
            visible: root.label !== ""
            text: root.label
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            elide: Text.ElideRight
            maximumLineCount: 1
            color: root.active ? Theme.fg : Theme.fgDim
            font.family: Theme.font
            font.pixelSize: 11
            font.bold: true
        }
        Text {
            visible: root.detail !== ""
            text: root.detail
            color: root.active ? root.ink : Theme.fgMute
            font.family: Theme.font
            font.pixelSize: 9
            font.bold: true
        }
    }

    GummyMouseArea {
        id: ma
        anchors.fill: parent
        enabled: root.enabled
        onClicked: root.act()
    }
}
