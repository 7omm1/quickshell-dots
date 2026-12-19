import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"
import "../sidebar"

// Panel de alertas que cuelga de la barra (misma forma que BatteryPanel:
// esquina cóncava + DropReveal). Lista, filtra y expande cada alerta.
Scope {
    id: sc

    readonly property var filteredAlerts: AlertCenter.filter === "important"
        ? AlertCenter.alerts.filter(a => a.severity === "critical")
        : AlertCenter.alerts

    function sevColor(severity) {
        if (severity === "critical") return Theme.rose
        return Theme.foam
    }

    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: AlertCenter.open || panel.progress > 0.001
            color: "transparent"
            WlrLayershell.namespace: "qs-alert-panel"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            // Ventana ajustada al panel para no bloquear barra ni otros paneles.
            anchors.top: true; anchors.left: true
            margins.top: 60
            margins.left: Math.max(0, Math.min(win.modelData.width
                - (Math.ceil(panel.baseW * 1.04) + panel.cr * 2),
                panel.centerX - (Math.ceil(panel.baseW * 1.04) + panel.cr * 2) / 2))
            implicitWidth: Math.ceil(panel.baseW * 1.04) + panel.cr * 2
            implicitHeight: win.modelData.height - Theme.barH - 20

            // Al abrirse toma el foco para que ESC funcione de inmediato.
            onVisibleChanged: if (visible) Qt.callLater(function() { panel.forceActiveFocus() })

            DropReveal {
                target: panel
                open: AlertCenter.open
                closeMs: 90
            }

            Shortcut {
                sequence: "Escape"
                onActivated: AlertCenter.hide()
            }

            MouseArea {
                x: 0
                y: panel.height
                width: parent.width
                height: Math.max(0, parent.height - panel.height)
                onClicked: UIState.closeAll()
            }

            Item {
                id: panel

                readonly property real cr: 22
                readonly property real edgeGap: 10
                readonly property real baseW: 400
                readonly property real fullH: Math.min(win.modelData.height - Theme.barH - 20,
                                                         contentCol.implicitHeight + 28)
                readonly property real centerX: AlertCenter.capsuleCX > 0
                    ? AlertCenter.capsuleCX : win.modelData.width / 2
                readonly property real windowX: Math.max(edgeGap, Math.min(win.modelData.width - width - edgeGap,
                                                                     centerX - width / 2))

                property real progress: 0

                x: (parent.width - width) / 2
                y: 0
                width: baseW * (0.55 + 0.45 * progress)
                height: Math.max(0, fullH * progress)

                // Suaviza el crecimiento al expandir una alerta o cambiar filtro
                Behavior on height {
                    enabled: panel.progress === 1
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }

                // Aletas cóncavas a ambos lados: el panel cae centrado bajo el
                // carrusel, así que necesita las dos esquinas exteriores.
                ConcaveCorner {
                    x: -r
                    y: 0
                    r: Math.min(panel.cr * panel.progress, panel.height)
                    color: Theme.bgShell
                }
                ConcaveCorner {
                    x: panel.width
                    y: 0
                    mirror: true
                    r: Math.min(panel.cr * panel.progress, panel.height)
                    color: Theme.bgShell
                }

                Item {
                    id: body
                    anchors.fill: parent
                    clip: true

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.bgShell
                        topLeftRadius: 0
                        topRightRadius: 0
                        bottomLeftRadius: panel.cr * panel.progress
                        bottomRightRadius: panel.cr * panel.progress
                    }

                    ColumnLayout {
                        id: contentCol
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 14
                        anchors.rightMargin: 14
                        width: panel.baseW - 28
                        spacing: 10
                        opacity: Math.max(0, Math.min(1, (panel.progress - 0.3) / 0.7))

                        // ── Pestañas + acciones ──
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: [
                                    { key: "all",       label: "Todas",       n: AlertCenter.count },
                                    { key: "important", label: "Importantes", n: AlertCenter.importantCount }
                                ]

                                delegate: Rectangle {
                                    property real jellyX: 1
                                    property real jellyY: 1
                                    id: chip
                                    required property var modelData
                                    readonly property bool active: AlertCenter.filter === modelData.key

                                    implicitWidth: chipRow.implicitWidth + 20
                                    implicitHeight: 26
                                    radius: 13
                                    color: active
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                                        : (chipMa.containsMouse ? Theme.bgCardHover : Theme.bgCard)
                                    border.width: 1
                                    border.color: Theme.borderCard
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on border.color { ColorAnimation { duration: 140 } }

                                    transform: Scale {
                                        origin.x: chip.width / 2
                                        origin.y: chip.height / 2
                                        xScale: chip.jellyX
                                        yScale: chip.jellyY
                                    }

                                    RowLayout {
                                        id: chipRow
                                        anchors.centerIn: parent
                                        spacing: 5

                                        Text {
                                            text: modelData.label
                                            color: active ? Theme.accent : Theme.fgDim
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                            font.bold: true
                                        }
                                        Text {
                                            text: modelData.n
                                            color: active ? Theme.accent : Theme.fgMute
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            font.bold: true
                                        }
                                    }

                                    GummyMouseArea {
                                        id: chipMa
                                        anchors.fill: parent
                                        onClicked: AlertCenter.filter = modelData.key
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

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

                            // Cerrar
                            Rectangle {
                                property real jellyX: 1
                                property real jellyY: 1
                                id: closeBtn
                                width: 30; height: 30; radius: 10
                                color: closeMa.containsMouse
                                    ? Theme.tintHover : "transparent"
                                Behavior on color { ColorAnimation { duration: 140 } }

                                transform: Scale {
                                    origin.x: closeBtn.width / 2
                                    origin.y: closeBtn.height / 2
                                    xScale: closeBtn.jellyX
                                    yScale: closeBtn.jellyY
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    color: Theme.fgDim
                                    font.family: Theme.font
                                    font.pixelSize: 13
                                }
                                GummyMouseArea {
                                    id: closeMa
                                    anchors.fill: parent
                                    onClicked: AlertCenter.hide()
                                }
                            }
                        }

                        // ── Lista de alertas ──
                        Flickable {
                            id: listFlick
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(alertsCol.implicitHeight,
                                listFlick.firstThreeHeight, Math.max(0, win.modelData.height - Theme.barH - 110))
                            readonly property real firstThreeHeight: {
                                let height = 0
                                for (let i = 0; i < Math.min(3, cards.count); i++) {
                                    const card = cards.itemAt(i)
                                    if (card) height += card.height
                                }
                                return height + Math.max(0, Math.min(3, cards.count) - 1) * alertsCol.spacing
                            }
                            contentHeight: alertsCol.implicitHeight
                            contentWidth: width
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            visible: sc.filteredAlerts.length > 0

                            Column {
                                id: alertsCol
                                width: listFlick.width
                                spacing: 8

                                Repeater {
                                    id: cards
                                    model: sc.filteredAlerts

                                    delegate: Rectangle {
                                        property real jellyX: 1
                                        property real jellyY: 1
                                        id: card
                                        required property var modelData
                                        readonly property bool expanded: AlertCenter.expandedId === modelData.id
                                        readonly property color sev: sc.sevColor(modelData.severity)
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
                            implicitHeight: 150
                            visible: sc.filteredAlerts.length === 0

                            ColumnLayout {
                                anchors.centerIn: parent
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
                                    text: AlertCenter.filter === "important"
                                        ? "Sin alertas importantes"
                                        : "Sin alertas por ahora"
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
