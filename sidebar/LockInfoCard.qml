import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../services"

// Tarjeta de información usada por la pantalla de bloqueo. Es deliberadamente
// compacta: icono/carátula + etiqueta + valor + detalle y, opcionalmente, una
// barra de progreso animada (batería, CPU...).
Rectangle {
    id: root

    property string icon: ""
    property string label: ""
    property string value: ""
    property string sub: ""
    property string imageSource: ""
    property real progress: -1
    property color accentColor: Theme.accent
    readonly property bool artReady: art.status === Image.Ready && root.imageSource !== ""

    implicitHeight: 84
    radius: 15
    color: Theme.tintSoft
    border.width: 1
    border.color: Theme.borderCard
    clip: true

    // Tinte suave del acento en la esquina: da profundidad sin introducir
    // colores ajenos a la paleta.
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        opacity: 0.10
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: root.accentColor }
            GradientStop { position: 0.75; color: "transparent" }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 11
        spacing: 5

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            Item {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 38
                implicitHeight: 38

                Rectangle {
                    anchors.fill: parent
                    radius: 11
                    color: Qt.rgba(root.accentColor.r, root.accentColor.g,
                                   root.accentColor.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(root.accentColor.r, root.accentColor.g,
                                          root.accentColor.b, 0.32)
                    visible: !root.artReady
                }

                Text {
                    anchors.centerIn: parent
                    visible: !root.artReady
                    text: root.icon
                    color: root.accentColor
                    font.family: Theme.font
                    font.pixelSize: 18
                }

                Image {
                    id: art
                    anchors.fill: parent
                    source: root.imageSource
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    visible: false
                }

                Rectangle {
                    id: artMask
                    anchors.fill: parent
                    radius: 11
                    visible: false
                }

                OpacityMask {
                    anchors.fill: parent
                    source: art
                    maskSource: artMask
                    visible: root.artReady
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: root.label.toUpperCase()
                    color: Theme.fgMute
                    font.family: Theme.font
                    font.pixelSize: 8
                    font.letterSpacing: 0.6
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: root.value
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 13
                    font.bold: true
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                Text {
                    Layout.fillWidth: true
                    text: root.sub
                    color: Theme.fgDim
                    font.family: Theme.font
                    font.pixelSize: 9
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    visible: root.sub !== ""
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 3
            radius: 1.5
            color: Theme.track
            visible: root.progress >= 0

            Rectangle {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                width: parent.width * Math.max(0, Math.min(1, root.progress))
                radius: parent.radius
                color: root.accentColor
                Behavior on width { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
            }
        }
    }
}
