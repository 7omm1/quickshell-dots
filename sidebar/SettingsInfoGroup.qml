import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../services"

Rectangle {
    id: group
    property string heading
    property string icon
    property var entries: []
    property bool expanded: false
    Layout.fillWidth: true
    implicitHeight: rows.implicitHeight + 24
    radius: Theme.radiusLg
    color: Theme.tint
    border.color: Theme.borderCard

    ColumnLayout {
        id: rows
        anchors.fill: parent
        anchors.margins: 12
        spacing: 3

        Controls.Button {
            Layout.fillWidth: true
            text: group.icon + "  " + group.heading + (group.expanded ? "  ▴" : "  ▾")
            Accessible.name: group.heading
            onClicked: group.expanded = !group.expanded
        }

        Repeater {
            model: group.expanded ? group.entries.length : 0
            delegate: RowLayout {
                id: info
                required property int index
                readonly property var entry: group.entries[index] || []
                Layout.fillWidth: true
                visible: !!entry[1]
                spacing: 12

                SettingsInfoLabel {
                    Layout.preferredWidth: group.width * 0.36
                    text: info.entry[0] || ""
                    color: Theme.fgDim
                }
                TextEdit {
                    Layout.fillWidth: true
                    text: info.entry[1] || ""
                    textFormat: TextEdit.PlainText
                    readOnly: true
                    selectByMouse: true
                    activeFocusOnTab: true
                    Accessible.name: info.entry[0] || ""
                    color: Theme.fg
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.onAccent
                    font.family: Theme.font
                    font.pixelSize: 12
                    wrapMode: TextEdit.Wrap
                    padding: 5

                    Rectangle {
                        anchors.fill: parent
                        z: -1
                        radius: Theme.radiusSm
                        color: parent.activeFocus ? Theme.accentSoft : Theme.tint
                    }
                }
            }
        }
    }
}
