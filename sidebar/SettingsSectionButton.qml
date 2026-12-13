import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../services"

Controls.Button {
    id: tab
    property var section
    property bool selected
    property bool compact
    Accessible.role: Accessible.PageTab
    Accessible.selected: selected
    implicitHeight: tab.compact ? 66 : 52
    text: tab.compact ? section.shortName : section.name
    padding: tab.compact ? 4 : 12

    background: Rectangle {
        radius: Theme.radiusMd
        color: tab.selected ? Theme.accentMedium : tab.hovered ? Theme.tintHover : Theme.tint
        border.color: tab.visualFocus || tab.selected ? Theme.accentLine : Theme.borderCard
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

        Rectangle {
            anchors.left: parent.left
            anchors.leftMargin: tab.compact ? 9 : 1
            anchors.verticalCenter: tab.compact ? undefined : parent.verticalCenter
            anchors.bottom: tab.compact ? parent.bottom : undefined
            width: tab.compact ? parent.width - 18 : 4
            height: tab.compact ? 3 : (tab.selected ? 26 : 12)
            radius: 2
            color: Theme.accent
            opacity: tab.selected ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: 180
                }
            }
            Behavior on height {
                NumberAnimation {
                    duration: 260
                    easing.type: Easing.OutBack
                }
            }
        }
    }

    contentItem: GridLayout {
        columns: 1
        columnSpacing: 10
        rowSpacing: 5
        opacity: tab.selected || tab.hovered || tab.visualFocus ? 1 : 0.68
        Behavior on opacity {
            NumberAnimation {
                duration: 160
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter | Qt.AlignBottom
            text: tab.section.icon
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: tab.compact ? 21 : 30
        }
        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            text: tab.text
            horizontalAlignment: Text.AlignHCenter
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: tab.compact ? 10 : 13
            font.bold: tab.selected
        }
    }
}
