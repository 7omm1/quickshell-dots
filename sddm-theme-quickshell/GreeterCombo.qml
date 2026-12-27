pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Basic

Basic.ComboBox {
    id: control

    property string leadingIcon: ""
    property string subtitle: ""
    property int rowHeight: 42
    property int popupLimit: 300
    property var describe: function(index) { return "" }

    implicitWidth: 160
    implicitHeight: subtitle ? 56 : 42
    leftPadding: leadingIcon ? 40 : 12
    rightPadding: 35

    delegate: Basic.ItemDelegate {
        id: option
        required property int index
        required property var model
        readonly property string title: control.textRole ? model[control.textRole] : control.textAt(index)
        readonly property string detail: control.describe(index)
        width: ListView.view.width
        height: control.rowHeight
        text: title
        highlighted: control.highlightedIndex === index
        background: Rectangle {
            radius: 8
            color: option.highlighted || option.hovered ? "#49345f" :
                   option.index === control.currentIndex ? "#352548" : "transparent"
            Behavior on color { ColorAnimation { duration: 130 } }
        }
        contentItem: Item {
            Column {
                width: parent.width
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text { width: parent.width; text: option.title; color: "#f6eeff"; elide: Text.ElideRight }
                Text { width: parent.width; visible: !!text; text: option.detail; color: "#caa4ff"; elide: Text.ElideRight; font.pixelSize: 11 }
            }
        }
    }

    contentItem: Item {
        Column {
            width: parent.width
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            Text { width: parent.width; text: control.displayText; color: "#f6eeff"; elide: Text.ElideRight; font.pixelSize: 14 }
            Text { width: parent.width; text: control.subtitle; visible: !!text; color: "#caa4ff"; elide: Text.ElideRight; font.pixelSize: 11 }
        }
    }

    indicator: Image {
        width: 16
        height: 16
        x: control.width - width - 13
        y: (control.height - height) / 2
        source: "icons/chevron.svg"
        rotation: control.popup.visible ? 180 : 0
        Behavior on rotation { NumberAnimation { duration: 180 } }
    }

    background: Rectangle {
        radius: 12
        color: control.hovered || control.popup.visible ? "#37264a" : "#241a33"
        border.color: control.activeFocus || control.popup.visible ? "#caa4ff" : "#66547c"
        Behavior on color { ColorAnimation { duration: 150 } }

        Image {
            visible: !!control.leadingIcon
            source: visible ? "icons/" + control.leadingIcon + ".svg" : ""
            width: 18
            height: 18
            anchors.left: parent.left
            anchors.leftMargin: 13
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    popup: Basic.Popup {
        y: control.height + 6
        width: control.width
        margins: 10
        padding: 6
        implicitHeight: Math.min(control.popupLimit, control.count * control.rowHeight + 12)
        background: Rectangle { radius: 13; color: "#21172f"; border.color: "#66547c" }
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; to: 0; duration: 110 }
        }
        contentItem: ListView {
            clip: true
            model: control.delegateModel
            currentIndex: control.highlightedIndex
            Basic.ScrollIndicator.vertical: Basic.ScrollIndicator {}
        }
    }
}
