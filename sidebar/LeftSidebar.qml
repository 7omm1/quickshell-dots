import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../services"

Scope {
    id: root

    // ═══ Mini tarjeta del carrusel vertical (inline component a nivel raíz) ═══
    // Recibe `tab` (el objeto de la página) porque los ids internos del delegate
    // no son visibles desde un componente declarado aquí.
    component WallCardV: Rectangle {
        id: vcard
        property var tab: null
        property string path: ""
        property bool isCenter: false
        property int navDir: 0      // -1 = arriba, 1 = abajo, 0 = centro (aplica)
        property bool mark: false   // este fondo ya está aplicado
        property real cardW: 220
        property real cardH: 100

        readonly property bool isVideo: /\.(mp4|mkv|webm|mov|avi)$/i.test(path)
        property bool thumbFailed: false
        readonly property string thumbPath: (tab && tab.thumbMap && tab.thumbMap[path]) || ""
        function toFileUrl(p) {
            return p ? "file://" + p.split("/").map(encodeURIComponent).join("/") : ""
        }
        readonly property string imgSource: path
            ? toFileUrl((!thumbFailed && thumbPath) ? thumbPath : path) : ""

        width: cardW; height: cardH
        radius: isCenter ? Theme.radiusLg : Theme.radiusMd
        color: Theme.bgSurface
        border.color: isCenter ? Theme.borderFocus : Theme.borderCard
        border.width: 1

        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: vcard.width; height: vcard.height; radius: vcard.radius
            }
        }

        property int front: 0
        property string pendingA: ""
        property string pendingB: ""

        function stashUpdate() {
            const target = vcard.imgSource
            const frontIdx = vcard.front
            const frontImg = frontIdx === 0 ? vimgA : vimgB
            const backImg  = frontIdx === 0 ? vimgB : vimgA
            const frontSrc = frontIdx === 0 ? vcard.pendingA : vcard.pendingB
            const backSrc  = frontIdx === 0 ? vcard.pendingB : vcard.pendingA
            if (frontSrc === target && frontImg.status === Image.Ready) return
            if (backSrc === target) {
                if (backImg.status === Image.Ready) vcard.front = 1 - frontIdx
                return
            }
            if (frontIdx === 0) vcard.pendingB = target
            else vcard.pendingA = target
            backImg.source = target
        }

        function stashReady(idx) {
            if (vcard.front === idx) return
            const src = idx === 0 ? vcard.pendingA : vcard.pendingB
            if (src === vcard.imgSource) vcard.front = idx
        }

        onImgSourceChanged: stashUpdate()

        Image {
            id: vimgA
            anchors.fill: parent
            z: vcard.front === 0 ? 1 : 0
            opacity: vcard.front === 0 ? 1 : 0
            sourceSize.width: vcard.isCenter ? 360 : 220
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            Component.onCompleted: {
                vcard.pendingA = vcard.imgSource
                source = vcard.imgSource
            }
            onStatusChanged: {
                if (status === Image.Ready) vcard.stashReady(0)
                else if (status === Image.Error && !vcard.thumbFailed && vcard.thumbPath) vcard.thumbFailed = true
            }
            Behavior on opacity { NumberAnimation { duration: 55 } }
        }

        Image {
            id: vimgB
            anchors.fill: parent
            z: vcard.front === 1 ? 1 : 0
            opacity: vcard.front === 1 ? 1 : 0
            sourceSize.width: vcard.isCenter ? 360 : 220
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            Component.onCompleted: {
                vcard.pendingB = vcard.imgSource
                source = vcard.imgSource
            }
            onStatusChanged: {
                if (status === Image.Ready) vcard.stashReady(1)
                else if (status === Image.Error && !vcard.thumbFailed && vcard.thumbPath) vcard.thumbFailed = true
            }
            Behavior on opacity { NumberAnimation { duration: 55 } }
        }

        // Gomita al cambiar de contenido
        SequentialAnimation {
            id: vgummy
            NumberAnimation { target: vcard; property: "scale"; to: 1.04; duration: 55; easing.type: Easing.InOutSine }
            NumberAnimation { target: vcard; property: "scale"; to: 1.0; duration: 95; easing.type: Easing.OutCubic }
        }
        onPathChanged: {
            thumbFailed = false
            if (isCenter && !vgummy.running) vgummy.restart()
        }

        // Indicador sutil de video en la esquina superior derecha
        Rectangle {
            visible: vcard.isVideo
            z: 2
            anchors { top: parent.top; right: parent.right; margins: 8 }
            width: 24; height: 24; radius: 12
            color: Qt.rgba(0, 0, 0, 0.55)
            Text {
                anchors.centerIn: parent
                text: "󰕧"
                color: "#ffffff"
                font.family: Theme.font
                font.pixelSize: Theme.fontXs
            }
        }

        Text {
            visible: vcard.isCenter
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 }
            text: vcard.path ? vcard.path.split("/").pop() : ""
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: Theme.fontXs
            font.bold: true
            elide: Text.ElideMiddle
            style: Text.Outline
            styleColor: Theme.shadow
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            // Clic en vecino = navegar; clic en el centro = aplicar
            onClicked: {
                if (!vcard.tab) return
                if (vcard.navDir !== 0) vcard.tab.navV(vcard.navDir)
                else if (typeof vcard.tab.applyCurrent === "function") vcard.tab.applyCurrent()
            }
        }

        // Cinta "FONDO ACTUAL" en el card que ya está de fondo
        Rectangle {
            visible: vcard.isCenter && vcard.mark
            z: 5
            anchors { top: parent.top; left: parent.left; margins: 8 }
            implicitWidth: badgeText.implicitWidth + 16
            implicitHeight: 20
            radius: 10
            color: Theme.accent

            Text {
                id: badgeText
                anchors.centerIn: parent
                text: "● FONDO ACTUAL"
                color: Theme.onAccent
                font.family: Theme.font
                font.pixelSize: 10
                font.bold: true
            }
        }
    }

    Variants {
        model: UIState.realScreens
        PanelWindow {
            id: panelWin
            required property var modelData
            screen: modelData
            visible: false
            color: "transparent"
            WlrLayershell.namespace: "qs-leftsidebar"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            // OnDemand: permite recibir ENTER (Aplicar en la pestaña Wallpaper)
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            // Ventana ajustada al panel para no bloquear barra ni otros paneles.
            anchors.top: true; anchors.left: true
            margins.top: 60
            margins.left: 10
            implicitWidth: Math.ceil(panel.baseW * 1.04) + panel.cr
            // Altura fija (todo el alto disponible). Si la ventana creciera
            // con el contenido, el compositor redimensionaría la superficie en
            // cada frame de las animaciones de clima/paletas y se producirían
            // tirones. La ventana solo se ajusta al ancho del panel.
            implicitHeight: panelWin.modelData.height - Theme.barH - 20

            Timer { id: closeTimer; interval: 350; onTriggered: { if (!LeftSidebarState.visible) panelWin.visible = false } }
            Connections {
                target: LeftSidebarState
                function onVisibleChanged() {
                    if (LeftSidebarState.visible) { panelWin.visible = true; closeTimer.stop() }
                    else { closeTimer.restart() }
                }
            }

            // Cerrar con ESC (la ventana recibe foco al interactuar con ella).
            Shortcut {
                sequence: "Escape"
                onActivated: LeftSidebarState.hide()
            }

            // Zona transparente bajo el panel (la ventana ahora ocupa todo el
            // alto): un clic ahí cierra los paneles, como antes hacía el
            // capturador a pantalla completa.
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
                readonly property real leftGap: 10
                readonly property real baseW: 420
                readonly property real fullH: {
                    // El análisis de naturalidad añade cards dinámicas; deja
                    // margen extra para que ninguna quede recortada abajo.
                    const extra = activeTab === 3 && Translator.styleSuggestions.length > 0 ? 70 : 0
                    return Math.min(panelWin.modelData.height - Theme.barH - 20, col.implicitHeight + 36 + extra)
                }

                property real progress: 0
                // Pestaña activa del sidebar (0 = Música, 1 = Clima, 2 = Wallpaper, 3 = Traductor)
                property int activeTab: 0
                onActiveTabChanged: {
                    if (!LeftSidebarState.visible) return
                    if (activeTab === 2) panel.forceActiveFocus()
                    else if (activeTab === 3) translatorTab.forceInput()
                }

                // ENTER aplica el wallpaper del carrusel (pestaña Wallpaper)
                Keys.onReturnPressed: if (activeTab === 2) wallTab.applyCurrent()
                Keys.onEnterPressed: if (activeTab === 2) wallTab.applyCurrent()

                // Flechas también navegan el carrusel cuando está en su pestaña
                Keys.onUpPressed: if (activeTab === 2) wallTab.navV(-1)
                Keys.onDownPressed: if (activeTab === 2) wallTab.navV(1)

                // Apertura: crece un poco de más y luego vuelve a su tamaño
                SequentialAnimation {
                    id: openAnim
                    NumberAnimation { target: panel; property: "progress"; to: 1.06; duration: 260; easing.type: Easing.OutCubic }
                    NumberAnimation { target: panel; property: "progress"; to: 1.0;  duration: 180; easing.type: Easing.InOutQuad }
                }

                // Cierre: se recoge hacia la barra, sin rebote
                NumberAnimation {
                    id: closeAnim
                    target: panel; property: "progress"
                    to: 0; duration: 240; easing.type: Easing.InCubic
                }

                Connections {
                    target: LeftSidebarState
                    function onVisibleChanged() {
                        if (LeftSidebarState.visible) {
                            closeAnim.stop(); openAnim.restart()
                            panel.forceActiveFocus()
                            if (panel.activeTab === 3) translatorTab.forceInput()
                        } else {
                            openAnim.stop(); closeAnim.restart()
                        }
                    }
                    function onTabRequested(index) { panel.activeTab = index }
                }

                x: 0
                y: 0
                width: baseW * (0.55 + 0.45 * progress)
                height: fullH * progress

                // Aleta cóncava (lado derecho) que une el panel con la barra
                ConcaveCorner {
                    x: panel.width; y: 0
                    mirror: true
                    r: Math.min(panel.cr * panel.progress, panel.height)
                    color: Theme.bgShell
                }

                // Cuerpo: sin borde, lado izquierdo recto, esquinas inferiores redondeadas
                Item {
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

                    Item {
                        anchors.fill: parent
                        opacity: Math.max(0, Math.min(1, (panel.progress - 0.3) / 0.7))

                        ColumnLayout {
                            id: col
                            // ancho final fijo, anclado a la izquierda: el panel lo va revelando
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: 16
                            anchors.topMargin: 20
                            width: panel.baseW - 32
                            spacing: 12

                            // ── Barra de pestañas estilo Firefox (cambia con el mouse) ──
                            Rectangle {
                                id: tabBar
                                Layout.fillWidth: true
                                implicitHeight: 40
                                radius: Theme.radiusLg
                                color: Theme.bgCard
                                border.color: Theme.borderCard
                                border.width: 1

                                property int hoveredTab: -1

                                // Pequeño delay: evita que el cursor que cruza cambie de pestaña
                                Timer {
                                    id: tabHoverTimer
                                    interval: 120
                                    onTriggered: if (tabBar.hoveredTab >= 0) panel.activeTab = tabBar.hoveredTab
                                }

                                RowLayout {
                                    anchors { fill: parent; margins: 5 }
                                    spacing: 5

                                    Repeater {
                                        model: [
                                            { icon: "󰝚", label: "Música" },
                                            { icon: "󰖙", label: "Clima" },
                                            { icon: "󰸉", label: "Wallpaper" },
                                            { icon: "󰗊", label: "Traducir" }
                                        ]
                                        delegate: Item {
                                            id: tabItem
                                            required property int index
                                            required property var modelData
                                            property real jellyX: 1
                                            property real jellyY: 1
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true

                                            transform: Scale {
                                                origin.x: tabItem.width / 2
                                                origin.y: tabItem.height / 2
                                                xScale: tabItem.jellyX
                                                yScale: tabItem.jellyY
                                            }

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: Theme.radiusSm
                                                color: tabItem.index === panel.activeTab ? Theme.accent
                                                     : (tabItem.index === tabBar.hoveredTab ? Theme.bgCardHover : "transparent")
                                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.icon + " " + modelData.label
                                                color: tabItem.index === panel.activeTab ? Theme.onAccent
                                                     : (tabItem.index === tabBar.hoveredTab ? Theme.fg : Theme.fgMute)
                                                font.family: Theme.font
                                                font.pixelSize: 12
                                                font.bold: tabItem.index === panel.activeTab
                                            }

                                            HoverHandler {
                                                onHoveredChanged: {
                                                    if (hovered) {
                                                        tabBar.hoveredTab = tabItem.index
                                                        tabHoverTimer.restart()
                                                    } else if (tabBar.hoveredTab === tabItem.index) {
                                                        tabBar.hoveredTab = -1
                                                        tabHoverTimer.stop()
                                                    }
                                                }
                                            }

                                            GummyMouseArea {
                                                anchors.fill: parent
                                                jellyTarget: tabItem
                                                onClicked: panel.activeTab = tabItem.index
                                            }
                                        }
                                    }
                                }
                            }

                            // ── Pestaña Clima: módulo de clima expandible ──
                            Rectangle {
                                id: weatherCard
                                visible: panel.activeTab === 1
                                property bool expanded: false
                                property real progress: 0
                                Layout.fillWidth: true
                                implicitHeight: 84 + (weatherCol.implicitHeight + 28 - 84) * progress
                                color: wHover.hovered ? Theme.bgCardHover : Theme.bgCard
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                radius: Theme.radiusLg
                                border.color: expanded ? Theme.borderFocus : Theme.borderCard
                                border.width: 1
                                clip: true

                                // Cielo animado, detrás de la información de la tarjeta.
                                Rectangle {
                                    anchors.fill: parent
                                    opacity: 0.42
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: Weather.condition === "storm" ? "#263b62" : Weather.condition === "rain" ? "#294b68" : Weather.condition === "snow" ? "#597489" : "#344d72" }
                                        GradientStop { position: 1.0; color: "transparent" }
                                        orientation: Gradient.Horizontal
                                    }
                                }

                                Item {
                                    id: weatherSky
                                    anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                                    width: 112
                                    clip: true
                                    opacity: 0.58

                                    Item {
                                        id: sunGlow
                                        x: 53; y: 12
                                        width: 39; height: 39
                                        visible: Weather.condition === "sunny" || Weather.condition === "partly"
                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 31; height: 31; radius: width / 2
                                            color: "#ffd66b"
                                            opacity: 0.92
                                        }
                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 39; height: 39; radius: width / 2
                                            color: "transparent"
                                            border.width: 2
                                            border.color: "#ffd66b"
                                            opacity: 0.38
                                            SequentialAnimation on scale {
                                                loops: Animation.Infinite
                                                NumberAnimation { to: 1.18; duration: 1500; easing.type: Easing.InOutSine }
                                                NumberAnimation { to: 0.92; duration: 1500; easing.type: Easing.InOutSine }
                                            }
                                        }
                                    }

                                    Item {
                                        id: weatherCloud
                                        x: 46; y: 29
                                        width: 56; height: 29
                                        visible: ["partly", "cloudy", "rain", "storm", "snow"].includes(Weather.condition)
                                        Rectangle { x: 9; y: 12; width: 39; height: 15; radius: 8; color: Weather.condition === "snow" ? "#e4eff7" : "#b6c8dc" }
                                        Rectangle { x: 16; y: 4; width: 21; height: 21; radius: 11; color: Weather.condition === "snow" ? "#e4eff7" : "#b6c8dc" }
                                        Rectangle { x: 29; y: 8; width: 17; height: 17; radius: 9; color: Weather.condition === "snow" ? "#e4eff7" : "#b6c8dc" }
                                        NumberAnimation on x { from: 42; to: 52; duration: 3600; loops: Animation.Infinite; easing.type: Easing.InOutSine }
                                    }

                                    Repeater {
                                        model: 9
                                        delegate: Rectangle {
                                            required property int index
                                            visible: ["rain", "storm", "snow"].includes(Weather.condition)
                                            x: 14 + index * 12
                                            y: -14
                                            width: Weather.condition === "snow" ? 4 : 2
                                            height: Weather.condition === "snow" ? 4 : 12
                                            radius: width / 2
                                            rotation: Weather.condition === "snow" ? 0 : 16
                                            color: Weather.condition === "snow" ? "#f5fbff" : "#9edbff"
                                            opacity: 0.75
                                            NumberAnimation on y {
                                                from: -14 - (index % 3) * 15
                                                to: weatherSky.height + 8
                                                duration: 760 + (index % 4) * 170
                                                loops: Animation.Infinite
                                                running: parent.visible
                                            }
                                        }
                                    }
                                }

                                // Apertura tipo gelatina: crece un poco de más y vuelve
                                SequentialAnimation {
                                    id: weatherOpenAnim
                                    NumberAnimation { target: weatherCard; property: "progress"; to: 1.06; duration: 260; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: weatherCard; property: "progress"; to: 1.0;  duration: 180; easing.type: Easing.InOutQuad }
                                }

                                // Cierre: se recoge sin rebote
                                NumberAnimation {
                                    id: weatherCloseAnim
                                    target: weatherCard; property: "progress"
                                    to: 0; duration: 240; easing.type: Easing.InCubic
                                }

                                onExpandedChanged: {
                                    if (expanded) { weatherCloseAnim.stop(); weatherOpenAnim.restart() }
                                    else          { weatherOpenAnim.stop();  weatherCloseAnim.restart() }
                                }

                                HoverHandler {
                                    id: wHover
                                    onHoveredChanged: weatherCard.expanded = hovered
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.NoButton
                                    cursorShape: Qt.PointingHandCursor
                                }

                                ColumnLayout {
                                    id: weatherCol
                                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 14 }
                                    spacing: 14

                                    // Cabecera siempre visible
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 16

                                        Text {
                                            text: Weather.emoji
                                            font.family: Theme.font
                                            font.pixelSize: 36
                                            color: Theme.accent
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2
                                            Text {
                                                text: Weather.cityLabel !== "" ? Weather.cityLabel : "—"
                                                color: Theme.fg
                                                font.family: Theme.font
                                                font.pixelSize: 17
                                                font.bold: true
                                            }
                                            Text {
                                                text: Weather.desc !== "" ? Weather.desc : "Clima en vivo"
                                                color: Theme.fgDim
                                                font.family: Theme.font
                                                font.pixelSize: 12
                                                font.weight: Font.Medium
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                            Text {
                                                text: Weather.updatedAt !== "" ? "Actualizado " + Weather.updatedAt : "Pronóstico en vivo"
                                                color: Theme.fgDim
                                                opacity: 0.78
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                                Layout.fillWidth: true
                                            }
                                        }
                                        ColumnLayout {
                                            spacing: 0
                                            Text {
                                                text: Weather.temp
                                                color: Theme.accent
                                                font.family: Theme.font
                                                font.pixelSize: 27
                                                font.bold: true
                                                Layout.alignment: Qt.AlignRight
                                            }
                                            Text {
                                                text: weatherCard.expanded ? "󰅃 ocultar" : "󰅀 detalles"
                                                color: Theme.fgDim
                                                font.family: Theme.font
                                                font.pixelSize: 11
                                                font.weight: Font.Medium
                                                Layout.alignment: Qt.AlignRight
                                            }
                                        }
                                    }

                                    // Detalles desplegables (Sensación, Humedad, Viento, Mín/Máx)
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 1
                                        color: Theme.borderSep
                                    }

                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 2
                                        rowSpacing: 6
                                        columnSpacing: 6

                                        Repeater {
                                            model: [
                                                { icon: "󰔏", label: "Sensación", val: Weather.feelsLike },
                                                { icon: "󰖎", label: "Humedad",   val: Weather.humidity },
                                                { icon: "󰖝", label: "Viento",    val: Weather.wind },
                                                { icon: "󰔐", label: "Mín/Máx",   val: Weather.minMax }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                Layout.fillWidth: true
                                                implicitHeight: 58
                                                radius: Theme.radiusSm
                                                color: Theme.bgSurface
                                                clip: true

                                                ColumnLayout {
                                                    anchors.centerIn: parent
                                                    spacing: 3
                                                    Text {
                                                        text: modelData.icon + " " + modelData.val
                                                        color: Theme.fg
                                                        font.family: Theme.font
                                                        font.pixelSize: 14
                                                        font.bold: true
                                                        Layout.alignment: Qt.AlignHCenter
                                                    }
                                                    Text {
                                                        text: modelData.label
                                                        color: Theme.fgDim
                                                        font.family: Theme.font
                                                        font.pixelSize: 11
                                                        font.weight: Font.Medium
                                                        Layout.alignment: Qt.AlignHCenter
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Separador antes del pronóstico
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 1
                                        color: Theme.borderSep
                                        visible: Weather.forecast.length > 0
                                    }

                                    // Pronóstico de 3 días
                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: Weather.forecast.length > 0
                                        spacing: 6

                                        Repeater {
                                            model: Weather.forecast
                                            delegate: Rectangle {
                                                required property var modelData
                                                Layout.fillWidth: true
                                                implicitHeight: 68
                                                radius: Theme.radiusSm
                                                color: Theme.bgInput
                                                border.color: Theme.border
                                                border.width: 1
                                                clip: true

                                                ColumnLayout {
                                                    anchors { fill: parent; topMargin: 6; bottomMargin: 6 }
                                                    spacing: 2
                                                    Text {
                                                        text: modelData.emoji
                                                        font.family: Theme.font
                                                        font.pixelSize: 18
                                                        color: Theme.accent
                                                        Layout.alignment: Qt.AlignHCenter
                                                    }
                                                    Text {
                                                        text: modelData.day
                                                        color: Theme.fg
                                                        font.family: Theme.font
                                                        font.pixelSize: 11
                                                        font.bold: true
                                                        Layout.alignment: Qt.AlignHCenter
                                                    }
                                                    Text {
                                                        text: modelData.range + " · 󰖌" + modelData.rain
                                                        color: Theme.fgDim
                                                        font.family: Theme.font
                                                        font.pixelSize: 10
                                                        font.weight: Font.Medium
                                                        elide: Text.ElideRight
                                                        horizontalAlignment: Text.AlignHCenter
                                                        Layout.fillWidth: true
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // ── Pestaña Música: reproductor ──
                            Rectangle {
                                visible: panel.activeTab === 0
                                Layout.fillWidth: true
                                implicitHeight: mp.implicitHeight + 28
                                color: mpHover.hovered ? Theme.bgCardHover : Theme.bgCard
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                radius: Theme.radiusLg
                                border.color: mpHover.hovered ? Theme.borderFocus : Theme.borderCard
                                Behavior on border.color { ColorAnimation { duration: Theme.animFast } }
                                border.width: 1

                                HoverHandler { id: mpHover }

                                MediaPlayerFull {
                                    id: mp
                                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 14 }
                                }
                            }

                            // ── Pestaña Música: selector de paletas expandible ──
                            // Se despliega en el propio sidebar, igual que los
                            // detalles del clima, mostrando las cajas de color
                            // justo debajo de la cabecera del selector.
                            Rectangle {
                                id: themeCard
                                visible: panel.activeTab === 0
                                property bool expanded: themeHover.hovered || LeftSidebarState.paletteOpen
                                property real progress: 0
                                Layout.fillWidth: true
                                // + 24 = márgenes superior e inferior del ColumnLayout,
                                // de lo contrario la última fila de cards queda cortada.
                                implicitHeight: 56 + (paletteCol.implicitHeight + 24 - 56) * progress
                                color: themeHover.hovered ? Theme.bgCardHover : Theme.bgCard
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                radius: Theme.radiusLg
                                border.color: expanded ? Theme.borderFocus : Theme.borderCard
                                Behavior on border.color { ColorAnimation { duration: Theme.animFast } }
                                border.width: 1
                                clip: true

                                // Misma apertura con pequeño rebote que el clima.
                                SequentialAnimation {
                                    id: paletteOpenAnim
                                    NumberAnimation { target: themeCard; property: "progress"; to: 1.04; duration: 260; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: themeCard; property: "progress"; to: 1.0;  duration: 160; easing.type: Easing.InOutQuad }
                                }

                                NumberAnimation {
                                    id: paletteCloseAnim
                                    target: themeCard; property: "progress"
                                    to: 0; duration: 220; easing.type: Easing.InCubic
                                }

                                onExpandedChanged: {
                                    if (expanded) { paletteCloseAnim.stop(); paletteOpenAnim.restart() }
                                    else          { paletteOpenAnim.stop();  paletteCloseAnim.restart() }
                                }

                                HoverHandler { id: themeHover }

                                ColumnLayout {
                                    id: paletteCol
                                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 }
                                    spacing: 10

                                    // Cabecera siempre visible del selector
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        Text {
                                            Layout.fillWidth: true
                                            text: Theme.currentThemeEntry.name
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: Theme.fontSm
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }

                                        // Mini muestras de la paleta activa
                                        Row {
                                            spacing: 3

                                            Repeater {
                                                model: Theme.swatches(Theme.currentTheme)

                                                delegate: Rectangle {
                                                    required property var modelData
                                                    width: 10
                                                    height: 18
                                                    radius: 3
                                                    color: modelData
                                                    border.width: 1
                                                    border.color: Theme.shadowSoft
                                                }
                                            }
                                        }

                                        Text {
                                            text: themeCard.expanded ? "󰅃" : "󰅀"
                                            color: Theme.fgMute
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                        }
                                    }

                                    // Separador antes de las cajas de color
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 1
                                        color: Theme.borderSep
                                    }

                                    // Cajas de color: dos bases + resalte por paleta
                                    Grid {
                                        id: paletteGrid
                                        Layout.fillWidth: true
                                        columns: 2
                                        spacing: 8

                                        Repeater {
                                            model: Theme.themeList

                                            delegate: Rectangle {
                                                id: paletteCard
                                                required property var modelData
                                                readonly property bool active: Theme.currentTheme === modelData.id
                                                readonly property var sw: Theme.swatches(modelData.id)

                                                width: (paletteGrid.width - paletteGrid.spacing) / 2
                                                height: 78
                                                radius: Theme.radiusMd
                                                color: active
                                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                                    : (cardHover.hovered ? Theme.bgCardHover : Theme.bgSurface)
                                                border.width: active ? 2 : 1
                                                border.color: active ? Theme.accent : Theme.borderCard
                                                clip: true

                                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                                Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

                                                HoverHandler { id: cardHover }

                                                ColumnLayout {
                                                    anchors.fill: parent
                                                    anchors.margins: 8
                                                    spacing: 6

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 3

                                                        Repeater {
                                                            model: paletteCard.sw

                                                            delegate: Rectangle {
                                                                required property var modelData
                                                                Layout.fillWidth: true
                                                                Layout.preferredHeight: 26
                                                                radius: 4
                                                                color: modelData
                                                                border.width: 1
                                                                border.color: Theme.shadowSoft
                                                            }
                                                        }
                                                    }

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 4

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: paletteCard.modelData.name
                                                            color: paletteCard.active ? Theme.accent : Theme.fg
                                                            font.family: Theme.font
                                                            font.pixelSize: Theme.fontXs
                                                            font.bold: true
                                                            elide: Text.ElideRight
                                                        }

                                                        Text {
                                                            visible: paletteCard.active
                                                            text: "󰄬"
                                                            color: Theme.accent
                                                            font.family: Theme.font
                                                            font.pixelSize: 11
                                                        }
                                                    }
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    // Aplica al instante y deja el panel abierto
                                                    // para poder comparar paletas.
                                                    onClicked: Theme.applyTheme(paletteCard.modelData.id)
                                                }
                                            }
                                        }
                                    }
                                }

                                // Zona de la cabecera: fija/desfija el panel.
                                MouseArea {
                                    anchors { top: parent.top; left: parent.left; right: parent.right }
                                    height: 56
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: LeftSidebarState.togglePalette()
                                }
                            }

                            // ── Pestaña Traductor: translate-shell ──
                            Rectangle {
                                id: translatorTab
                                visible: panel.activeTab === 3
                                Layout.fillWidth: true
                                implicitHeight: transCol.implicitHeight + 28
                                radius: Theme.radiusLg
                                color: Theme.bgCard
                                border.color: Theme.borderCard
                                border.width: 1
                                clip: true

                                property string picker: ""

                                function openPicker(which) {
                                    picker = (picker === which) ? "" : which
                                }

                                function chooseLang(code) {
                                    if (picker === "source") Translator.setSource(code)
                                    else if (picker === "target") Translator.setTarget(code)
                                    picker = ""
                                }

                                function forceInput() {
                                    Qt.callLater(function() { transInput.forceActiveFocus() })
                                }

                                ColumnLayout {
                                    id: transCol
                                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 14 }
                                    spacing: 10

                                    // Cabecera
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        Text {
                                            text: "󰗊"
                                            color: Theme.accent
                                            font.family: Theme.font
                                            font.pixelSize: 17
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            Text {
                                                text: "Traductor rápido"
                                                color: Theme.fg
                                                font.family: Theme.font
                                                font.pixelSize: Theme.fontSm
                                                font.bold: true
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: "translate-shell · frases y collocations"
                                                color: Theme.fgMute
                                                font.family: Theme.font
                                                font.pixelSize: Theme.fontXs
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    // Idioma de origen · intercambiar · idioma destino
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 36
                                            radius: Theme.radiusMd
                                            color: (srcHover.hovered || translatorTab.picker === "source")
                                                ? Theme.bgCardHover : Theme.bgSurface
                                            border.width: 1
                                            border.color: translatorTab.picker === "source"
                                                ? Theme.borderFocus : Theme.borderCard
                                            Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                            HoverHandler { id: srcHover; cursorShape: Qt.PointingHandCursor }

                                            RowLayout {
                                                anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                                                spacing: 4

                                                Text {
                                                    text: Translator.languageShort(Translator.sourceLang)
                                                    color: Theme.accent
                                                    font.family: Theme.font
                                                    font.pixelSize: Theme.fontXs
                                                    font.bold: true
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: Translator.languageName(Translator.sourceLang)
                                                    color: Theme.fg
                                                    font.family: Theme.font
                                                    font.pixelSize: Theme.fontXs
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    text: "󰅀"
                                                    color: Theme.fgMute
                                                    font.family: Theme.font
                                                    font.pixelSize: 10
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: translatorTab.openPicker("source")
                                            }
                                        }

                                        Rectangle {
                                            width: 34; height: 36; radius: Theme.radiusMd
                                            color: Theme.accentSoft
                                            border.width: 1
                                            border.color: Theme.borderCard

                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰁔"
                                                color: Theme.accent
                                                font.family: Theme.font
                                                font.pixelSize: 15
                                            }

                                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Translator.swapLanguages()
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 36
                                            radius: Theme.radiusMd
                                            color: (dstHover.hovered || translatorTab.picker === "target")
                                                ? Theme.bgCardHover : Theme.bgSurface
                                            border.width: 1
                                            border.color: translatorTab.picker === "target"
                                                ? Theme.borderFocus : Theme.borderCard
                                            Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                            HoverHandler { id: dstHover; cursorShape: Qt.PointingHandCursor }

                                            RowLayout {
                                                anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                                                spacing: 4

                                                Text {
                                                    text: Translator.languageShort(Translator.targetLang)
                                                    color: Theme.accent
                                                    font.family: Theme.font
                                                    font.pixelSize: Theme.fontXs
                                                    font.bold: true
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: Translator.languageName(Translator.targetLang)
                                                    color: Theme.fg
                                                    font.family: Theme.font
                                                    font.pixelSize: Theme.fontXs
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    text: "󰅀"
                                                    color: Theme.fgMute
                                                    font.family: Theme.font
                                                    font.pixelSize: 10
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: translatorTab.openPicker("target")
                                            }
                                        }
                                    }

                                    // Selector de idiomas
                                    Rectangle {
                                        visible: translatorTab.picker !== ""
                                        Layout.fillWidth: true
                                        implicitHeight: pickerFlow.implicitHeight + 18
                                        radius: Theme.radiusMd
                                        color: Theme.bgSurface
                                        border.width: 1
                                        border.color: Theme.borderCard
                                        clip: true

                                        Flow {
                                            id: pickerFlow
                                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 9 }
                                            spacing: 6

                                            Repeater {
                                                model: translatorTab.picker === "source"
                                                    ? Translator.sourceLanguages
                                                    : Translator.languages

                                                delegate: Rectangle {
                                                    required property var modelData
                                                    readonly property bool active: (translatorTab.picker === "source"
                                                        ? Translator.sourceLang : Translator.targetLang) === modelData.code

                                                    implicitWidth: langChip.implicitWidth + 18
                                                    height: 28
                                                    radius: 14
                                                    color: active ? Theme.accent
                                                         : (chipHover.hovered ? Theme.bgCardHover : Theme.bgCard)
                                                    border.width: 1
                                                    border.color: active ? Theme.accent : Theme.borderCard
                                                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                                    HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }

                                                    Text {
                                                        id: langChip
                                                        anchors.centerIn: parent
                                                        text: modelData.short + "  " + modelData.name
                                                        color: active ? Theme.onAccent : Theme.fg
                                                        font.family: Theme.font
                                                        font.pixelSize: 10
                                                        font.bold: active
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: translatorTab.chooseLang(modelData.code)
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Caja de texto
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 96
                                        radius: Theme.radiusMd
                                        color: Theme.bgInput
                                        border.width: 1
                                        border.color: transInput.activeFocus ? Theme.borderFocus : Theme.borderCard
                                        Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

                                        TextEdit {
                                            id: transInput
                                            anchors { fill: parent; leftMargin: 10; rightMargin: 10; topMargin: 9; bottomMargin: 24 }
                                            text: Translator.inputText
                                            color: Theme.fg
                                            selectionColor: Theme.accent
                                            selectedTextColor: Theme.onAccent
                                            font.family: Theme.font
                                            font.pixelSize: 12
                                            wrapMode: TextEdit.Wrap
                                            selectByMouse: true
                                            clip: true
                                            onTextChanged: {
                                                if (Translator.inputText !== text)
                                                    Translator.inputText = text
                                            }
                                            Keys.onPressed: (event) => {
                                                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                                        && (event.modifiers & Qt.ControlModifier)) {
                                                    Translator.translate()
                                                    event.accepted = true
                                                }
                                            }
                                        }

                                        Text {
                                            anchors { left: parent.left; leftMargin: 11; top: parent.top; topMargin: 9 }
                                            visible: transInput.text === ""
                                            text: "Escribe o pega un texto…"
                                            color: Theme.fgSubtle
                                            font.family: Theme.font
                                            font.pixelSize: 12
                                        }

                                        Text {
                                            anchors { right: parent.right; bottom: parent.bottom; margins: 8 }
                                            text: "Ctrl+↵"
                                            color: Theme.fgSubtle
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                        }

                                        Connections {
                                            target: Translator
                                            function onInputTextChanged() {
                                                if (transInput.text !== Translator.inputText)
                                                    transInput.text = Translator.inputText
                                            }
                                        }
                                    }

                                    // Estado + botón traducir
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Text {
                                            Layout.fillWidth: true
                                            text: Translator.busy
                                                ? "Traduciendo…"
                                                : (Translator.detectedLang !== ""
                                                    ? "Detectado: " + Translator.languageName(Translator.detectedLang)
                                                    : "Detección automática")
                                            color: Translator.busy ? Theme.accent : Theme.fgMute
                                            font.family: Theme.font
                                            font.pixelSize: Theme.fontXs
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            implicitWidth: transBtnText.implicitWidth + 24
                                            implicitHeight: 28
                                            radius: 14
                                            color: Translator.busy
                                                ? Theme.accentMedium
                                                : (transBtnHover.hovered ? Qt.lighter(Theme.accent, 1.08) : Theme.accent)
                                            Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                            HoverHandler { id: transBtnHover; cursorShape: Qt.PointingHandCursor }

                                            Text {
                                                id: transBtnText
                                                anchors.centerIn: parent
                                                text: Translator.busy ? "󰥔 Traduciendo" : "󰗊 Traducir"
                                                color: Theme.onAccent
                                                font.family: Theme.font
                                                font.pixelSize: Theme.fontXs
                                                font.bold: true
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                enabled: !Translator.busy
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Translator.translate()
                                            }
                                        }
                                    }

                                    // Resultado
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        visible: Translator.resultText !== ""
                                            || Translator.errorText !== ""
                                            || Translator.busy

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                Layout.fillWidth: true
                                                text: (Translator.detectedLang === "" || Translator.busy)
                                                    ? ""
                                                    : Translator.languageShort(Translator.detectedLang)
                                                        + "  →  " + Translator.languageShort(Translator.targetLang)
                                                color: Theme.accent
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                                font.bold: true
                                            }

                                            Text {
                                                visible: Translator.resultText !== ""
                                                text: "󰆏"
                                                color: copyHover.hovered ? Theme.accent : Theme.fgMute
                                                font.family: Theme.font
                                                font.pixelSize: 13

                                                HoverHandler { id: copyHover; cursorShape: Qt.PointingHandCursor }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Quickshell.execDetached(["bash", "-c",
                                                        'printf "%s" "$1" | wl-copy', "bash", Translator.resultText])
                                                }
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: resultCol.implicitHeight + 18
                                            radius: Theme.radiusMd
                                            color: Theme.bgSurface
                                            border.width: 1
                                            border.color: Theme.borderCard

                                            ColumnLayout {
                                                id: resultCol
                                                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 9 }
                                                spacing: 6

                                                TextEdit {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: Math.max(20, contentHeight)
                                                    visible: Translator.resultText !== ""
                                                    text: Translator.resultText
                                                    color: Theme.fg
                                                    selectionColor: Theme.accent
                                                    selectedTextColor: Theme.onAccent
                                                    font.family: Theme.font
                                                    font.pixelSize: 13
                                                    wrapMode: TextEdit.Wrap
                                                    readOnly: true
                                                    selectByMouse: true
                                                    activeFocusOnPress: false
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    visible: Translator.errorText !== ""
                                                    text: Translator.errorText
                                                    color: Theme.rose
                                                    font.family: Theme.font
                                                    font.pixelSize: Theme.fontXs
                                                    wrapMode: Text.Wrap
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    visible: Translator.alternatives.length > 0
                                                    text: "Otras: " + Translator.alternatives.join("  ·  ")
                                                    color: Theme.fgMute
                                                    font.family: Theme.font
                                                    font.pixelSize: 10
                                                    wrapMode: Text.Wrap
                                                }
                                            }
                                        }
                                    }

                                    // Naturalidad en inglés: collocations,
                                    // phrasal verbs, compuestos y concisión.
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        visible: Translator.conciseRewrite !== ""
                                            || Translator.styleSuggestions.length > 0

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 8

                                            Text {
                                                text: "󰌵"
                                                color: Theme.accent
                                                font.family: Theme.font
                                                font.pixelSize: 15
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 0
                                                Text {
                                                    text: "Naturalidad en inglés"
                                                    color: Theme.fg
                                                    font.family: Theme.font
                                                    font.pixelSize: Theme.fontSm
                                                    font.bold: true
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: "collocations · phrasal verbs · compuestos · concisión"
                                                    color: Theme.fgMute
                                                    font.family: Theme.font
                                                    font.pixelSize: 9
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }

                                        // Reescritura concisa del texto en inglés
                                        Rectangle {
                                            Layout.fillWidth: true
                                            visible: Translator.conciseRewrite !== ""
                                            implicitHeight: conciseCol.implicitHeight + 16
                                            radius: Theme.radiusMd
                                            color: Theme.accentSoft
                                            border.width: 1
                                            border.color: Theme.accentLine

                                            ColumnLayout {
                                                id: conciseCol
                                                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 8 }
                                                spacing: 4

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 6

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: "VERSIÓN CONCISA"
                                                        color: Theme.accent
                                                        font.family: Theme.font
                                                        font.pixelSize: 9
                                                        font.bold: true
                                                    }

                                                    Text {
                                                        text: "Aplicar"
                                                        color: conciseHover.hovered ? Theme.accent : Theme.fgMute
                                                        font.family: Theme.font
                                                        font.pixelSize: Theme.fontXs
                                                        font.bold: true
                                                        HoverHandler { id: conciseHover; cursorShape: Qt.PointingHandCursor }
                                                        MouseArea {
                                                            anchors.fill: parent
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: Translator.applyConciseRewrite()
                                                        }
                                                    }
                                                }

                                                TextEdit {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: Math.max(20, contentHeight)
                                                    text: Translator.conciseRewrite
                                                    color: Theme.fg
                                                    selectionColor: Theme.accent
                                                    selectedTextColor: Theme.onAccent
                                                    font.family: Theme.font
                                                    font.pixelSize: 12
                                                    wrapMode: TextEdit.Wrap
                                                    readOnly: true
                                                    selectByMouse: true
                                                    activeFocusOnPress: false
                                                }
                                            }
                                        }

                                        // Sugerencias individuales
                                        Repeater {
                                            model: Translator.styleSuggestions

                                            delegate: Rectangle {
                                                required property var modelData
                                                Layout.fillWidth: true
                                                implicitHeight: suggCol.implicitHeight + 14
                                                radius: Theme.radiusMd
                                                color: Theme.bgSurface
                                                border.width: 1
                                                border.color: Theme.borderCard

                                                ColumnLayout {
                                                    id: suggCol
                                                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 7 }
                                                    spacing: 3

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 6

                                                        Rectangle {
                                                            implicitWidth: suggType.implicitWidth + 10
                                                            implicitHeight: 16
                                                            radius: 6
                                                            color: Theme.accentSoft
                                                            border.width: 1
                                                            border.color: Theme.accentLine

                                                            Text {
                                                                id: suggType
                                                                anchors.centerIn: parent
                                                                text: Translator.styleLabel(modelData.type)
                                                                color: Theme.accent
                                                                font.family: Theme.font
                                                                font.pixelSize: 8
                                                                font.bold: true
                                                            }
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: modelData.before + "  →  " + modelData.after
                                                            color: Theme.fg
                                                            font.family: Theme.font
                                                            font.pixelSize: 10
                                                            wrapMode: Text.Wrap
                                                        }

                                                        Text {
                                                            visible: modelData.apply
                                                            text: "Aplicar"
                                                            color: suggApplyHover.hovered ? Theme.accent : Theme.fgMute
                                                            font.family: Theme.font
                                                            font.pixelSize: 9
                                                            font.bold: true
                                                            HoverHandler { id: suggApplyHover; cursorShape: Qt.PointingHandCursor }
                                                            MouseArea {
                                                                anchors.fill: parent
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: Translator.applySuggestion(modelData)
                                                            }
                                                        }
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        visible: modelData.note !== ""
                                                        text: modelData.note
                                                        color: Theme.fgMute
                                                        font.family: Theme.font
                                                        font.pixelSize: 9
                                                        wrapMode: Text.Wrap
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // ── Pestaña Wallpaper: carrusel vertical aplicable ──
                            Rectangle {
                                id: wallTab
                                visible: panel.activeTab === 2
                                Layout.fillWidth: true
                                implicitHeight: 432
                                radius: Theme.radiusLg
                                color: Theme.bgCard
                                border.color: Theme.borderCard
                                border.width: 1
                                clip: true

                                property var walls: []
                                property int idx: 0
                                property real slideY: 0
                                property real wheelAcc: 0
                                property var thumbMap: ({})

                                readonly property string cur: walls.length ? walls[idx] : ""

                                function navV(dir) {
                                    if (walls.length === 0) return
                                    const next = idx + dir
                                    if (next < 0 || next >= walls.length) return
                                    slideY = dir * 22
                                    slideAnimV.restart()
                                    idx = next
                                }

                                function applyCurrent() {
                                    if (cur === "" || WallApply.applying) return
                                    WallApply.apply(cur)
                                }

                                // Sigue al fondo aplicado (cargue donde quedó o cambie desde otros módulos)
                                Connections {
                                    target: WallApply
                                    function onAppliedChanged() {
                                        const i = wallTab.walls.indexOf(WallApply.applied)
                                        if (i >= 0) wallTab.idx = i
                                    }
                                }

                                readonly property string wDir: Quickshell.env("HOME") + "/Pictures/Wallpapers"

                                NumberAnimation {
                                    id: slideAnimV
                                    target: wallTab; property: "slideY"; to: 0
                                    duration: 130; easing.type: Easing.OutCubic
                                }

                                // Lee imágenes y videos, y genera miniaturas de videos faltantes para previsualizar
                                Process {
                                    id: wallsReadV
                                    command: ["bash", "-c",
                                        "tdir=\"$HOME/.cache/quickshell-wallthumbs\"; mkdir -p \"$tdir\"; " +
                                        "find '" + wallTab.wDir + "' -maxdepth 1 -type f " +
                                        "\\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' " +
                                        "-o -iname '*.webp' -o -iname '*.gif' -o -iname '*.bmp' " +
                                        "-o -iname '*.mp4' -o -iname '*.mkv' -o -iname '*.webm' " +
                                        "-o -iname '*.mov' -o -iname '*.avi' \\) " +
                                        "2>/dev/null | sort | while IFS= read -r f; do " +
                                        "case \"${f,,}\" in *.mp4|*.mkv|*.webm|*.mov|*.avi) " +
                                        "bn=$(basename \"$f\" | sed 's/[^a-zA-Z0-9._-]/_/g'); " +
                                        "th=\"$tdir/$bn.jpg\"; " +
                                        "if [ ! -f \"$th\" ]; then " +
                                        "(ffmpegthumbnailer -i \"$f\" -o \"$th\" -s 600 -q 8 2>/dev/null || " +
                                        "ffmpeg -y -ss 00:00:01 -i \"$f\" -vframes 1 -vf 'scale=600:-1' \"$th\" 2>/dev/null) || true; " +
                                        "fi ;; esac; " +
                                        "printf '%s\\n' \"$f\"; done"]
                                    running: panel.activeTab === 2 && wallTab.walls.length === 0

                                    stdout: StdioCollector {
                                        onStreamFinished: {
                                            const list = this.text.trim().split("\n").filter(f => f.length > 0)
                                            // Usa la misma caché de miniaturas del selector real
                                            const base = Quickshell.env("HOME") + "/.cache/quickshell-wallthumbs/"
                                            const m = {}
                                            for (let i = 0; i < list.length; i++)
                                                m[list[i]] = base + list[i].split("/").pop().replace(/[^\w.-]/g, "_") + ".jpg"
                                            wallTab.thumbMap = m
                                            wallTab.walls = list
                                            // Arranca en el fondo que ya está aplicado
                                            const i = list.indexOf(WallApply.applied)
                                            if (i >= 0) wallTab.idx = i
                                        }
                                    }
                                }

                                // Rueda del mouse = navegar arriba/abajo
                                WheelHandler {
                                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                    onWheel: (wheel) => {
                                        wallTab.wheelAcc += wheel.angleDelta.y
                                        if (Math.abs(wallTab.wheelAcc) >= 40) {
                                            wallTab.navV(wallTab.wheelAcc < 0 ? 1 : -1)
                                            wallTab.wheelAcc = 0
                                        }
                                    }
                                }

                                // (WallCardV está declarado en el nivel raíz del documento:
                                //  Quickshell no acepta inline components anidadas aquí)

                                // Carrusel: centro grande, vecino arriba y abajo
                                Item {
                                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 14; topMargin: 14 }
                                    implicitHeight: 370
                                    transform: Translate { y: wallTab.slideY }

                                    WallCardV {
                                        tab: wallTab
                                        visible: wallTab.idx > 0
                                        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter }
                                        anchors.verticalCenterOffset: -132
                                        cardW: 260; cardH: 80; opacity: 0.55
                                        navDir: -1
                                        path: wallTab.idx > 0 ? wallTab.walls[wallTab.idx - 1] : ""
                                    }

                                    WallCardV {
                                        tab: wallTab
                                        visible: wallTab.walls.length > 0 && wallTab.idx < wallTab.walls.length - 1
                                        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter }
                                        anchors.verticalCenterOffset: 132
                                        cardW: 260; cardH: 80; opacity: 0.55
                                        navDir: 1
                                        path: (wallTab.walls.length > 0 && wallTab.idx < wallTab.walls.length - 1) ? wallTab.walls[wallTab.idx + 1] : ""
                                    }

                                    WallCardV {
                                        tab: wallTab
                                        visible: wallTab.walls.length > 0
                                        anchors.centerIn: parent
                                        cardW: 320; cardH: 160
                                        isCenter: true
                                        path: wallTab.cur
                                        // Marca el fondo ya aplicado
                                        mark: wallTab.cur !== "" && wallTab.cur === WallApply.applied
                                    }
                                }

                                RowLayout {
                                    anchors { bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 10; bottomMargin: 8 }
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        text: wallTab.cur ? wallTab.cur.split("/").pop() : "Sin wallpapers en " + wallTab.wDir
                                        color: Theme.fg
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontXs
                                        font.bold: true
                                        elide: Text.ElideMiddle
                                    }

                                    // Botón aplicar (enter hace lo mismo)
                                    Rectangle {
                                        radius: 8
                                        color: WallApply.applying
                                            ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.10)
                                            : Theme.accent
                                        implicitWidth: applyText.implicitWidth + 24
                                        implicitHeight: 26
                                        opacity: wallTab.cur === "" ? 0.4 : 1
                                        scale: applyHover.hovered && !WallApply.applying ? 1.06 : 1
                                        Behavior on scale { NumberAnimation { duration: 120 } }
                                        Behavior on color { ColorAnimation { duration: 150 } }

                                        Text {
                                            id: applyText
                                            anchors.centerIn: parent
                                            text: WallApply.applying ? "󰥔 Aplicando…" : "󰸉 Aplicar"
                                            color: WallApply.applying ? Theme.fg : Theme.onAccent
                                            font.family: Theme.font
                                            font.pixelSize: Theme.fontXs
                                            font.bold: true
                                        }

                                        HoverHandler { id: applyHover; cursorShape: Qt.PointingHandCursor }
                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: !WallApply.applying
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: wallTab.applyCurrent()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
