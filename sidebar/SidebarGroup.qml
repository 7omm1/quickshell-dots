import QtQuick
import QtQuick.Layouts
import "../services"

// Contenedor neutro para agrupar botones relacionados sin títulos.
Rectangle {
    id: root
    default property alias content: body.data
    property alias spacing: body.spacing

    Layout.fillWidth: true
    implicitHeight: body.implicitHeight + 12

    radius: Theme.radiusLg
    color: Theme.bgCard
    border.width: 1
    border.color: Theme.borderCard
    clip: false

    ColumnLayout {
        id: body
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: 6
        }
        spacing: 6
    }
}
