import QtQuick 2.15

Rectangle {
    id: btn

    property string icon: ""
    property string label: ""
    property color fg: "#EEE2CB"
    property color fgMute: Qt.rgba(fg.r, fg.g, fg.b, 0.52)
    property color accent: fg

    signal clicked()

    width: 42
    height: 42
    radius: 21
    color: mouse.containsMouse
        ? Qt.rgba(fg.r, fg.g, fg.b, 0.12)
        : Qt.rgba(fg.r, fg.g, fg.b, 0.05)
    border.width: 1
    border.color: mouse.containsMouse
        ? Qt.rgba(accent.r, accent.g, accent.b, 0.55)
        : Qt.rgba(fg.r, fg.g, fg.b, 0.08)
    scale: mouse.pressed ? 0.88 : (mouse.containsMouse ? 1.08 : 1.0)

    Behavior on color { ColorAnimation { duration: 150 } }
    Behavior on border.color { ColorAnimation { duration: 150 } }
    Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }

    Text {
        anchors.centerIn: parent
        text: btn.icon
        color: mouse.containsMouse ? btn.accent : btn.fgMute
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 16
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    // Etiqueta flotante que aparece encima al pasar el ratón.
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.top
        anchors.bottomMargin: 6
        text: btn.label
        color: btn.fg
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 10
        opacity: (mouse.containsMouse && btn.label !== "") ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 160 } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
