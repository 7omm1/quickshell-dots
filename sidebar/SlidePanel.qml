import QtQuick
import "../services"

Item {
    id: root

    property bool open: false
    property int panelWidth: 380
    property int panelRadius: 20
    property color panelColor: Theme.bgShell
    // true = anclado a la derecha (RightSidebar), false = a la izquierda
    property bool fromRight: true

    default property alias content: holder.data

    // progreso 0..1 que anima apertura/cierre
    property real progress: open ? 1 : 0
    Behavior on progress {
        NumberAnimation {
            duration: root.open ? 420 : 260
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.open
                ? [0.05, 0.7, 0.1, 1, 1, 1]   // abre: arranca rápido, frena suave
                : [0.3, 0, 0.8, 0.15, 1, 1]   // cierra: acelera hacia la barra
        }
    }

    // la ventana debe seguir visible mientras se anima el cierre
    readonly property bool shown: open || progress > 0.001

    Item {
        id: clip
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: root.fromRight ? parent.right : undefined
        anchors.left: root.fromRight ? undefined : parent.left
        width: root.panelWidth * root.progress
        clip: true

        Rectangle {
            id: bg
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: root.fromRight ? parent.right : undefined
            anchors.left: root.fromRight ? undefined : parent.left
            width: root.panelWidth
            radius: root.panelRadius
            color: root.panelColor

            Item {
                id: holder
                anchors.fill: parent
                // el contenido aparece un poco después de que el panel empiece a crecer
                opacity: Math.max(0, (root.progress - 0.35) / 0.65)
            }
        }
    }
}
