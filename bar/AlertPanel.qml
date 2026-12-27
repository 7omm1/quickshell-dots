import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../services"

ColumnLayout {
    id: panel

    spacing: 10

    required property real heightLimit
    property bool showMore: false

    function sevColor(severity) {
        if (severity === "critical") return Theme.rose
        return Theme.foam
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Item { Layout.fillWidth: true }

        Rectangle {
            id: expandBtn
            property real jellyX: 1
            property real jellyY: 1
            transform: Scale {
                origin.x: expandBtn.width / 2
                origin.y: expandBtn.height / 2
                xScale: expandBtn.jellyX
                yScale: expandBtn.jellyY
            }
            Layout.preferredWidth: 30
            Layout.preferredHeight: 30
            radius: 10
            color: expandMa.containsMouse ? Theme.tintHover : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: panel.showMore ? "Mostrar menos notificaciones" : "Mostrar hasta siete notificaciones"
            Behavior on color { ColorAnimation { duration: 140 } }

            Text {
                anchors.centerIn: parent
                text: panel.showMore ? "󰅀" : "󰅃"
                color: Theme.fgDim
                font.family: Theme.font
                font.pixelSize: 16
            }
            GummyMouseArea {
                id: expandMa
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.showMore = !panel.showMore
            }
        }

        Rectangle {
            id: dndBtn
            property real jellyX: 1
            property real jellyY: 1
            width: 30; height: 30; radius: 10
            color: UIState.dnd ? Theme.accentSoft : (dndMa.containsMouse ? Theme.tintHover : "transparent")
            Accessible.role: Accessible.Button
            Accessible.name: UIState.dnd ? "Desactivar no molestar" : "Activar no molestar"
            Behavior on color { ColorAnimation { duration: 140 } }
            transform: Scale {
                origin.x: dndBtn.width / 2
                origin.y: dndBtn.height / 2
                xScale: dndBtn.jellyX
                yScale: dndBtn.jellyY
            }
            Text {
                anchors.centerIn: parent
                text: UIState.dnd ? "󰂛" : "󰂚"
                color: UIState.dnd ? Theme.accent : Theme.fgDim
                font.family: Theme.font
                font.pixelSize: 16
            }
            GummyMouseArea {
                id: dndMa
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: UIState.toggleDnd()
            }
        }

        // Limpiar todas
        Rectangle {
            property real jellyX: 1
            property real jellyY: 1
            id: clearBtn
            width: 30; height: 30; radius: 10
            opacity: AlertCenter.count > 0 ? 1 : 0.35
            color: clearMa.containsMouse && AlertCenter.count > 0
                ? Qt.rgba(Theme.rose.r, Theme.rose.g, Theme.rose.b, 0.18)
                : "transparent"
            Behavior on color { ColorAnimation { duration: 140 } }

            transform: Scale {
                origin.x: clearBtn.width / 2
                origin.y: clearBtn.height / 2
                xScale: clearBtn.jellyX
                yScale: clearBtn.jellyY
            }

            Text {
                anchors.centerIn: parent
                text: "󰩹"
                color: clearMa.containsMouse && AlertCenter.count > 0
                    ? Theme.rose : Theme.fgDim
                font.family: Theme.font
                font.pixelSize: 14
            }
            GummyMouseArea {
                id: clearMa
                anchors.fill: parent
                enabled: AlertCenter.count > 0
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: AlertCenter.clearAll()
            }
        }

    }

    // ── Lista de alertas ──
    Flickable {
        id: listFlick
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(Math.max(300,
            Math.min(alertsCol.implicitHeight, listFlick.visibleCardsHeight)),
            Math.max(0, panel.heightLimit - 40))
        readonly property real visibleCardsHeight: {
            let height = 0
            for (let i = 0; i < Math.min(panel.showMore ? 7 : 3, cards.count); i++) {
                const card = cards.itemAt(i)
                if (card) height += card.height
            }
            return height + Math.max(0, Math.min(panel.showMore ? 7 : 3, cards.count) - 1) * alertsCol.spacing
        }
        contentHeight: alertsCol.implicitHeight
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        visible: AlertCenter.count > 0
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        onContentHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))
        Timer {
            id: revealTimer
            interval: 330
            onTriggered: {
                for (let i = 0; i < cards.count; i++) {
                    const card = cards.itemAt(i)
                    if (!card || !card.expanded) continue
                    let target = listFlick.contentY
                    if (card.y < target || card.height > listFlick.height)
                        target = card.y
                    else if (card.y + card.height > target + listFlick.height)
                        target = card.y + card.height - listFlick.height
                    listFlick.contentY = Math.max(0, Math.min(target,
                        listFlick.contentHeight - listFlick.height))
                    break
                }
            }
        }
        Connections {
            target: AlertCenter
            function onExpandedIdChanged() {
                revealTimer.stop()
                if (AlertCenter.expandedId !== "") revealTimer.start()
            }
        }

        Column {
            id: alertsCol
            width: listFlick.width
            spacing: 8

            Repeater {
                id: cards
                model: AlertCenter.alerts

                delegate: Rectangle {
                    property real jellyX: 1
                    property real jellyY: 1
                    id: card
                    required property var modelData
                    readonly property bool expanded: AlertCenter.expandedId === modelData.id
                    readonly property color sev: panel.sevColor(modelData.severity)
                    // Algunas aplicaciones envían todo el mensaje como resumen.
                    readonly property bool summaryIsBody: modelData.body.trim() === ""
                    readonly property bool longSummary: modelData.title.length > 60
                        || modelData.title.indexOf("\n") !== -1

                    width: alertsCol.width
                    implicitHeight: cardCol.implicitHeight + 22
                    radius: Theme.radiusLg
                    color: cardMa.containsMouse ? Theme.bgCardHover : Theme.bgCard
                    border.width: 1
                    border.color: expanded
                        ? Qt.rgba(sev.r, sev.g, sev.b, 0.6)
                        : (modelData.severity === "critical"
                            ? Qt.rgba(sev.r, sev.g, sev.b, 0.3)
                            : Theme.borderCard)
                    clip: true

                    Behavior on implicitHeight {
                        NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
                    }
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 160 } }

                    transform: Scale {
                        origin.x: card.width / 2
                        origin.y: card.height / 2
                        xScale: card.jellyX
                        yScale: card.jellyY
                    }

                    GummyMouseArea {
                        id: cardMa
                        anchors.fill: parent
                        intensity: 0.4
                        onClicked: AlertCenter.toggleExpanded(modelData.id)
                    }

                    ColumnLayout {
                        id: cardCol
                        anchors {
                            left: parent.left; right: parent.right; top: parent.top
                            margins: 11; leftMargin: 14
                        }
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            // Franja de severidad, dentro de la tarjeta junto a la campana
                            Rectangle {
                                Layout.preferredWidth: 3
                                Layout.fillHeight: true
                                Layout.maximumHeight: 22
                                radius: 1.5
                                color: card.sev
                                opacity: 0.9
                            }

                            // Campana de severidad (o icono de la app), sin contenedor
                            Image {
                                visible: modelData.appIconPath !== ""
                                source: visible ? modelData.appIconPath : ""
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 20
                            }
                            Text {
                                visible: modelData.appIconPath === ""
                                text: modelData.icon
                                color: card.sev
                                font.family: Theme.font
                                font.pixelSize: 14
                            }

                            Text {
                                Layout.fillWidth: true
                                text: card.summaryIsBody && card.longSummary ? modelData.appName : modelData.title
                                color: modelData.severity === "critical" ? Theme.rose : Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 12
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: modelData.repetitions > 1
                                text: "×" + modelData.repetitions
                                color: card.sev
                                font.family: Theme.font
                                font.pixelSize: 10
                                font.bold: true
                            }

                            Text {
                                text: card.expanded ? "󰅃" : "󰅀"
                                color: Theme.fgMute
                                font.family: Theme.font
                                font.pixelSize: 10
                            }
                        }

                        // Detalle expandido
                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: card.expanded
                            spacing: 8

                            Rectangle {
                                Layout.fillWidth: true
                                height: 1
                                color: Theme.borderSep
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: !card.summaryIsBody
                                text: modelData.title
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 11
                                font.bold: true
                                wrapMode: Text.Wrap
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: card.summaryIsBody || modelData.body !== ""
                                text: card.summaryIsBody ? modelData.title : modelData.body
                                color: Theme.fgDim
                                font.family: Theme.font
                                font.pixelSize: 11
                                wrapMode: Text.Wrap
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: "Recibida a las " + modelData.time
                                    color: Theme.fgDim
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    font.weight: Font.Medium
                                }

                                Rectangle {
                                    property real jellyX: 1
                                    property real jellyY: 1
                                    id: discardBtn
                                    implicitWidth: discardLabel.implicitWidth + 18
                                    implicitHeight: 26
                                    radius: 13
                                    color: discardMa.containsMouse
                                        ? Qt.rgba(Theme.rose.r, Theme.rose.g, Theme.rose.b, 0.2)
                                        : Theme.tint
                                    border.width: 1
                                    border.color: discardMa.containsMouse
                                        ? Qt.rgba(Theme.rose.r, Theme.rose.g, Theme.rose.b, 0.5)
                                        : Theme.borderCard

                                    transform: Scale {
                                        origin.x: discardBtn.width / 2
                                        origin.y: discardBtn.height / 2
                                        xScale: discardBtn.jellyX
                                        yScale: discardBtn.jellyY
                                    }

                                    Text {
                                        id: discardLabel
                                        anchors.centerIn: parent
                                        text: "󰩹 Descartar"
                                        color: discardMa.containsMouse ? Theme.rose : Theme.fgDim
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                        font.bold: true
                                    }

                                    GummyMouseArea {
                                        id: discardMa
                                        anchors.fill: parent
                                        onClicked: AlertCenter.dismiss(modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Estado vacío ──
    Item {
        Layout.fillWidth: true
        implicitHeight: 85
        visible: AlertCenter.count === 0

        ColumnLayout {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -6
            spacing: 6

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "󰂜"
                color: Theme.fgSubtle
                font.family: Theme.font
                font.pixelSize: 26
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Sin alertas por ahora"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true
            }
        }
    }
}
