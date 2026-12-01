import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"
import "../sidebar"

// Panel de resultados del buscador. Se despliega desde la barra, justo
// debajo de la caja de búsqueda, con la misma forma que el resto de paneles
// (esquinas cóncavas, DropReveal y blur del compositor).
Scope {
    id: root

    Variants {
        model: UIState.realScreens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: UIState.launcherOpen || panel.progress > 0.001
            color: "transparent"
            WlrLayershell.namespace: "qs-launcher"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            readonly property real panelTotalW: Math.ceil(panel.baseW * 1.04) + panel.cr * 2
            readonly property real anchorX: UIState.launcherAnchorX > 0
                ? UIState.launcherAnchorX : modelData.width / 2

            // Ventana ajustada al panel para no bloquear la barra ni el
            // capturador de clics externos.
            anchors.top: true; anchors.left: true
            margins.top: 60
            margins.left: Math.max(10, Math.min(modelData.width - panelTotalW - 10,
                                                anchorX - panelTotalW / 2))
            implicitWidth: panelTotalW
            implicitHeight: Math.ceil(panel.fullH * 1.07)

            DropReveal {
                target: panel
                open: UIState.launcherOpen
                closeMs: 90
            }

            Item {
                id: panel

                readonly property real cr: 22
                readonly property real baseW: 520
                readonly property real fullH: contentCol.implicitHeight + 28

                property real progress: 0

                x: (parent.width - width) / 2
                y: 0
                width: baseW * (0.55 + 0.45 * progress)
                height: Math.max(0, fullH * progress)

                // Aletas exteriores: el panel se une a la barra por ambos lados.
                ConcaveCorner {
                    x: -r + 0.6
                    y: 0
                    r: Math.min(panel.cr * panel.progress, panel.height)
                    color: Theme.bgShell
                }
                ConcaveCorner {
                    x: panel.width - 0.6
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
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.topMargin: 14
                        width: panel.baseW - 28
                        spacing: 8
                        opacity: Math.max(0, Math.min(1, (panel.progress - 0.3) / 0.7))

                        // ── Resultados: lista fija, compacta y con scroll ──
                        ListView {
                            id: resultsList
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(contentHeight, 336)
                            clip: true
                            spacing: 4
                            boundsBehavior: Flickable.StopAtBounds
                            flickableDirection: Flickable.VerticalFlick
                            model: LauncherState.results

                            Connections {
                                target: LauncherState
                                function onSelectedIndexChanged() {
                                    if (LauncherState.selectedIndex >= 0 && LauncherState.selectedIndex < resultsList.count)
                                        resultsList.positionViewAtIndex(LauncherState.selectedIndex, ListView.Contain)
                                }
                                function onQueryChanged() {
                                    if (resultsList.count > 0)
                                        resultsList.positionViewAtIndex(0, ListView.Beginning)
                                }
                            }

                            delegate: Rectangle {
                                id: row
                                required property var modelData
                                required property int index
                                readonly property bool isSel: index === LauncherState.selectedIndex

                                property real jellyX: 1
                                property real jellyY: 1

                                width: resultsList.width
                                height: 46
                                radius: Theme.radiusMd
                                color: isSel
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)
                                    : (rowMa.containsMouse ? Theme.bgCardHover : Theme.tintSoft)
                                border.color: isSel ? Theme.borderFocus : "transparent"
                                border.width: 1

                                transform: Scale {
                                    origin.x: row.width / 2
                                    origin.y: row.height / 2
                                    xScale: row.jellyX
                                    yScale: row.jellyY
                                }

                                RowLayout {
                                    anchors {
                                        fill: parent
                                        leftMargin: 12
                                        rightMargin: 12
                                    }
                                    spacing: 10

                                    Image {
                                        visible: (modelData.icon || "") !== ""
                                        source: modelData.icon || ""
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    Text {
                                        visible: (modelData.icon || "") === ""
                                        text: modelData.glyph || "󰣆"
                                        color: Theme.accent
                                        font.family: Theme.font
                                        font.pixelSize: 18
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0
                                        Layout.alignment: Qt.AlignVCenter

                                        Text {
                                            text: modelData.name || ""
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 12
                                            font.bold: true
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                            Layout.fillWidth: true
                                        }
                                        Text {
                                            visible: (modelData.desc || "") !== ""
                                            text: modelData.desc || ""
                                            color: Theme.fgDim
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                            Layout.fillWidth: true
                                        }
                                    }
                                }

                                GummyMouseArea {
                                    id: rowMa
                                    anchors.fill: parent
                                    intensity: 0.6
                                    onEntered: LauncherState.selectedIndex = index
                                    onClicked: LauncherState.activateIndex(index)
                                }
                            }
                        }

                        // ── Pie de atajos ──
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            spacing: 14
                            Text { text: "↑↓ Navegar"; color: Theme.fgMute; font.family: Theme.font; font.pixelSize: 9 }
                            Text { text: "↵ Ejecutar"; color: Theme.fgMute; font.family: Theme.font; font.pixelSize: 9 }
                            Item { Layout.fillWidth: true }
                            Text { text: "= Calc   > Bash   ? Web"; color: Theme.iris; font.family: Theme.font; font.pixelSize: 9 }
                        }
                    }
                }
            }
        }
    }
}
