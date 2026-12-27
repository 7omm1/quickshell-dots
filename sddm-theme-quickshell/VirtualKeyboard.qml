pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: panel
    property string physicalLayout: ""
    property bool shifted: false
    readonly property bool spanish: language.currentIndex === 1 ||
        (language.currentIndex === 0 && /spanish|español|latin american/i.test(physicalLayout))
    readonly property var normalRows: [
        spanish ? "1234567890'¡" : "1234567890-=",
        spanish ? "qwertyuiop`+" : "qwertyuiop[]",
        spanish ? "asdfghjklñ´ç" : "asdfghjkl;'\\",
        spanish ? "<zxcvbnm,.-" : "`zxcvbnm,./"
    ]
    readonly property var shiftRows: [
        spanish ? "!\"·$%&/()=?¿" : "!@#$%^&*()_+",
        spanish ? "QWERTYUIOP^*" : "QWERTYUIOP{}",
        spanish ? "ASDFGHJKLÑ¨Ç" : "ASDFGHJKL:\"|",
        spanish ? ">ZXCVBNM;:_" : "~ZXCVBNM<>?"
    ]

    signal insertText(string value)
    signal erase()
    signal submit()

    implicitHeight: rows.implicitHeight + 16
    radius: 16
    color: "#f0221631"
    border.color: "#66547c"

    ColumnLayout {
        id: rows
        anchors.fill: parent
        anchors.margins: 8
        spacing: 4

        Repeater {
            model: panel.shifted ? panel.shiftRows : panel.normalRows

            delegate: RowLayout {
                id: keyRow
                required property string modelData
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: keyRow.modelData.split("")
                    GreeterButton {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        padding: 0
                        implicitHeight: 30
                        text: modelData
                        focusPolicy: Qt.NoFocus
                        onClicked: panel.insertText(text)
                    }
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: panel.width >= 510 ? 5 : 4

            GreeterCombo {
                id: language
                model: ["Según idioma físico", "Español", "English (US)"]
                Accessible.name: "Idioma del teclado virtual"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.columnSpan: panel.width >= 510 ? 1 : 4
            }
            GreeterButton {
                text: "Mayús"
                checkable: true
                checked: panel.shifted
                primary: checked
                focusPolicy: Qt.NoFocus
                onClicked: panel.shifted = checked
            }
            GreeterButton {
                Layout.fillWidth: true
                text: "Espacio"
                focusPolicy: Qt.NoFocus
                onClicked: panel.insertText(" ")
            }
            GreeterButton { text: "⌫"; focusPolicy: Qt.NoFocus; onClicked: panel.erase() }
            GreeterButton { text: "Entrar"; focusPolicy: Qt.NoFocus; onClicked: panel.submit() }
        }
    }
}
