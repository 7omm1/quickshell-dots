import QtQuick
import QtQuick.Shapes
import QtQuick.Controls as Controls
import "../services"

Controls.Button {
    id: tab
    property var section
    property bool selected
    property bool compact
    Accessible.role: Accessible.PageTab
    Accessible.selected: selected
    implicitHeight: tab.compact ? 50 : 60
    text: tab.compact ? section.shortName : section.name
    padding: tab.compact ? 4 : 8
    hoverEnabled: true

    background: Rectangle {
        radius: Theme.radiusMd
        color: tab.selected ? Theme.accentMedium : tab.hovered ? Theme.tintHover : "transparent"
        border.color: tab.visualFocus || tab.selected ? Theme.accentLine : "transparent"
        scale: tab.down ? 0.95 : 1
        Behavior on scale {
            NumberAnimation {
                duration: 170
                easing.type: Easing.OutBack
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: 180
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: 180
            }
        }

        Shape {
            anchors.fill: parent
            opacity: tab.selected ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: 160
                }
            }

            ShapePath {
                strokeWidth: -1
                fillColor: Theme.accent
                startX: Theme.radiusMd
                startY: 0
                PathQuad {
                    x: 0
                    y: Theme.radiusMd
                    controlX: 0
                    controlY: 0
                }
                PathLine {
                    x: 0
                    y: tab.height - Theme.radiusMd
                }
                PathQuad {
                    x: Theme.radiusMd
                    y: tab.height
                    controlX: 0
                    controlY: tab.height
                }
                PathLine {
                    x: 5
                    y: tab.height - 4
                }
                PathLine {
                    x: 5
                    y: 4
                }
                PathLine {
                    x: Theme.radiusMd
                    y: 0
                }
            }
        }
    }

    contentItem: Item {
        opacity: tab.selected || tab.hovered || tab.visualFocus ? 1 : 0.68
        Behavior on opacity {
            NumberAnimation {
                duration: 160
            }
        }

        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: tab.compact ? 2 : 4

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: tab.section.icon
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: tab.compact ? 18 : Math.max(22, Math.min(35, tab.height - 36))
            }
            Text {
                width: parent.width
                text: tab.text
                horizontalAlignment: Text.AlignHCenter
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: tab.compact ? 10 : 13
                elide: Text.ElideRight
                font.bold: tab.selected
            }
        }
    }
}
