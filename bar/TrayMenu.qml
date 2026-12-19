import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "../services"

// Menú contextual para los iconos del system tray.
//
// Se dibuja en QML (PopupWindow + QsMenuOpener) en vez de usar el menú
// nativo de Qt porque la barra es una layer-shell surface y Qt no puede
// crear un xdg_popup para un QMenu desde ahí en Wayland.
PopupWindow {
    id: root

    // QsMenuHandle del SystemTrayItem (item.menu)
    property var menuModel: null
    property var windowGroup: null
    // Item al que se ancla el menú (el icono del tray o una fila del submenú)
    property Item anchorItem: null
    property bool isSubmenu: false
    // Referencia al menú de nivel superior, para cerrar toda la cadena
    property var rootMenu: root

    property var submenuEntry: null
    property Item submenuAnchor: null

    visible: false
    color: "transparent"
    implicitWidth: {
        let needed = windowGroup ? closeLabel.implicitWidth + 28 : 0
        for (let i = 0; i < menuRepeater.count; i++) {
            const row = menuRepeater.itemAt(i)
            if (row) needed = Math.max(needed, row.preferredWidth + 12)
        }
        return Math.max(120, Math.min(280, needed))
    }
    implicitHeight: contentColumn.implicitHeight + 12
    grabFocus: false

    anchor.item: root.anchorItem
    anchor.edges: root.isSubmenu ? (Edges.Right | Edges.Top) : (Edges.Bottom | Edges.Left)
    anchor.gravity: Edges.Bottom | Edges.Right
    anchor.adjustment: PopupAdjustment.Slide | PopupAdjustment.Flip

    function openFor(menuHandle, item, group) {
        if (!menuHandle && !group) return
        // Segundo click en el mismo icono: cerrar en vez de reabrir.
        if (visible && menuModel === menuHandle && anchorItem === item) {
            closeAll()
            return
        }
        closeAll()
        menuModel = menuHandle
        windowGroup = group || null
        anchorItem = item
        visible = true
    }

    function closeAll() {
        hideSubmenu()
        visible = false
    }

    function hideSubmenu() {
        if (submenuLoader.item) submenuLoader.item.closeAll()
        submenuEntry = null
        submenuAnchor = null
    }

    function showSubmenu(entry, rowItem) {
        if (!entry || !entry.hasChildren) {
            hideSubmenu()
            return
        }

        submenuEntry = entry
        submenuAnchor = rowItem

        if (submenuLoader.item) {
            submenuLoader.item.menuModel = entry
            submenuLoader.item.anchorItem = rowItem
            submenuLoader.item.visible = true
        } else {
            submenuLoader.active = true
        }
    }

    onClosed: hideSubmenu()

    // Cierra el menú al hacer click fuera de él. Solo el menú raíz toma el
    // grab; el submenú se añade a la lista de ventanas permitidas para que
    // los clicks dentro de él no lo cancelen.
    HyprlandFocusGrab {
        active: !root.isSubmenu && root.visible
        windows: {
            const list = [root]
            if (submenuLoader.item) list.push(submenuLoader.item)
            return list
        }
        onCleared: root.closeAll()
    }

    QsMenuOpener {
        id: opener
        menu: root.menuModel
    }

    Rectangle {
        anchors.fill: parent
        radius: 10
        color: Qt.rgba(Theme.bgShell.r, Theme.bgShell.g, Theme.bgShell.b, 0.97)
        border.color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.18)
        border.width: 1

        Column {
            id: contentColumn
            x: 6
            y: 6
            width: parent.width - 12
            spacing: 2

            Repeater {
                id: menuRepeater
                model: opener.children

                Item {
                    property real jellyX: 1
                    property real jellyY: 1
                    id: row
                    required property var modelData
                    readonly property real preferredWidth: modelData.isSeparator ? 0
                        : menuLabel.implicitWidth + 16
                          + (modelData.buttonType !== QsMenuButtonType.None ? 22 : 0)
                          + (modelData.icon !== "" ? 24 : 0)
                          + (modelData.hasChildren ? 16 : 0)
                    width: contentColumn.width
                    height: modelData.isSeparator ? 9 : 30

                    transform: Scale {
                        origin.x: row.width / 2
                        origin.y: row.height / 2
                        xScale: row.jellyX
                        yScale: row.jellyY
                    }

                    Rectangle {
                        visible: row.modelData.isSeparator
                        anchors.centerIn: parent
                        width: parent.width
                        height: 1
                        color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.14)
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 6
                        visible: !row.modelData.isSeparator
                        color: (rowMa.containsMouse && row.modelData.enabled)
                            ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.09)
                            : "transparent"
                    }

                    RowLayout {
                        visible: !row.modelData.isSeparator
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        Text {
                            visible: row.modelData.buttonType !== QsMenuButtonType.None
                            width: 14
                            horizontalAlignment: Text.AlignHCenter
                            text: row.modelData.checkState === Qt.Checked
                                ? "✓"
                                : (row.modelData.checkState === Qt.PartiallyChecked ? "◐" : " ")
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 11
                        }

                        Image {
                            visible: row.modelData.icon !== ""
                            source: row.modelData.icon
                            sourceSize.width: 16
                            sourceSize.height: 16
                            width: 16
                            height: 16
                            smooth: true
                        }

                        Text {
                            id: menuLabel
                            Layout.fillWidth: true
                            text: row.modelData.text
                            color: row.modelData.enabled ? Theme.fg : Theme.fgSubtle
                            font.family: Theme.font
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: row.modelData.hasChildren
                            text: "›"
                            color: Theme.fgDim
                            font.family: Theme.font
                            font.pixelSize: 14
                        }
                    }

                    GummyMouseArea {
                        id: rowMa
                        anchors.fill: parent
                        intensity: 0.5
                        hoverEnabled: !row.modelData.isSeparator
                        enabled: !row.modelData.isSeparator && row.modelData.enabled
                        cursorShape: (enabled && row.modelData.hasChildren)
                            ? Qt.PointingHandCursor
                            : Qt.ArrowCursor

                        onContainsMouseChanged: {
                            if (!containsMouse) return
                            if (!row.modelData.enabled) return
                            if (row.modelData.hasChildren) root.showSubmenu(row.modelData, row)
                            else root.hideSubmenu()
                        }

                        onClicked: {
                            if (!row.modelData.enabled) return
                            if (row.modelData.hasChildren) {
                                root.showSubmenu(row.modelData, row)
                            } else {
                                row.modelData.triggered()
                                root.rootMenu.closeAll()
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: !!root.windowGroup
                width: contentColumn.width
                height: visible ? 30 : 0
                radius: 6
                color: closeMa.containsMouse ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.09) : "transparent"

                Text {
                    id: closeLabel
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    text: root.windowGroup && root.windowGroup.windows.length > 1 ? "Cerrar ventanas" : "Cerrar ventana"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 11
                }

                MouseArea {
                    id: closeMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        const windows = root.windowGroup.windows
                        for (let i = 0; i < windows.length; i++)
                            if (windows[i].wayland) windows[i].wayland.close()
                        root.closeAll()
                    }
                }
            }
        }

        Loader {
            id: submenuLoader
            active: false
            width: 0
            height: 0
            source: "TrayMenu.qml"

            onLoaded: {
                item.isSubmenu = true
                item.rootMenu = root.rootMenu
                item.menuModel = root.submenuEntry
                item.anchorItem = root.submenuAnchor
                item.visible = true
            }
        }
    }
}
