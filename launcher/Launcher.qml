import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../services"

Scope {
    id: root
    property int selectedIndex: 0

    Variants {
        model: UIState.realScreens
        PanelWindow {
            required property var modelData
            screen: modelData
            visible: UIState.launcherOpen
            color: "transparent"
            WlrLayershell.namespace: "qs-launcher"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: UIState.launcherOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            anchors.top: true; anchors.bottom: true; anchors.left: true; anchors.right: true

            MouseArea {
                anchors.fill: parent
                onClicked: { UIState.launcherOpen = false; si.text = "" }
                z: -1
            }

            Rectangle {
                id: mainPanel
                anchors.horizontalCenter: parent.horizontalCenter
                y: Theme.barH + 22
                width: 580
                height: lc.implicitHeight + 28
                color: Theme.bgShell
                radius: Theme.panelR
                border.color: Theme.borderFocus
                border.width: 1

                ColumnLayout {
                    id: lc
                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 14 }
                    spacing: 12

                    // ── Barra de Búsqueda con Soporte de Teclado ──
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 52
                        color: Theme.bgInput
                        radius: Theme.radiusMd
                        border.color: Theme.accent
                        border.width: 1

                        RowLayout {
                            anchors { fill: parent; margins: 14 }
                            spacing: 12

                            Text {
                                text: si.text.startsWith("=") ? "󰪚" : (si.text.startsWith(">") ? "󰆍" : (si.text.startsWith("?") ? "󰖟" : "󰍉"))
                                color: Theme.accent
                                font.family: Theme.font
                                font.pixelSize: 18
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Text {
                                    anchors.fill: parent
                                    text: "Buscar apps, '= 2+2' calcular, '> cmd' ejecutar, '? web'..."
                                    color: Theme.fgSubtle
                                    font.family: Theme.font
                                    font.pixelSize: 13
                                    visible: si.text.length === 0
                                    verticalAlignment: Text.AlignVCenter
                                }
                                TextInput {
                                    id: si
                                    anchors.fill: parent
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 15
                                    verticalAlignment: Text.AlignVCenter
                                    Keys.onEscapePressed: { UIState.launcherOpen = false; text = "" }
                                    Keys.onDownPressed: {
                                        if (lm.results.length > 0) root.selectedIndex = (root.selectedIndex + 1) % lm.results.length
                                    }
                                    Keys.onUpPressed: {
                                        if (lm.results.length > 0) root.selectedIndex = (root.selectedIndex - 1 + lm.results.length) % lm.results.length
                                    }
                                    Keys.onTabPressed: {
                                        if (lm.results.length > 0) root.selectedIndex = (root.selectedIndex + 1) % lm.results.length
                                    }
                                    Keys.onReturnPressed: {
                                        if (lm.results.length > 0 && root.selectedIndex < lm.results.length) {
                                            lm.results[root.selectedIndex].launch()
                                            UIState.launcherOpen = false
                                            text = ""
                                        }
                                    }
                                    onTextChanged: {
                                        root.selectedIndex = 0
                                        lm.refresh(text)
                                    }
                                }
                            }

                            Rectangle {
                                width: escLbl.implicitWidth + 14; height: 24; radius: 6; color: Theme.bgSurface
                                Text { id: escLbl; anchors.centerIn: parent; text: "ESC"; color: Theme.fgMute; font.family: Theme.font; font.pixelSize: 10; font.bold: true }
                            }
                        }
                    }

                    // ── Lista de Resultados (Con selección por flechas ↑/↓ y ratón) ──
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: lm.results
                            Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool isSel: index === root.selectedIndex

                                Layout.fillWidth: true
                                implicitHeight: 50
                                radius: Theme.radiusMd
                                color: isSel ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)
                                             : (rma.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.02))
                                border.color: isSel ? Theme.borderFocus : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                                    spacing: 12

                                    Image {
                                        visible: (modelData.icon || "") !== ""
                                        source: modelData.icon || ""
                                        width: 28; height: 28
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                    }

                                    Text {
                                        visible: (modelData.icon || "") === ""
                                        text: modelData.glyph || "󰣆"
                                        color: Theme.accent
                                        font.family: Theme.font
                                        font.pixelSize: 22
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text {
                                            text: modelData.name
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 13
                                            font.bold: true
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                        Text {
                                            visible: (modelData.desc || "") !== ""
                                            text: modelData.desc || ""
                                            color: Theme.fgDim
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }

                                    Rectangle {
                                        width: 28; height: 22; radius: 6
                                        color: isSel ? Theme.accent : Theme.bgSurface
                                        Text {
                                            anchors.centerIn: parent
                                            text: isSel ? "↵" : (index + 1) + ""
                                            color: isSel ? "#0b0b10" : Theme.fgMute
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }
                                }

                                MouseArea {
                                    id: rma
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: root.selectedIndex = index
                                    onClicked: {
                                        modelData.launch()
                                        UIState.launcherOpen = false
                                        si.text = ""
                                    }
                                }
                            }
                        }
                    }

                    // ── Pie de atajos ──
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16
                        Text { text: "↑↓ Navegar"; color: Theme.fgMute; font.family: Theme.font; font.pixelSize: 10 }
                        Text { text: "↵ Ejecutar"; color: Theme.fgMute; font.family: Theme.font; font.pixelSize: 10 }
                        Item { Layout.fillWidth: true }
                        Text { text: "Modos:  = Calc   > Bash   ? Web"; color: Theme.iris; font.family: Theme.font; font.pixelSize: 10 }
                    }
                }
            }

            onVisibleChanged: {
                if (visible) {
                    si.text = ""
                    root.selectedIndex = 0
                    lm.refresh("")
                    si.forceActiveFocus()
                }
            }
        }
    }

    QtObject {
        id: lm
        property var results: []

        function refresh(q) {
            const raw = (q || "").trim()

            // 1. Modo Calculadora (= expresión)
            if (raw.startsWith("=")) {
                const expr = raw.substring(1).trim()
                let val = "..."
                try {
                    if (/^[0-9+\-*/().\s%]+$/.test(expr) && expr.length > 0) {
                        val = String(Function('"use strict"; return (' + expr + ')')())
                    }
                } catch (e) { val = "Expresión inválida" }
                results = [{
                    name: "= " + val,
                    desc: "Presiona Enter para copiar al portapapeles (wl-copy)",
                    icon: "",
                    glyph: "󰪚",
                    launch: () => UIState.runCmd("wl-copy '" + val + "'")
                }]
                return
            }

            // 2. Modo Comando directo (> comando)
            if (raw.startsWith(">")) {
                const cmd = raw.substring(1).trim()
                results = [{
                    name: "Ejecutar: " + (cmd || "..."),
                    desc: "Ejecutar comando directamente en segundo plano",
                    icon: "",
                    glyph: "󰆍",
                    launch: () => { if (cmd) UIState.runCmd(cmd) }
                }]
                return
            }

            // 3. Modo Búsqueda Web (? consulta)
            if (raw.startsWith("?")) {
                const query = raw.substring(1).trim()
                results = [{
                    name: "Buscar en la Web: " + (query || "..."),
                    desc: "Abrir en el navegador por defecto con DuckDuckGo",
                    icon: "",
                    glyph: "󰖟",
                    launch: () => { if (query) UIState.runCmd("xdg-open 'https://duckduckgo.com/?q=" + encodeURIComponent(query) + "'") }
                }]
                return
            }

            // 4. Modo Aplicaciones (muestra apps sugeridas incluso cuando está vacío)
            const ql = raw.toLowerCase()
            const es = DesktopEntries.applications.values || DesktopEntries.applications
            let out = []
            for (let i = 0; i < es.length; i++) {
                const e = es[i]
                if (e.noDisplay) continue
                const match = ql === "" ||
                              e.name.toLowerCase().includes(ql) ||
                              (e.genericName || "").toLowerCase().includes(ql) ||
                              (e.comment || "").toLowerCase().includes(ql)
                if (match) {
                    out.push({
                        name: e.name,
                        icon: Quickshell.iconPath(e.icon, ""),
                        glyph: "󰣆",
                        desc: e.genericName || e.comment || "",
                        launch: () => e.launch()
                    })
                }
            }
            if (ql !== "") {
                out.sort((a, b) => a.name.toLowerCase().indexOf(ql) - b.name.toLowerCase().indexOf(ql))
            }
            results = out.slice(0, 7)
        }
    }
}

