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

            // El panel también forma parte del grupo que conserva el foco:
            // así los clics en los resultados no se interpretan como un clic
            // fuera del buscador.
            Component.onCompleted: UIState.addLauncherFocusWindow(win)
            Component.onDestruction: UIState.removeLauncherFocusWindow(win)

            readonly property real panelTotalW: Math.ceil(panel.baseW * 1.04) + panel.cr * 2
            readonly property real anchorX: UIState.launcherAnchorX > 0
                ? UIState.launcherAnchorX : modelData.width / 2

            // Ventana ajustada al panel para no bloquear la barra ni el
            // capturador de clics externos.
            anchors.top: true; anchors.left: true
            margins.top: Theme.barHeight
            margins.left: Math.max(10, Math.min(modelData.width - panelTotalW - 10,
                                                anchorX - panelTotalW / 2))
            implicitWidth: panelTotalW
            // Altura fija: el panel anima dentro de la superficie sin forzar
            // un redimensionado Wayland en cada frame.
            implicitHeight: win.modelData.height - Theme.barH - 20

            DropReveal {
                target: panel
                open: UIState.launcherOpen
            }

            // Clic en la zona transparente bajo el panel = cerrar el buscador.
            MouseArea {
                x: 0
                y: panel.height
                width: parent.width
                height: Math.max(0, parent.height - panel.height)
                onClicked: LauncherState.hide()
            }

            Item {
                id: panel

                readonly property real cr: 22
                readonly property real baseW: 380
                readonly property real fullH: contentCol.implicitHeight + 28

                property real progress: 0

                x: (parent.width - width) / 2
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
                            Layout.preferredHeight: Math.max(64, Math.min(contentHeight + topMargin + bottomMargin, 336))
                            // Margen vertical para que el rebote no se recorte
                            // contra el clip de la lista.
                            topMargin: 4
                            bottomMargin: 4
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

                            delegate: Item {
                                id: rowWrap
                                required property var modelData
                                required property int index
                                width: resultsList.width
                                height: 40

                                Rectangle {
                                    id: row
                                    readonly property bool isSel: rowWrap.index === LauncherState.selectedIndex

                                    property real jellyX: 1
                                    property real jellyY: 1

                                    // Margen simétrico real dentro del delegate para
                                    // que el rebote no se recorte por ningún lado.
                                    x: 10
                                    width: parent.width - 20
                                    height: parent.height
                                    radius: Theme.radiusMd
                                    color: isSel
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)
                                        : (rowMa.containsMouse
                                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10)
                                            : Theme.tintSoft)
                                    border.color: isSel
                                        ? Theme.borderFocus
                                        : (rowMa.containsMouse
                                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.30)
                                            : "transparent")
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

                                        // Icono de la aplicación (o glifo para los
                                        // modos calculadora/comando/búsqueda web).
                                        Rectangle {
                                            id: iconBox
                                            Layout.alignment: Qt.AlignVCenter
                                            width: 28
                                            height: 28
                                            radius: Theme.radiusSm
                                            color: Theme.bgSurface

                                            readonly property string iconSrc: modelData.icon || ""

                                            Image {
                                                id: appIcon
                                                anchors.centerIn: parent
                                                // Alinear a píxeles enteros y pedir una
                                                // imagen mayor evita ampliar iconos pequeños.
                                                width: 20
                                                height: 20
                                                sourceSize.width: 64
                                                sourceSize.height: 64
                                                source: iconBox.iconSrc
                                                visible: iconBox.iconSrc !== "" && status === Image.Ready
                                                smooth: true
                                                mipmap: true
                                                fillMode: Image.PreserveAspectFit
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                visible: !appIcon.visible
                                                text: modelData.glyph || "󰣆"
                                                color: Theme.accent
                                                font.family: Theme.font
                                                font.pixelSize: 15
                                            }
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
                                        }
                                    }

                                }

                                GummyMouseArea {
                                    id: rowMa
                                    anchors.fill: row
                                    jellyTarget: row
                                    intensity: 0.5
                                    onEntered: LauncherState.selectedIndex = rowWrap.index
                                    onClicked: LauncherState.activateIndex(rowWrap.index)
                                }
                            }
                        }

                        // ── Pie de atajos ──
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            spacing: 14
                            Item { Layout.fillWidth: true }
                            Text { text: "= Calc   > Bash   ? Web"; color: Theme.iris; font.family: Theme.font; font.pixelSize: 9 }
                        }
                    }
                }
            }
        }
    }
}
