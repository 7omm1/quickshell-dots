import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../services"
import "../sidebar"

Scope {
    id: root

    // ═══ Source de fondos: SOLO ~/Pictures/Wallpapers ═══
    readonly property string wallsDir: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    property var wallpapers: []
    property int selectedIndex: 0
    readonly property bool applying: WallApply.applying
    property real wheelDeltaAcc: 0
    // Desplazamiento elástico del carrusel (estado en root para verse desde nav())
    property real slideX: 0

    readonly property string currentPath: wallpapers.length ? wallpapers[selectedIndex] : ""

    // ═══ Navegación del carrusel ═══
    function nav(dir) {
        if (wallpapers.length === 0) return
        // Deslizamiento elástico: los cards parten del lado contrario y vuelven
        slideX = -dir * 46
        slideAnim.restart()
        selectedIndex = (selectedIndex + dir + wallpapers.length) % wallpapers.length
    }
    function applyWallpaper(path) {
        if (!path || root.applying) return
        // Aplicar cierra el selector al terminar; los demás efectos
        // (recarga de pywal, estado "aplicado") los maneja el singleton
        WallApply.onDone = () => { UIState.wallpapersOpen = false }
        WallApply.apply(path)
    }

    // ═══ Lectura de ~/Pictures/Wallpapers (imágenes + videos) ═══
    Process {
        id: readWalls
        command: ["bash", "-c",
            "find '" + root.wallsDir + "' -maxdepth 1 -type f " +
            "\\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o " +
            "-iname '*.gif' -o -iname '*.bmp' -o -iname '*.mp4' -o -iname '*.mkv' -o -iname '*.webm' \\) " +
            "2>/dev/null | sort"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const list = this.text.trim().split("\n").filter(f => f.length > 0)
                root.wallpapers = list
                if (root.selectedIndex >= list.length) root.selectedIndex = 0
                root.rebuildThumbMap()
                root.generateThumbs()
            }
        }
    }

    // ═══ Miniaturas en disco (imágenes): el carrusel con PNGs de 4K tarda
    //     1-3s por cambio en decodificar; una miniatura JPG de 600px
    //     decodifica en ~ms y queda cacheada permanentemente. ═══
    readonly property string thumbDir: Quickshell.env("HOME") + "/.cache/quickshell-wallthumbs"
    property var thumbMap: ({})   // ruta original -> miniatura lista

    Process {
        id: thumbGen
        stdout: StdioCollector { onStreamFinished: root.rebuildThumbMap() }
    }

    function rebuildThumbMap() {
        const m = {}
        for (let i = 0; i < root.wallpapers.length; i++) {
            const p = root.wallpapers[i]
            if (/\.(mp4|mkv|webm|mov|avi)$/i.test(p)) continue
            m[p] = root.thumbDir + "/" + p.split("/").pop().replace(/[^\w.-]/g, "_") + ".jpg"
        }
        root.thumbMap = m
    }

    function generateThumbs() {
        let list = ""
        for (let i = 0; i < root.wallpapers.length; i++) {
            const p = root.wallpapers[i]
            if (/\.(mp4|mkv|webm|mov|avi)$/i.test(p)) continue
            list += " '" + p.replace(/'/g, "'\\''") + "'"
        }
        if (list === "") return
        const dir = "'" + root.thumbDir + "'"
        thumbGen.command = ["bash", "-c",
            "mkdir -p " + dir + "; for f in" + list + "; do " +
            "n=${f##*/}; " +
            "out=" + dir + "/$(printf '%s' \"$n\" | sed 's/[^a-zA-Z0-9._-]/_/g').jpg; " +
            "if [ \"$out\" -nt \"$f\" ]; then continue; fi; " +
            "ffmpeg -y -i \"$f\" -vframes 1 -q:v 4 -update 1 -vf scale=600:-1 \"$out\" 2>/dev/null || " +
            "ffmpeg -y -i \"$f\" -vframes 1 -q:v 4 -vf scale=600:-1 \"$out\" 2>/dev/null; " +
            "done; echo ok"]
        thumbGen.running = true
    }

    // Retorno elástico del carrusel tras el deslizamiento (anima root.slideX)
    NumberAnimation {
        id: slideAnim
        target: root
        property: "slideX"
        to: 0
        duration: 320
        easing.type: Easing.OutBack
    }

    // ═══ Ventana: bottom-center con aletas cóncavas (como los sidebars) ═══
    Variants {
        model: UIState.realScreens
        PanelWindow {
            required property var modelData
            screen: modelData
            visible: UIState.wallpapersOpen
            color: "transparent"
            WlrLayershell.namespace: "qs-wallpapers"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: UIState.wallpapersOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            anchors.top: true; anchors.bottom: true; anchors.left: true; anchors.right: true

            onVisibleChanged: {
                if (visible) {
                    root.selectedIndex = 0
                    root.wheelDeltaAcc = 0
                    readWalls.running = true
                    mainPanel.forceActiveFocus()
                }
            }

            MouseArea { anchors.fill: parent; onClicked: UIState.wallpapersOpen = false; z: -1 }

            Rectangle {
                id: mainPanel
                // Pegado a la base: las aletas lo unen al borde inferior de la pantalla
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: 820
                height: 320
                color: Theme.bgShell
                topLeftRadius: Theme.panelR
                topRightRadius: Theme.panelR
                bottomLeftRadius: 0
                bottomRightRadius: 0

                // Recibe el foco de teclado al abrir (forceActiveFocus en onVisibleChanged)
                Keys.onEscapePressed: UIState.wallpapersOpen = false
                Keys.onLeftPressed: root.nav(-1)
                Keys.onRightPressed: root.nav(1)
                Keys.onReturnPressed: root.applyWallpaper(root.currentPath)

                // ── Aletas cóncavas que unen el panel con el borde inferior ──
                ConcaveCorner {
                    anchors { left: mainPanel.left; bottom: mainPanel.bottom; leftMargin: -Theme.panelR }
                    rotation: 90
                    r: Theme.panelR
                    color: Theme.bgShell
                }
                ConcaveCorner {
                    anchors { right: mainPanel.right; bottom: mainPanel.bottom; rightMargin: -Theme.panelR }
                    rotation: 180
                    r: Theme.panelR
                    color: Theme.bgShell
                }

                ColumnLayout {
                    id: lc
                    anchors { fill: parent; topMargin: 16; bottomMargin: 10; leftMargin: 18; rightMargin: 18 }
                    spacing: 10

                    // ── Carrusel: central grande, laterales más pequeños ──
                    Item {
                        id: carousel
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        // Desplazamiento sincronizado de TODO el carrusel
                        transform: Translate { x: root.slideX }

                        // ── Carrusel: central grande, laterales adosadas y solapadas ──
                        WallCard {
                            id: leftCard
                            anchors { verticalCenter: parent.verticalCenter; horizontalCenter: parent.horizontalCenter }
                            anchors.horizontalCenterOffset: -280
                            cardWidth: 200; cardHeight: 112
                            opacity: 0.55
                            navDir: -1
                            path: root.wallpapers.length ? root.wallpapers[(root.selectedIndex - 1 + root.wallpapers.length) % root.wallpapers.length] : ""
                        }

                        WallCard {
                            id: rightCard
                            anchors { verticalCenter: parent.verticalCenter; horizontalCenter: parent.horizontalCenter }
                            anchors.horizontalCenterOffset: 280
                            cardWidth: 200; cardHeight: 112
                            opacity: 0.55
                            navDir: 1
                            path: root.wallpapers.length ? root.wallpapers[(root.selectedIndex + 1) % root.wallpapers.length] : ""
                        }

                        WallCard {
                            id: centerCard
                            anchors.centerIn: parent
                            transformOrigin: Item.Center
                            cardWidth: 380; cardHeight: 214
                            isCenter: true
                            path: root.currentPath
                        }

                        Rectangle {
                            anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 8 }
                            width: 32; height: 32; radius: 16
                            color: Theme.bgSurface
                            Text { anchors.centerIn: parent; text: "\uF104"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 16 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.nav(-1) }
                        }
                        Rectangle {
                            anchors { verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: 8 }
                            width: 32; height: 32; radius: 16
                            color: Theme.bgSurface
                            Text { anchors.centerIn: parent; text: "\uF105"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 16 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.nav(1) }
                        }
                    }

                    // ── Nombre del archivo centrado ──
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.currentPath ? root.currentPath.split("/").pop() : "Sin wallpapers en " + root.wallsDir
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSm
                        font.bold: true
                        elide: Text.ElideMiddle
                        Layout.maximumWidth: mainPanel.width - 120
                    }

                    // ── Pie: atajos + contador + aplicar + ESC ──
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 14

                        Text { text: "\u2190\u2192 navegar · \u21B5 aplicar"; color: Theme.fgMute; font.family: Theme.font; font.pixelSize: Theme.fontXs }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: root.wallpapers.length ? (root.selectedIndex + 1) + " / " + root.wallpapers.length : ""
                            color: Theme.fgDim
                            font.family: Theme.font
                            font.pixelSize: Theme.fontXs
                        }

                        Rectangle {
                            width: apl.implicitWidth + 28; height: 30; radius: 8
                            color: root.applying ? Theme.fgMute : Theme.accent
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            Text {
                                id: apl
                                anchors.centerIn: parent
                                text: root.applying ? "Aplicando\u2026" : "\uF00C Aplicar"
                                color: root.applying ? Theme.fg : "#0a0a0f"
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSm
                                font.bold: true
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.applyWallpaper(root.currentPath) }
                        }

                        Rectangle {
                            width: 48; height: 24; radius: 6; color: Theme.bgSurface
                            Text { anchors.centerIn: parent; text: "ESC"; color: Theme.fgMute; font.family: Theme.font; font.pixelSize: Theme.fontXs; font.bold: true }
                        }
                    }
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (wheel) => {
                        root.wheelDeltaAcc += wheel.angleDelta.y
                        if (Math.abs(root.wheelDeltaAcc) >= 120) {
                            root.nav(root.wheelDeltaAcc < 0 ? 1 : -1)
                            root.wheelDeltaAcc = 0
                        }
                    }
                }
            }
        }
    }

    // ── Componente miniatura: esquinas redondeadas + crossfade fluido ──
    component WallCard: Rectangle {
        id: card
        property string path: ""
        property bool isCenter: false
        property int navDir: 0          // -1 = navega atrás, 1 = adelante, 0 = aplica
        property real cardWidth: 200
        property real cardHeight: 112

        readonly property bool isVideo: /\.(mp4|mkv|webm|mov|avi)$/i.test(path)
        property bool videoThumbOk: false
        property string thumbPath: ""
        // Imágenes: usa la miniatura en disco si ya está generada, con
        // fallback al archivo original mientras tanto
        readonly property string imgSource: isVideo
            ? (videoThumbOk ? "file://" + thumbPath : "")
            : (path ? "file://" + ((root.thumbMap && root.thumbMap[path]) || path) : "")

        // ── Crossfade doble buffer: el nuevo contenido se carga oculto y se
        //    funde al estar listo, evitando el parpadeo en blanco del carrusel ──
        property int front: 0           // buffer visible: 0 = imgA, 1 = imgB

        width: cardWidth; height: cardHeight
        radius: isCenter ? Theme.radiusLg : Theme.radiusMd
        color: Theme.bgCard
        border.color: isCenter ? Theme.borderFocus : Theme.borderCard
        border.width: 1
        transformOrigin: Item.Center

        // Esquinas redondeadas REALES: máscara de opacidad sobre la capa
        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: card.width
                height: card.height
                radius: card.radius
            }
        }

        // ── Gomita: estirón gelatinoso al cambiar de contenido (efecto caelestia) ──
        SequentialAnimation {
            id: gummyAnim
            NumberAnimation { target: card; property: "scale"; to: 1.09; duration: 100; easing.type: Easing.InOutSine }
            NumberAnimation { target: card; property: "scale"; to: 0.97; duration: 90;  easing.type: Easing.InOutSine }
            NumberAnimation { target: card; property: "scale"; to: 1.02; duration: 110; easing.type: Easing.OutCubic }
            NumberAnimation { target: card; property: "scale"; to: 1.0;  duration: 120; easing.type: Easing.InOutQuad }
        }

        onPathChanged: {
            if (gummyAnim.running) return
            gummyAnim.restart()
        }

        // ── Doble buffer corregido ──
        //    · Nunca se reasigna el source del buffer VISIBLE (Solo se toca el
        //      oculto: el frontal se congela hasta que la nueva imagen está lista).
        //    · El swap solo ocurre si el buffer terminó de cargar exactamente el
        //      source que se pide AHORA: antes un load antiguo podía quedar
        //      "Ready" después y ganar la carrera, dejando pegada la imagen
        //      anterior del carrusel.
        function stashUpdate() {
            const front = card.front === 0 ? imgA : imgB
            const back  = card.front === 0 ? imgB : imgA
            // img.source es un QUrl en Qt6: NO es comparable (=) con un string,
            // hay que convertirlo primero o el swap nunca ocurre
            if (front.source.toString() === card.imgSource) return
            if (back.source.toString() === card.imgSource) {
                // El back ya tiene (o está cargando) justo lo que se pide
                if (back.status === Image.Ready) card.front = 1 - card.front
                return   // si sigue cargando, su onStatusChanged hará el swap
            }
            back.source = card.imgSource
        }

        function stashReady(idx) {
            if (card.front === idx) return
            const img = idx === 0 ? imgA : imgB
            // Swap solo si ESTE buffer cargó el source vigente, no uno antiguo
            if (img.source.toString() === card.imgSource) card.front = idx
        }

        onImgSourceChanged: stashUpdate()

        Image {
            id: imgA
            anchors.fill: parent
            z: card.front === 0 ? 1 : 0
            opacity: card.front === 0 ? 1.0 : 0.0
            sourceSize.width: card.isCenter ? 600 : 300
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            Component.onCompleted: source = card.imgSource
            onStatusChanged: if (status === Image.Ready) card.stashReady(0)
            Behavior on opacity { NumberAnimation { duration: card.isCenter ? 200 : 160 } }
        }

        Image {
            id: imgB
            anchors.fill: parent
            z: card.front === 1 ? 1 : 0
            opacity: card.front === 1 ? 1.0 : 0.0
            sourceSize.width: card.isCenter ? 600 : 300
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            Component.onCompleted: source = card.imgSource
            onStatusChanged: if (status === Image.Ready) card.stashReady(1)
            Behavior on opacity { NumberAnimation { duration: card.isCenter ? 200 : 160 } }
        }

        // Etiqueta VIDEO solo mientras no hay miniatura del frame
        Rectangle {
            visible: card.isVideo && !card.videoThumbOk
            anchors.fill: parent
            color: Qt.rgba(0.05, 0.05, 0.10, 0.92)
            Column {
                anchors.centerIn: parent
                spacing: 6
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "\uF03D"; color: Theme.accent; font.family: Theme.font; font.pixelSize: card.isCenter ? 34 : 24 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "VIDEO"; color: Theme.fgDim; font.family: Theme.font; font.pixelSize: 10; font.bold: true }
            }
        }

        // Genera miniatura (primer frame) para videos con ffmpeg
        Component.onCompleted: if (isVideo) thumbProc.requestGen(path)

        Process {
            id: thumbProc
            property string pendingPath: ""
            function requestGen(p) {
                pendingPath = p
                const out = "/tmp/qs_wthumb_" + p.split("/").pop().replace(/[^\w.-]/g, "_") + ".jpg"
                const src = "'" + p.replace(/'/g, "'\\''") + "'"
                const dst = "'" + out.replace(/'/g, "'\\''") + "'"
                command = ["bash", "-c",
                    "[ -f " + dst + " ] && echo yes || " +
                    "{ ffmpeg -y -i " + src + " -vframes 1 -update 1 -vf scale=480:-1 " + dst + " 2>/dev/null && echo yes; } || " +
                    "{ ffmpeg -y -i " + src + " -vframes 1 -vf scale=480:-1 " + dst + " 2>/dev/null && echo yes; }"]
                running = true
            }
            stdout: StdioCollector {
                onStreamFinished: {
                    if (thumbProc.pendingPath !== card.path) return
                    card.videoThumbOk = (this.text.trim() === "yes")
                    if (card.videoThumbOk) card.thumbPath = "/tmp/qs_wthumb_" + thumbProc.pendingPath.split("/").pop().replace(/[^\w.-]/g, "_") + ".jpg"
                }
            }
        }

        Text {
            visible: isCenter
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
            text: path ? path.split("/").pop() : ""
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: Theme.fontSm
            font.bold: true
            elide: Text.ElideMiddle
            style: Text.Outline
            styleColor: Qt.rgba(0, 0, 0, 0.7)
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (card.navDir !== 0) root.nav(card.navDir)
                else root.applyWallpaper(card.path)
            }
        }
    }

    // ── IPC: control manual ──
    IpcHandler {
        target: "wallpapers"
        function apply(): void { root.applyWallpaper(root.currentPath) }
        function next(): void  { root.nav(1) }
        function prev(): void  { root.nav(-1) }
        function info(): string { return JSON.stringify({ n: root.wallpapers.length, sel: root.selectedIndex, path: root.currentPath, applying: root.applying }) }
    }
}
