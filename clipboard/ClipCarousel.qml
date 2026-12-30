import QtQuick
import QtQuick.Layouts
import "../services"

// Carrusel vertical de elementos del portapapeles con el mismo lenguaje que
// el selector de fondos del sidebar: tarjeta central grande y vecinas
// asomando arriba/abajo. Tiene inicio y fin: al llegar al primero o al último
// elemento la navegación se detiene en lugar de dar la vuelta. La rueda del
// ratón navega; el clic en el centro copia y el clic en una vecina se
// desplaza a ella.
Item {
    id: root

    property var items: []
    property int index: 0
    property real slideY: 0
    property real wheelAcc: 0

    property real centerW: 300
    property real centerH: 140
    property real neighborW: 260
    property real neighborH: 66
    property real offset: 118

    readonly property int total: items.length
    readonly property var current: total > 0
        ? items[Math.max(0, Math.min(index, total - 1))] : null
    readonly property bool hasPrev: index > 0
    readonly property bool hasNext: index < total - 1

    function clampIndex() {
        if (total === 0) index = 0
        else if (index >= total) index = total - 1
        else if (index < 0) index = 0
    }

    function navV(dir) {
        if (total === 0) return
        const next = index + dir
        if (next < 0 || next > total - 1) return
        slideY = -dir * 40
        slideAnim.restart()
        index = next
    }

    function activate(item) {
        if (!item) return
        Clipboard.copyEntry(item)
        UIState.closeClipboard()
    }

    onItemsChanged: clampIndex()

    NumberAnimation {
        id: slideAnim
        target: root
        property: "slideY"
        to: 0
        duration: 320
        easing.type: Easing.OutBack
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (wheel) => {
            root.wheelAcc += wheel.angleDelta.y
            if (Math.abs(root.wheelAcc) >= 120) {
                root.navV(root.wheelAcc < 0 ? 1 : -1)
                root.wheelAcc = 0
            }
        }
    }

    Item {
        id: track
        anchors.fill: parent
        transform: Translate { y: root.slideY }

        // Vecina superior (oculta en el inicio del carrusel)
        ClipCardV {
            visible: root.hasPrev
            carousel: root
            item: root.hasPrev ? root.items[root.index - 1] : null
            isCenter: false
            navDir: -1
            cardW: root.neighborW
            cardH: root.neighborH
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -root.offset
            opacity: 0.55
        }

        // Vecina inferior (oculta en el final del carrusel)
        ClipCardV {
            visible: root.hasNext
            carousel: root
            item: root.hasNext ? root.items[root.index + 1] : null
            isCenter: false
            navDir: 1
            cardW: root.neighborW
            cardH: root.neighborH
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: root.offset
            opacity: 0.55
        }

        // Tarjeta central
        ClipCardV {
            visible: root.total > 0
            carousel: root
            item: root.current
            isCenter: true
            navDir: 0
            cardW: root.centerW
            cardH: root.centerH
            anchors.centerIn: parent
        }
    }

    Text {
        visible: root.total === 0
        anchors.centerIn: parent
        text: "󰅇"
        color: Theme.fgSubtle
        font.family: Theme.font
        font.pixelSize: 30
    }

    // ═══ Tarjeta ════════════════════════════════════════════════════
    component ClipCardV: Rectangle {
        id: card

        property var carousel: null
        property var item: null
        property bool isCenter: false
        property int navDir: 0
        property real cardW: 260
        property real cardH: 100

        readonly property bool pinned: item !== null && item.type === "pin"
        readonly property bool isImage: item !== null && item.kind === "image"

        width: cardW
        height: cardH
        radius: isCenter ? Theme.radiusLg : Theme.radiusMd
        color: Theme.bgSurface
        border.color: isCenter ? Theme.borderFocus : Theme.borderCard
        border.width: 1
        clip: true

        Image {
            visible: card.isImage
            anchors.fill: parent
            anchors.margins: card.isCenter ? 6 : 3
            source: card.isImage ? "file://" + card.item.path : ""
            sourceSize.width: card.isCenter ? 600 : 320
            fillMode: card.isCenter ? Image.PreserveAspectFit : Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
        }

        Text {
            visible: card.item !== null && !card.isImage
            anchors.fill: parent
            anchors.margins: card.isCenter ? 16 : 10
            text: card.item ? card.item.text : ""
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: card.isCenter ? 13 : 10
            wrapMode: Text.Wrap
            elide: Text.ElideRight
            maximumLineCount: card.isCenter ? 5 : 2
            verticalAlignment: Text.AlignVCenter
        }

        // Marca de fijado (solo icono)
        Text {
            visible: card.pinned
            z: 3
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: card.isCenter ? 10 : 6
            text: "󰐃"
            color: Theme.gold
            font.family: Theme.font
            font.pixelSize: card.isCenter ? 13 : 10
            style: Text.Outline
            styleColor: Theme.shadow
        }

        MouseArea {
            id: cardMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (!card.carousel) return
                if (card.navDir !== 0) card.carousel.navV(card.navDir)
                else if (card.item) card.carousel.activate(card.item)
            }
        }

        // Acciones de la tarjeta central
        Row {
            visible: card.isCenter && card.item !== null
            z: 5
            spacing: 4
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 8

            Rectangle {
                visible: cardMa.containsMouse
                width: 24; height: 24; radius: 7
                color: Theme.bgShell
                border.width: 1
                border.color: Theme.borderCard

                Text {
                    anchors.centerIn: parent
                    text: card.pinned ? "󰐃" : "󰐄"
                    color: card.pinned || pinMa.containsMouse ? Theme.accent : Theme.fgMute
                    font.family: Theme.font
                    font.pixelSize: 12
                }
                MouseArea {
                    id: pinMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Clipboard.togglePin(card.item)
                        if (card.carousel) card.carousel.index = 0
                    }
                }
            }

            Rectangle {
                width: 24; height: 24; radius: 7
                color: Theme.bgShell
                border.width: 1
                border.color: Theme.borderCard

                Text {
                    anchors.centerIn: parent
                    text: "󰆴"
                    color: Theme.rose
                    font.family: Theme.font
                    font.pixelSize: 12
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Clipboard.deleteEntry(card.item)
                        if (card.carousel) card.carousel.index = 0
                    }
                }
            }
        }
    }
}
