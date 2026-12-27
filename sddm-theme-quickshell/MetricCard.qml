import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: tile

    required property string label
    required property string detail
    required property var usage
    required property color accent
    readonly property bool available: typeof usage === "number" && isFinite(usage)
    property real level: available ? Math.max(0, Math.min(1, usage / 100)) : 0

    implicitHeight: 88
    radius: 14
    color: hover.hovered ? "#ed30213f" : "#df1c142a"
    border.color: "#66547c"
    Behavior on color { ColorAnimation { duration: 150 } }
    Behavior on level { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }

    HoverHandler { id: hover }
    ToolTip.visible: hover.hovered && !!detail
    ToolTip.delay: 450
    ToolTip.text: detail

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 11
        spacing: 6

        RowLayout {
            Image {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                source: "icons/" + tile.label.toLowerCase() + ".svg"
            }
            Text { text: tile.label; color: "#f6eeff"; font.weight: Font.DemiBold }
            Item { Layout.fillWidth: true }
            Text { text: tile.available ? Math.round(tile.level * 100) + "%" : "—"; color: tile.accent }
        }

        Text {
            Layout.fillWidth: true
            text: tile.detail || "Sin datos"
            color: "#c8b8db"
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 5
            radius: 2.5
            color: "#584368"

            Rectangle {
                width: parent.width * tile.level
                height: parent.height
                radius: 2.5
                color: tile.accent
            }
        }
    }
}
