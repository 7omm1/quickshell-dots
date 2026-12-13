import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../services"

Rectangle {
    id: card
    required property var modelData
    property bool busy: false
    signal invoked(var action, var values)

    Layout.fillWidth: true
    Layout.fillHeight: true
    readonly property int inset: width >= 470 ? 22 : 14
    implicitHeight: contents.implicitHeight + inset * 2
    radius: Theme.radiusLg
    color: Theme.tint
    border.color: Theme.borderCard

    ColumnLayout {
        id: contents
        anchors.fill: parent
        anchors.margins: card.inset
        spacing: 14

        SettingsHeading {
            text: card.modelData.title
            font.pixelSize: 19
        }

        Repeater {
            model: card.modelData.rows.filter(row => row[1])
            delegate: RowLayout {
                required property var modelData
                Layout.fillWidth: true

                SettingsCaption {
                    font.pixelSize: 13
                    Layout.preferredWidth: card.width * 0.32
                    text: modelData[0]
                }
                TextEdit {
                    Layout.fillWidth: true
                    Layout.preferredWidth: card.width * 0.58
                    text: modelData[1]
                    textFormat: TextEdit.PlainText
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 14
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    Accessible.name: modelData[0]
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            visible: fields.count > 0
            columns: width >= 540 ? 2 : 1
            uniformCellWidths: true
            columnSpacing: 14
            rowSpacing: 12

            Repeater {
                id: fields
                model: card.modelData.fields
                delegate: ColumnLayout {
                    id: row
                    required property var modelData
                    readonly property string value: combo.visible ? combo.currentValue || "" : input.text
                    readonly property var options: Array.isArray(modelData.choices) ? modelData.choices.map(value => ({
                                key: value,
                                label: value
                            })) : Object.entries(modelData.choices || {}).map(([key, label]) => ({
                                key,
                                label
                            }))
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 6

                    SettingsCaption {
                        text: row.modelData.label
                        font.pixelSize: 13
                    }

                    Controls.ComboBox {
                        id: combo
                        visible: row.modelData.choices !== null
                        Layout.fillWidth: true
                        textRole: "label"
                        valueRole: "key"
                        model: row.options
                        currentIndex: row.options.findIndex(option => option.key === row.modelData.value)
                        displayText: currentIndex >= 0 ? currentText : "Seleccionar…"
                        Accessible.name: row.modelData.label
                    }

                    Controls.TextField {
                        id: input
                        visible: row.modelData.choices === null
                        Layout.fillWidth: true
                        text: row.modelData.value
                        Accessible.name: row.modelData.label
                    }
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            visible: card.modelData.actions.length > 0
            spacing: 8

            Repeater {
                model: card.modelData.actions
                delegate: MiniBtn {
                    required property var modelData
                    label: modelData.label
                    implicitHeight: 44
                    enabled: !card.busy
                    onAct: {
                        const values = [];
                        for (let i = 0; i < fields.count; ++i)
                            values.push(fields.itemAt(i).value);
                        card.invoked(modelData, values);
                    }
                }
            }
        }
    }
}
