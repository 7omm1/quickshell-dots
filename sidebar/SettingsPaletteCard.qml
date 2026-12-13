import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../services"

Controls.Button {
    id: card
    required property var modelData
    readonly property bool wallpaperPalette: modelData.id === "pywal"
    readonly property bool selected: Theme.currentTheme === modelData.id
    readonly property var colors: wallpaperPalette && !selected ? [] : Theme.swatches(modelData.id)
    readonly property color previewBg: colors.length ? colors[0] : Theme.bgInput
    readonly property color previewFg: colors.length ? colors[1] : Theme.fg
    readonly property color previewAccent: colors.length ? colors[2] : Theme.accent

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    padding: 9
    text: modelData.name
    Accessible.selected: selected
    onClicked: Theme.applyTheme(modelData.id)

    background: Rectangle {
        radius: Theme.radiusMd
        color: card.selected ? Theme.accentSoft : card.hovered ? Theme.tintHover : Theme.tint
        border.color: card.selected || card.visualFocus ? Theme.accent : Theme.borderCard
        scale: card.down ? 0.98 : 1
        Behavior on scale {
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutCubic
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: 180
            }
        }
    }

    contentItem: ColumnLayout {
        spacing: 9

        Rectangle {
            id: preview
            Layout.fillWidth: true
            implicitHeight: 98
            radius: Theme.radiusSm
            clip: true
            color: card.previewBg
            border.color: Qt.alpha(card.previewFg, 0.3)

            Rectangle {
                visible: card.colors.length > 0
                anchors.left: parent.left
                anchors.leftMargin: 9
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(parent.width * 0.24)
                height: parent.height - 20
                radius: 5
                color: Qt.alpha(card.previewFg, 0.12)

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 12
                    spacing: 6

                    Repeater {
                        model: 3
                        delegate: Rectangle {
                            required property int index
                            width: parent.width
                            height: 7
                            radius: 3
                            color: index === 0 ? card.previewAccent : Qt.alpha(card.previewFg, 0.33)
                        }
                    }
                }
            }

            Column {
                visible: card.colors.length > 0
                anchors.left: parent.left
                anchors.leftMargin: parent.width * 0.24 + 22
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Text {
                    text: "Aa"
                    font.family: Theme.font
                    font.pixelSize: 26
                    font.bold: true
                    color: card.previewFg
                }
                Rectangle {
                    width: Math.min(88, preview.width * 0.4)
                    height: 4
                    radius: 2
                    color: Qt.alpha(card.previewFg, 0.44)
                }
                Rectangle {
                    width: 42
                    height: 11
                    radius: 4
                    color: card.previewAccent
                }
            }

            Text {
                anchors.centerIn: parent
                visible: card.colors.length === 0
                text: "󰸉"
                font.family: Theme.font
                font.pixelSize: 38
                color: Theme.fgDim
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 5

            SettingsCaption {
                text: card.text
            }
            SettingsInfoLabel {
                visible: card.selected
                text: "✓ En uso"
                font.bold: true
            }
        }
    }
}
