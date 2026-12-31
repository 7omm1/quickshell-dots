import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../services"

Item {
    id: deck
    required property var media
    required property bool stacked
    readonly property real unit: Math.max(0.65, Math.min(1.45, width / (stacked ? 480 : 390), height / (stacked ? 175 : 610)))
    readonly property real coverSize: Math.max(1, stacked ? Math.min(width * 0.32, height) : Math.min(width, height - 220 * unit))
    readonly property bool accelerated: GraphicsInfo.api !== GraphicsInfo.Software
    readonly property int buttonSize: Math.round(64 * unit)

    Item {
        id: artwork
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.topMargin: deck.stacked ? (deck.height - height) / 2 : Math.max(0, (deck.height - height - info.height - 26 * deck.unit) / 2)
        width: Math.round(deck.coverSize)
        height: width

        Rectangle {
            id: frame
            anchors.fill: parent
            color: "#25ffffff"
            // Keep the cover on its own native texture. Only the shadow needs a layer.
            Image {
                id: cover
                anchors.fill: parent
                source: deck.media.artSource
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                smooth: true
                mipmap: true
                autoTransform: true
            }
            Text {
                anchors.centerIn: parent
                visible: cover.status !== Image.Ready
                color: "#bfffffff"
                font.pixelSize: frame.width * 0.32
                text: "♫"
            }
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                border.color: "#30ffffff"
            }
        }
        Rectangle {
            id: shadowShape
            anchors.fill: frame
            visible: false
        }
        DropShadow {
            anchors.fill: frame
            z: -1
            source: shadowShape
            visible: deck.accelerated
            cached: true
            verticalOffset: 12
            radius: 26
            samples: 35
            color: "#85000000"
            transparentBorder: true
        }
    }

    Column {
        id: info
        x: deck.stacked ? artwork.width + 18 * deck.unit : 0
        y: deck.stacked ? (deck.height - height) / 2 : artwork.y + artwork.height + 26 * deck.unit
        width: deck.stacked ? deck.width - x : artwork.width
        spacing: 5 * deck.unit

        Text {
            width: parent.width
            text: deck.media.displayTitle
            textFormat: Text.PlainText
            color: "white"
            font.family: "Inter"
            renderType: deck.accelerated ? Text.CurveRendering : Text.QtRendering
            font.pixelSize: 27 * deck.unit
            font.weight: Font.Bold
            maximumLineCount: deck.stacked ? 1 : 2
            wrapMode: Text.Wrap
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            text: deck.media.displayArtist
            textFormat: Text.PlainText
            color: "#bcffffff"
            font.family: "Inter"
            renderType: deck.accelerated ? Text.CurveRendering : Text.QtRendering
            font.pixelSize: 19 * deck.unit
            elide: Text.ElideRight
        }
        Item {
            width: parent.width
            height: 6 * deck.unit
        }
        Item {
            id: scrub
            width: parent.width
            height: 22 * deck.unit
            readonly property real fraction: seek.pressed ? Math.min(1, Math.max(0, seek.mouseX / width)) : deck.media.progressRatio
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: (seek.containsMouse ? 7 : 5) * deck.unit
                radius: height / 2
                color: "#35ffffff"
                Behavior on height { NumberAnimation { duration: 120 } }
                Rectangle {
                    height: parent.height
                    width: parent.width * scrub.fraction
                    color: "white"
                    radius: height / 2
                }
                Rectangle {
                    x: parent.width * scrub.fraction - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 12 * deck.unit
                    height: width
                    radius: width / 2
                    opacity: seek.containsMouse || seek.pressed ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }
            }
            MouseArea {
                id: seek
                anchors.fill: parent
                enabled: !!deck.media.player?.canSeek && deck.media.length > 0
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onReleased: mouse => deck.media.player.position = Math.max(0, Math.min(1, mouse.x / width)) * deck.media.length
            }
        }
        RowLayout {
            width: parent.width
            Text {
                text: deck.media.fmtFull(seek.pressed ? scrub.fraction * deck.media.length : deck.media.position)
                color: "#c0ffffff"
                font.pixelSize: 13 * deck.unit
                font.family: "Inter"
            }
            Item { Layout.fillWidth: true }
            Text {
                text: deck.media.fmtFull(deck.media.length)
                color: "#c0ffffff"
                font.pixelSize: 13 * deck.unit
                font.family: "Inter"
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Math.max(0, Math.min(23 * deck.unit, (info.width - 3 * deck.buttonSize) / 2))
            Transport {
                kind: "previous"
                label: "Anterior"
                enabled: !!deck.media.player?.canGoPrevious
                onActivate: deck.media.player.previous()
            }
            Transport {
                kind: deck.media.isPlaying ? "pause" : "play"
                label: deck.media.isPlaying ? "Pausar" : "Reproducir"
                enabled: !!deck.media.player?.canTogglePlaying
                onActivate: deck.media.player.togglePlaying()
            }
            Transport {
                kind: "next"
                label: "Siguiente"
                enabled: !!deck.media.player?.canGoNext
                onActivate: deck.media.player.next()
            }
        }
    }

    component Transport: Rectangle {
        id: button
        required property string kind
        required property string label
        readonly property bool primary: kind === "pause" || kind === "play"
        signal activate()
        width: deck.buttonSize
        height: width
        radius: width / 2
        color: primary ? "white" : hit.containsMouse || activeFocus ? "#24ffffff" : "transparent"
        opacity: enabled ? 1 : 0.45
        scale: hit.pressed ? 0.92 : hit.containsMouse ? 1.06 : 1
        Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        Accessible.name: label
        Accessible.role: Accessible.Button
        Accessible.onPressAction: activate()
        activeFocusOnTab: true
        Keys.onReturnPressed: activate()
        onKindChanged: glyph.requestPaint()
        Canvas {
            id: glyph
            anchors.centerIn: parent
            width: Math.round(button.width * 0.48)
            height: width
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                ctx.scale(width / 32, height / 32)
                ctx.fillStyle = button.primary ? "#13131b" : "#ffffff"
                if (button.kind === "pause") {
                    ctx.fillRect(7, 5, 6, 22)
                    ctx.fillRect(19, 5, 6, 22)
                    return
                }
                if (button.kind === "previous") {
                    ctx.translate(32, 0)
                    ctx.scale(-1, 1)
                }
                if (!button.primary) ctx.fillRect(24, 6, 3, 20)
                const left = button.primary ? 8 : 5
                ctx.beginPath()
                ctx.moveTo(left, 5)
                ctx.lineTo(button.primary ? 27 : 22, 16)
                ctx.lineTo(left, 27)
                ctx.closePath()
                ctx.fill()
            }
        }
        MouseArea {
            id: hit
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.activate()
        }
    }
}
