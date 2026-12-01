import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"
import "../sidebar"

// Portapapeles: panel desplegable bajo su icono de la barra.
// Dos carruseles verticales independientes (textos e imágenes) con el mismo
// lenguaje que el selector de fondos del sidebar: tarjeta central grande,
// vecinas arriba/abajo y navegación con la rueda. Búsqueda y fijados sobre
// cliphist.
Scope {
    id: root

    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: UIState.clipboardOpen || panel.progress > 0.001
            color: "transparent"
            WlrLayershell.namespace: "qs-clipboard"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            // Ventana ajustada al panel para no bloquear barra ni otros paneles.
            anchors.top: true; anchors.left: true
            margins.top: 60
            margins.left: panel.windowX + panel.baseW - Math.ceil(panel.baseW * 1.04) - panel.cr
            implicitWidth: Math.ceil(panel.baseW * 1.04) + panel.cr * 2
            implicitHeight: Math.ceil(panel.fullH * 1.07)

            readonly property string query: search.text.trim().toLowerCase()

            // Pestaña activa: 0 = textos, 1 = imágenes. Solo se muestra un
            // carrusel a la vez, lo que mantiene el panel compacto.
            property int activeTab: 0

            // Fijados primero y después el historial. Los fijados se excluyen
            // del historial para que no salgan duplicados. Dentro de cada
            // grupo se conserva el orden de cliphist: más nuevo → más antiguo.
            readonly property var rows: {
                const q = win.query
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
                               text: p.text || "", path: p.path || "" })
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
                UIState.clipboardOpen = false
            }

            DropReveal {
                target: panel
                open: UIState.clipboardOpen
                closeMs: 90
            }

            Item {
                id: panel

                readonly property real cr: 22
                readonly property real baseW: 420
                readonly property real fullH: Math.min(400, win.modelData.height - 70)

                property real progress: 0

                // Bajo su icono: el borde derecho del panel queda alineado con
                // el icono, sin salirse de la pantalla.
                readonly property real windowX: Math.max(12,
                    Math.min(UIState.clipboardIconX + UIState.clipboardIconW - 10 - baseW,
                             win.modelData.width - baseW - 34))

                x: parent.width - width - cr
                y: 0
                width: baseW * (0.55 + 0.45 * progress)
                height: Math.max(0, fullH * progress)

                // Aletas exteriores: el panel se une a la barra por ambos lados.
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
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 14
                        anchors.rightMargin: 14
                        width: panel.baseW - 28
                        height: panel.fullH - 28
                        spacing: 10
                        opacity: Math.max(0, Math.min(1, (panel.progress - 0.3) / 0.7))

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
                                color: closeMa.containsMouse ? Theme.bgCardHover : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    color: Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 13
                                }
                                MouseArea {
                                    id: closeMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: UIState.clipboardOpen = false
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

                                        Keys.onEscapePressed: UIState.clipboardOpen = false
                                        Keys.onUpPressed: win.activeCarousel().navV(-1)
                                        Keys.onDownPressed: win.activeCarousel().navV(1)
                                        Keys.onTabPressed: win.activeTab = win.activeTab === 0 ? 1 : 0
                                        Keys.onReturnPressed: win.activate(win.activeCarousel().current)
                                        Keys.onEnterPressed: win.activate(win.activeCarousel().current)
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
                                        { label: "Textos", count: win.textRows.length },
                                        { label: "Imágenes", count: win.imageRows.length }
                                    ]

                                    Rectangle {
                                        required property var modelData
                                        required property int index

                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: Theme.radiusSm
                                        color: win.activeTab === index
                                            ? Theme.bgCardHover : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label + "  " + modelData.count
                                            color: win.activeTab === index
                                                ? Theme.fg : Theme.fgMute
                                            font.family: Theme.font
                                            font.pixelSize: 12
                                            font.bold: win.activeTab === index
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: win.activeTab = index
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
                                visible: win.activeTab === 0
                                anchors.fill: parent
                                anchors.margins: 6
                                items: win.textRows
                                centerW: 320
                                centerH: 124
                                neighborW: 290
                                neighborH: 58
                                offset: 100
                            }

                            ClipCarousel {
                                id: imageCarousel
                                visible: win.activeTab === 1
                                anchors.fill: parent
                                anchors.margins: 6
                                items: win.imageRows
                                centerW: 300
                                centerH: 172
                                neighborW: 260
                                neighborH: 58
                                offset: 112
                            }
                        }
                    }
                }
            }

            Shortcut {
                sequence: "Escape"
                onActivated: UIState.clipboardOpen = false
            }

            onVisibleChanged: {
                if (visible && UIState.clipboardOpen) {
                    search.text = ""
                    win.activeTab = 0
                    textCarousel.index = 0
                    imageCarousel.index = 0
                    Clipboard.refresh()
                    Qt.callLater(() => search.forceActiveFocus())
                }
            }
        }
    }
}
