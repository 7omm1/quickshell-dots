import QtQuick
import QtQuick.Layouts
import "../services"

// Opción plana para el right sidebar: sin volumen, sombra ni animación de botón.
Item {
    id: root
    property string icon: ""
    property string label: ""
    property color ink: Theme.foam
    property bool active: false
    property real size: 78
    Accessible.role: Accessible.Button
    Accessible.name: label
    signal act

    implicitWidth: size
    implicitHeight: size

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusMd
        color: root.active ? Theme.accentSoft : (hover.hovered ? Theme.tintSoft : "transparent")
        Behavior on color { ColorAnimation { duration: 140 } }
    }

    // Indicador lateral: el estado activo queda claro sin convertir la opción
    // en una superficie elevada o en un botón convencional.
    Rectangle {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: root.active ? 24 : 0
        radius: 2
        color: root.ink
        Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 6

        Text {
            text: root.icon
            color: root.active || hover.hovered ? root.ink : Theme.fgMute
            font.family: Theme.font
            font.pixelSize: 21
            Layout.alignment: Qt.AlignHCenter
        }
        Text {
            text: root.label
            color: root.active ? Theme.fg : (hover.hovered ? Theme.fgDim : Theme.fgMute)
            font.family: Theme.font
            font.pixelSize: 10
            font.weight: root.active ? Font.DemiBold : Font.Medium
            Layout.alignment: Qt.AlignHCenter
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: root.act()
    }
}
