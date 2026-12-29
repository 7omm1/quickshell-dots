import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls as Controls
import "../services"

Window {
    id: win
    signal closeRequested
    property int currentTab: 0
    readonly property bool compact: width < 680 || height < 480
    readonly property var sections: [
        {
            name: "Apariencia",
            shortName: "Temas",
            icon: "󰏘",
            key: "appearance"
        },
        {
            name: "Red e Internet",
            shortName: "Red",
            icon: "󰖩",
            key: "network"
        },
        {
            name: "Pantallas",
            shortName: "Pantallas",
            icon: "󰍹",
            key: "displays"
        },
        {
            name: "Aplicaciones e inicio",
            shortName: "Apps",
            icon: "󰀻",
            key: "apps"
        },
        {
            name: "Fecha, hora e idioma",
            shortName: "Región",
            icon: "󰥔",
            key: "region"
        },
        {
            name: "Usuarios y cuentas",
            shortName: "Usuarios",
            icon: "󰀄",
            key: "users"
        },
        {
            name: "Sistema",
            shortName: "Sistema",
            icon: "󰌢",
            key: "system"
        }
    ]
    readonly property string sectionKey: sections[currentTab].key

    onVisibleChanged: {
        if (visible)
            pageEnter.restart();
    }

    function selectTab(index) {
        if (index === currentTab)
            return;
        currentTab = index;
        scroll.contentY = 0;
        pageEnter.restart();
    }
    title: "Ajustes de Quickshell"
    width: 1000
    height: 740
    minimumWidth: 380
    minimumHeight: 360
    color: Theme.bgShell
    onClosing: function (close) {
        close.accepted = false;
        win.closeRequested();
    }
    Shortcut {
        sequence: "Ctrl+Tab"
        onActivated: win.selectTab((win.currentTab + 1) % win.sections.length)
    }
    Shortcut {
        sequence: "Ctrl+Shift+Tab"
        onActivated: win.selectTab((win.currentTab + win.sections.length - 1) % win.sections.length)
    }
    Shortcut {
        sequence: "Escape"
        onActivated: win.closeRequested()
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bgShell

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: win.compact ? 12 : 22
            spacing: 16

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    implicitWidth: 42
                    implicitHeight: 42
                    radius: Theme.radiusMd
                    color: Theme.accentMedium

                    Text {
                        anchors.centerIn: parent
                        text: "󰒓"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 24
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "Ajustes"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 26
                    font.bold: true
                }

                Controls.Button {
                    id: closeButton
                    text: "Cerrar"
                    padding: 10
                    onClicked: win.closeRequested()
                    contentItem: Text {
                        text: "󰅖  " + closeButton.text
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 12
                    }
                    background: Rectangle {
                        radius: Theme.radiusSm
                        color: closeButton.hovered ? Theme.accentMedium : Theme.tint
                        border.color: closeButton.visualFocus ? Theme.accent : Theme.borderCard
                        Behavior on color {
                            ColorAnimation {
                                duration: 160
                            }
                        }
                    }
                }
            }

            SettingsTextField {
                id: search
                Layout.fillWidth: true
                placeholderText: "Buscar una sección…"
                Accessible.name: "Buscar una sección de ajustes"
                onAccepted: {
                    const query = text.trim().toLocaleLowerCase();
                    const index = win.sections.findIndex(section =>
                        section.name.toLocaleLowerCase().includes(query) || section.shortName.toLocaleLowerCase().includes(query));
                    if (query && index >= 0)
                        win.selectTab(index);
                }
            }

            GridLayout {
                visible: win.compact
                Layout.fillWidth: true
                columns: 4
                uniformCellWidths: true
                uniformCellHeights: true
                columnSpacing: 7
                rowSpacing: 6

                Repeater {
                    model: win.sections
                    delegate: SettingsSectionButton {
                        required property int index
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        section: modelData
                        compact: win.compact
                        selected: index === win.currentTab
                        onClicked: win.selectTab(index)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 18

                Rectangle {
                    visible: !win.compact
                    Layout.preferredWidth: 214
                    Layout.fillHeight: true
                    radius: Theme.radiusLg
                    color: Theme.tint
                    border.color: Theme.borderCard

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 9
                        uniformCellSizes: true

                        Repeater {
                            model: win.sections
                            delegate: SettingsSectionButton {
                                required property int index
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredHeight: 1
                                section: modelData
                                compact: win.compact
                                selected: index === win.currentTab
                                onClicked: win.selectTab(index)
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Theme.radiusLg
                    color: Theme.tintSoft
                    border.color: Theme.borderCard

                    Flickable {
                        id: scroll
                        anchors.fill: parent
                        anchors.margins: win.compact ? 10 : 16
                        clip: true
                        contentWidth: width
                        contentHeight: contents.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        flickableDirection: Flickable.VerticalFlick

                        ColumnLayout {
                            id: contents
                            ParallelAnimation {
                                id: pageEnter
                                NumberAnimation {
                                    target: contents
                                    property: "opacity"
                                    from: 0.4
                                    to: 1
                                    duration: 200
                                }
                                NumberAnimation {
                                    target: pageShift
                                    property: "y"
                                    from: 12
                                    to: 0
                                    duration: 240
                                    easing.type: Easing.OutCubic
                                }
                            }
                            transform: Translate {
                                id: pageShift
                            }

                            width: scroll.width
                            height: Math.max(scroll.height, implicitHeight)
                            spacing: 14

                            Text {
                                Layout.fillWidth: true
                                text: win.sections[win.currentTab].name
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 27
                                font.bold: true
                            }

                            ColumnLayout {
                                visible: win.sectionKey === "appearance"
                                Layout.fillWidth: true
                                spacing: 12

                                SettingsWallpaper {}

                                SettingsHeading {
                                    text: "Paletas de color"
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: scroll.width < 460 ? 1 : 2
                                    columnSpacing: 8
                                    rowSpacing: 8
                                    Repeater {
                                        model: Theme.themeList
                                        delegate: SettingsPaletteCard {}
                                    }
                                }
                            }
                            SettingsDesktopPage {
                                kind: win.sectionKey === "appearance" || win.sectionKey === "system" ? "" : win.sectionKey
                                visible: kind !== ""
                                active: visible && win.visible
                            }
                            SettingsSystemPage {
                                visible: win.sectionKey === "system"
                                active: visible && win.visible
                                Layout.fillWidth: true
                            }
                        }
                        Controls.ScrollBar.vertical: Controls.ScrollBar {}
                    }
                }
            }
        }
    }
}
