import QtQuick
import "../services"

// Cápsula horizontal para el brillo: solo la barra con su icono y el
// porcentaje dentro, sin borde ni brillos de hover. Se ajusta arrastrando,
// haciendo clic o con la rueda del ratón.
Item {
    id: root
    implicitHeight: 36

    Rectangle {
        id: cap
        anchors.fill: parent
        radius: height / 2
        color: Theme.bgInput

        // Relleno de la cápsula según el nivel
        Rectangle {
            x: 3; y: 3
            height: parent.height - 6
            radius: height / 2
            width: 3 + (parent.width - 6) * Math.max(0.05, Math.min(1.0, System.brightness))
            color: Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 0.30)
            Behavior on width { NumberAnimation { duration: 90 } }
        }

        // Icono dentro, a la izquierda
        Text {
            x: 15
            text: System.brightness < 0.3 ? "󰃞" : (System.brightness < 0.7 ? "󰃟" : "󰃠")
            color: Theme.gold
            font.family: Theme.font
            font.pixelSize: 16
            anchors.verticalCenter: parent.verticalCenter
        }

        // Porcentaje dentro, a la derecha
        Text {
            anchors { right: parent.right; rightMargin: 15; verticalCenter: parent.verticalCenter }
            text: Math.round(System.brightness * 100) + "%"
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 11
            font.bold: true
        }

        MouseArea {
            id: capMa
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onPositionChanged: (m) => { if (pressed) System.setBrightness(m.x / cap.width) }
            onClicked: (m) => System.setBrightness(m.x / cap.width)
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: (event) => System.changeBrightness(event.angleDelta.y > 0 ? 0.05 : -0.05)
        }
    }
}
