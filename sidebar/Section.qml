import QtQuick
import QtQuick.Layouts
import "../services"

Rectangle {
    id: root
    property string key:       ""
    property string icon:      ""
    property string title:     ""
    property string summary:   ""
    property color  iconColor: Theme.accent
    property bool   expanded:  UIState.activeSubpanel === key
    default property alias content: body.data

    Layout.fillWidth: true
    implicitHeight: head.height + (expanded ? body.implicitHeight + 16 : 0)
    Behavior on implicitHeight { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } }

    radius: Theme.radiusLg
    color: hdMa.containsMouse ? Theme.bgCardHover : Theme.bgCard
    Behavior on color { ColorAnimation { duration: Theme.animFast } }
    border.width: 1
    border.color: expanded ? Theme.borderFocus : Theme.borderCard
    clip: true

    Item {
        id: head
        property real jellyX: 1
        property real jellyY: 1
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: 46

        transform: Scale {
            origin.x: head.width / 2
            origin.y: head.height / 2
            xScale: head.jellyX
            yScale: head.jellyY
        }

        RowLayout {
            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
            spacing: 10

            Text { text: root.icon; color: root.iconColor; font.family: Theme.font; font.pixelSize: 17 }
            Text { text: root.title; color: Theme.fg; font.family: Theme.font; font.pixelSize: 13; font.bold: true }
            Item { Layout.fillWidth: true }
            Text {
                text: root.summary
                color: Theme.fgMute
                font.family: Theme.font; font.pixelSize: 10
                elide: Text.ElideRight
                Layout.maximumWidth: 130
            }
            Text { text: root.expanded ? "󰅃" : "󰅀"; color: Theme.fgMute; font.family: Theme.font; font.pixelSize: 13 }
        }

        GummyMouseArea {
            id: hdMa
            anchors.fill: parent
            jellyTarget: head
            onClicked: UIState.toggleSubpanel(root.key)
        }
    }

    ColumnLayout {
        id: body
        anchors { top: head.bottom; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
        spacing: 10
        opacity: root.expanded ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animNormal } }
    }
}
