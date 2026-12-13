import QtQuick
import QtQuick.Controls as Controls
import "../services"

Controls.ComboBox {
    id: select
    implicitHeight: 46
    hoverEnabled: true
    leftPadding: 14
    rightPadding: 40
    font.family: Theme.font
    font.pixelSize: 14

    contentItem: Text {
        text: select.displayText
        textFormat: Text.PlainText
        font: select.font
        color: select.currentIndex < 0 ? Theme.fgDim : Theme.fg
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    indicator: Text {
        x: select.width - width - 13
        y: (select.height - height) / 2
        text: "󰅀"
        color: select.popup.visible || select.hovered ? Theme.fg : Theme.fgDim
        font.family: Theme.font
        font.pixelSize: 21
        rotation: select.popup.visible ? 180 : 0
        Behavior on rotation {
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutCubic
            }
        }
    }

    background: Rectangle {
        radius: Theme.radiusMd
        color: select.popup.visible ? Theme.bgCardHover : select.hovered ? Theme.tintHover : Theme.bgInput
        border.color: select.visualFocus || select.popup.visible ? Theme.accent : select.hovered ? Theme.borderFocus : Theme.borderCard
        Behavior on color {
            ColorAnimation {
                duration: 140
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: 140
            }
        }
    }

    delegate: Controls.ItemDelegate {
        id: option
        required property int index
        width: ListView.view.width
        implicitHeight: 40
        leftPadding: 12
        rightPadding: 32
        text: select.textAt(index)
        highlighted: select.highlightedIndex === index
        hoverEnabled: true

        contentItem: Text {
            text: option.text
            textFormat: Text.PlainText
            color: Theme.fg
            font: select.font
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Rectangle {
            radius: Theme.radiusSm
            color: option.highlighted || option.hovered ? Theme.tintHover : option.index === select.currentIndex ? Theme.accentSoft : "transparent"

            Text {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                visible: option.index === select.currentIndex
                text: "✓"
                color: Theme.fg
                font.pixelSize: 14
            }
        }
    }

    popup: Controls.Popup {
        id: menu
        y: select.height + 6
        width: select.width
        height: Math.min(282, select.count * 44 + 12)
        padding: 6
        topMargin: 8
        bottomMargin: 8

        background: Rectangle {
            radius: Theme.radiusMd
            color: Qt.tint(Theme.primary, Theme.tint)
            border.color: Theme.borderFocus
        }

        contentItem: ListView {
            clip: true
            spacing: 4
            model: menu.visible ? select.delegateModel : null
            currentIndex: select.highlightedIndex
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {}
        }
    }
}
