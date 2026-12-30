import QtQuick
import QtQuick.Layouts
import "../services"

ColumnLayout {
    id: panel

    spacing: 10

    readonly property string query: search.text.trim().toLowerCase()

    // Pestaña activa: 0 = textos, 1 = imágenes. Solo se muestra un
    // carrusel a la vez, lo que mantiene el panel compacto.
    property int activeTab: 0

    // Fijados primero y después el historial. Los fijados se excluyen
    // del historial para que no salgan duplicados. Dentro de cada
    // grupo se conserva el orden de cliphist: más nuevo → más antiguo.
    readonly property var rows: {
        const q = panel.query
        const out = []
        const match = (text, kind) => {
            if (q === "") return true
            if (kind === "image" && (q === "imagen" || q === "image" || q === "img"))
                return true
            return String(text || "").toLowerCase().indexOf(q) !== -1
        }

        const pins = Clipboard.pins || []
        for (let i = 0; i < pins.length; i++) {
            const p = pins[i]
            if (!match(p.text, p.kind)) continue
            out.push({ type: "pin", key: p.key, kind: p.kind,
                       text: p.text || "", path: p.path || "", sourceId: p.sourceId })
        }

        const items = Clipboard.items || []
        for (let i = 0; i < items.length; i++) {
            const it = items[i]
            if (Clipboard.isPinned(it)) continue
            if (!match(it.text, it.kind)) continue
            out.push({ type: "hist", id: it.id, kind: it.kind,
                       text: it.text || "", path: it.path || "" })
        }
        return out
    }

    readonly property var textRows: rows.filter(r => r.kind !== "image")
    readonly property var imageRows: rows.filter(r => r.kind === "image")

    function activeCarousel() {
        return activeTab === 0 ? textCarousel : imageCarousel
    }

    function activate(row) {
        if (!row) return
        Clipboard.copyEntry(row)
        UIState.closeClipboard()
    }

    onEnabledChanged: {
        if (!enabled || !UIState.clipboardOpen) return
        search.text = ""
        activeTab = 0
        textCarousel.index = 0
        imageCarousel.index = 0
        Clipboard.refresh()
        Qt.callLater(function() {
            if (panel.enabled && UIState.clipboardOpen) search.forceActiveFocus()
        })
    }

    // ── Único título ─────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Text {
            Layout.fillWidth: true
            text: "Portapapeles"
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 15
            font.bold: true
        }

        Rectangle {
            width: 28; height: 28; radius: 9
            color: clearMa.containsMouse ? Theme.bgCardHover : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: panel.activeTab === 0 ? "Borrar historial de textos" : "Borrar historial de imágenes"

            Text {
                anchors.centerIn: parent
                text: "󰆴"
                color: Theme.rose
                font.family: Theme.font
                font.pixelSize: 13
            }
            MouseArea {
                id: clearMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Clipboard.clearKind(panel.activeTab === 0 ? "text" : "image")
            }
        }

        Rectangle {
            width: 28; height: 28; radius: 9
            color: closeMa.containsMouse ? Theme.bgCardHover : "transparent"

            Text {
                anchors.centerIn: parent
                text: "󰅖"
                color: closeMa.containsMouse ? Theme.accent : Theme.fgMute
                font.family: Theme.font
                font.pixelSize: 13
            }
            MouseArea {
                id: closeMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: UIState.closeClipboard()
            }
        }
    }

    // ── Búsqueda ─────────────────────────────────────
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 40
        color: Theme.bgInput
        radius: Theme.radiusMd
        border.color: search.activeFocus ? Theme.accent : Theme.borderCard
        border.width: 1

        RowLayout {
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            spacing: 10

            Text {
                text: "󰍉"
                color: Theme.accent
                font.family: Theme.font
                font.pixelSize: 15
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: search.text.length === 0
                    text: "Buscar"
                    color: Theme.fgSubtle
                    font.family: Theme.font
                    font.pixelSize: 13
                }

                TextInput {
                    id: search
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 13
                    selectByMouse: true
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.onAccent

                    onTextChanged: {
                        textCarousel.index = 0
                        imageCarousel.index = 0
                    }

                    Keys.onEscapePressed: UIState.closeClipboard()
                    Keys.onUpPressed: panel.activeCarousel().navV(-1)
                    Keys.onDownPressed: panel.activeCarousel().navV(1)
                    Keys.onTabPressed: panel.activeTab = panel.activeTab === 0 ? 1 : 0
                    Keys.onReturnPressed: panel.activate(panel.activeCarousel().current)
                    Keys.onEnterPressed: panel.activate(panel.activeCarousel().current)
                }
            }
        }
    }

    // ── Pestañas Textos | Imágenes ───────────────────
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 34
        radius: Theme.radiusMd
        color: Theme.bgInput
        border.width: 1
        border.color: Theme.borderCard

        RowLayout {
            anchors.fill: parent
            anchors.margins: 3
            spacing: 3

            Repeater {
                model: [
                    { label: "Textos", count: panel.textRows.length },
                    { label: "Imágenes", count: panel.imageRows.length }
                ]

                Rectangle {
                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Theme.radiusSm
                    color: panel.activeTab === index
                        ? Theme.bgCardHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label + "  " + modelData.count
                        color: panel.activeTab === index || tabMa.containsMouse
                            ? Theme.accent : Theme.fgMute
                        font.family: Theme.font
                        font.pixelSize: 12
                        font.bold: panel.activeTab === index
                    }

                    MouseArea {
                        id: tabMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.activeTab = index
                    }
                }
            }
        }
    }

    // ── Carrusel de la pestaña activa ────────────────
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: Theme.radiusMd
        color: Theme.bgInput
        border.width: 1
        border.color: Theme.borderCard
        clip: true

        ClipCarousel {
            id: textCarousel
            visible: panel.activeTab === 0
            anchors.fill: parent
            anchors.margins: 6
            items: panel.textRows
            centerW: Math.min(320, width)
            centerH: 124
            neighborW: Math.min(290, width)
            neighborH: 58
            offset: 100
        }

        ClipCarousel {
            id: imageCarousel
            visible: panel.activeTab === 1
            anchors.fill: parent
            anchors.margins: 6
            items: panel.imageRows
            centerW: Math.min(300, width)
            centerH: 172
            neighborW: Math.min(260, width)
            neighborH: 58
            offset: 112
        }
    }
}
