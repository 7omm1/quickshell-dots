import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import "../services"
import "../sidebar"

Scope {
    id: root

    Variants {
        model: UIState.realScreens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property bool selected: UIState.launcherOpen && UIState.launcherBottomScreen === modelData
            visible: selected || panel.progress > 0.001
            color: "transparent"
            WlrLayershell.namespace: "qs-launcher"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: win.selected
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            readonly property real panelTotalW: Math.ceil(panel.baseW * 1.04) + panel.shoulderSize * 2 + 48

            // Ventana ajustada al panel para no bloquear la barra ni el
            // capturador de clics externos.
            anchors.bottom: true; anchors.left: true
            margins.bottom: 10
            margins.left: Math.max(10, Math.min(modelData.width - panelTotalW - 10,
                                                modelData.width / 2 - panelTotalW / 2))
            implicitWidth: panelTotalW
            // Altura fija: el panel anima dentro de la superficie sin forzar
            // un redimensionado Wayland en cada frame.
            implicitHeight: win.modelData.height - Theme.barH - 20

            DropReveal {
                target: panel
                open: win.selected
            }

            // Clic en la zona transparente bajo el panel = cerrar el buscador.
            MouseArea {
                x: 0
                y: 0
                width: parent.width
                height: Math.max(0, parent.height - panel.height)
                onClicked: LauncherState.hide()
            }

            Item {
                id: panel

                readonly property real cr: 22
                readonly property real shoulderSize: 44
                readonly property real baseW: LauncherState.panelWidth
                readonly property real fullH: contentCol.implicitHeight + 28

                property real progress: 0
                onProgressChanged: {
                    if (progress <= 0 && UIState.launcherBottomScreen === win.modelData)
                        LauncherState.finishClose()
                }

                HoverHandler {
                    id: panelHover
                    enabled: win.selected
                    margin: 10
                    onHoveredChanged: {
                        if (hovered) closeOnLeave.stop()
                        else if (win.selected) closeOnLeave.restart()
                    }
                }

                Timer {
                    id: closeOnLeave
                    interval: 350
                    onTriggered: {
                        if (win.selected && UIState.launcherHoverManaged && !LauncherState.query && !panelHover.hovered && !UIState.launcherBottomTriggerHovered) LauncherState.hide()
                    }
                }

                Connections {
                    target: LauncherState
                    function onQueryChanged() {
                        if (!win.selected) return
                        if (LauncherState.query) closeOnLeave.stop()
                        else if (!panelHover.hovered && !UIState.launcherBottomTriggerHovered)
                            closeOnLeave.restart()
                    }
                }

                Connections {
                    target: UIState
                    function onLauncherBottomTriggerHoveredChanged() {
                        if (!win.selected || !UIState.launcherHoverManaged) return
                        if (UIState.launcherBottomTriggerHovered) closeOnLeave.stop()
                        else if (!panelHover.hovered) closeOnLeave.restart()
                    }
                }

                Timer {
                    id: focusInput
                    interval: 50
                    onTriggered: if (win.selected) bottomInput.forceActiveFocus()
                }

                Connections {
                    target: win
                    function onSelectedChanged() {
                        if (win.selected) {
                            if (UIState.launcherHoverManaged) closeOnLeave.restart()
                            focusInput.restart()
                        } else {
                            closeOnLeave.stop()
                            focusInput.stop()
                            if (panel.progress <= 0 && UIState.launcherBottomScreen === win.modelData)
                                LauncherState.finishClose()
                        }
                    }
                }

                x: (parent.width - width) / 2
                y: parent.height - height
                width: baseW * (0.55 + 0.45 * progress)
                height: Math.max(0, fullH * progress)

                Shape {
                    id: background
                    visible: false
                    readonly property real shoulder: Math.min(panel.shoulderSize * panel.progress, panel.height)
                    readonly property real corner: Math.min(panel.cr * panel.progress, panel.width / 2, panel.height / 2)
                    x: -shoulder
                    width: panel.width + shoulder * 2
                    height: panel.height
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: Theme.bgShell
                        strokeWidth: 0
                        startX: 0; startY: 0
                        PathLine { x: background.width; y: 0 }
                        PathArc { x: background.width - background.shoulder; y: background.shoulder; radiusX: background.shoulder; radiusY: background.shoulder; direction: PathArc.Counterclockwise }
                        PathLine { x: background.width - background.shoulder; y: background.height - background.corner }
                        PathArc { x: background.width - background.shoulder - background.corner; y: background.height; radiusX: background.corner; radiusY: background.corner; direction: PathArc.Clockwise }
                        PathLine { x: background.shoulder + background.corner; y: background.height }
                        PathArc { x: background.shoulder; y: background.height - background.corner; radiusX: background.corner; radiusY: background.corner; direction: PathArc.Clockwise }
                        PathLine { x: background.shoulder; y: background.shoulder }
                        PathArc { x: 0; y: 0; radiusX: background.shoulder; radiusY: background.shoulder; direction: PathArc.Counterclockwise }
                    }
                }

                MultiEffect {
                    anchors.fill: background
                    source: background
                    visible: true
                    shadowEnabled: true
                    shadowColor: "#99000000"
                    shadowBlur: 0.8
                    shadowVerticalOffset: -3
                    autoPaddingEnabled: true
                    rotation: 180
                }

                Item {
                    id: body
                    anchors.fill: parent
                    clip: true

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
                            Layout.preferredHeight: Math.max(64, Math.min(contentHeight + topMargin + bottomMargin, 220))
                            // Margen vertical para que el rebote no se recorte
                            // contra el clip de la lista.
                            topMargin: 4
                            bottomMargin: 4
                            clip: true
                            spacing: 4
                            boundsBehavior: Flickable.StopAtBounds
                            flickableDirection: Flickable.VerticalFlick
                            model: resultsModel

                            ListModel { id: resultsModel }

                            function syncResults() {
                                const results = LauncherState.results
                                for (let i = 0; i < results.length; i++) {
                                    const result = results[i]
                                    const name = result.name || ""
                                    const icon = result.icon || ""
                                    const glyph = result.glyph || ""
                                    let match = -1
                                    for (let j = i; j < resultsModel.count; j++) {
                                        const existing = resultsModel.get(j)
                                        if (existing.name === name && existing.icon === icon && existing.glyph === glyph) {
                                            match = j
                                            break
                                        }
                                    }
                                    if (match < 0)
                                        resultsModel.insert(i, { name: name, icon: icon, glyph: glyph })
                                    else if (match !== i)
                                        resultsModel.move(match, i, 1)
                                }
                                if (resultsModel.count > results.length)
                                    resultsModel.remove(results.length, resultsModel.count - results.length)
                            }

                            Component.onCompleted: syncResults()

                            displaced: Transition {
                                NumberAnimation { properties: "y"; duration: 180; easing.type: Easing.OutCubic }
                            }

                            Connections {
                                target: LauncherState
                                function onResultsChanged() { resultsList.syncResults() }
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
                                required property string name
                                required property string icon
                                required property string glyph
                                required property int index
                                width: resultsList.width
                                height: 40
                                property real entrance: 0
                                opacity: entrance
                                transform: Translate { y: (1 - rowWrap.entrance) * 8 }

                                NumberAnimation {
                                    id: resultEntrance
                                    target: rowWrap
                                    property: "entrance"
                                    to: 1
                                    duration: 180
                                    easing.type: Easing.OutCubic
                                }
                                Component.onCompleted: resultEntrance.start()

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

                                            readonly property string iconSrc: rowWrap.icon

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
                                                text: rowWrap.glyph || "󰣆"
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
                                                text: rowWrap.name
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

                        Rectangle {
                            visible: true
                            Layout.fillWidth: true
                            Layout.preferredHeight: visible ? 38 : 0
                            radius: Theme.radiusMd
                            color: Theme.bgCard
                            border.color: Theme.borderFocus
                            TextInput {
                                id: bottomInput
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 12
                                selectByMouse: true
                                clip: true
                                onTextEdited: LauncherState.query = text
                                Keys.onEscapePressed: LauncherState.hide()
                                Keys.onDownPressed: LauncherState.move(1)
                                Keys.onUpPressed: LauncherState.move(-1)
                                Keys.onTabPressed: LauncherState.move(1)
                                Keys.onReturnPressed: LauncherState.activate()
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: !bottomInput.text
                                    text: "󰍉  Buscar aplicaciones"
                                    color: Theme.fgDim
                                    font: bottomInput.font
                                }
                            }
                            Connections {
                                target: LauncherState
                                function onQueryChanged() { if (bottomInput.text !== LauncherState.query) bottomInput.text = LauncherState.query }
                            }
                            Connections {
                                target: UIState
                                function onLauncherOpenChanged() {
                                    if (win.selected)
                                        Qt.callLater(function() { if (win.selected) bottomInput.forceActiveFocus() })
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
