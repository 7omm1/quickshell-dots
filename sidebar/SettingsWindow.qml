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
    readonly property bool compact: width < 680
    readonly property var sections: [
        {
            name: "Apariencia",
            shortName: "Temas",
            icon: "󰏘"
        },
        {
            name: "Accesibilidad",
            shortName: "Acceso",
            icon: ""
        },
        {
            name: "Audio",
            shortName: "Audio",
            icon: "󰕾"
        },
        {
            name: "Notificaciones",
            shortName: "Avisos",
            icon: "󰂚"
        },
        {
            name: "Sistema",
            shortName: "Sistema",
            icon: "󰌢"
        }
    ]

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

            RowLayout {
                visible: win.compact
                Layout.fillWidth: true
                spacing: 4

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
                    Layout.preferredWidth: 192
                    Layout.fillHeight: true
                    radius: Theme.radiusLg
                    color: Theme.tint
                    border.color: Theme.borderCard

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 8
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
                            spacing: 12

                            Text {
                                Layout.fillWidth: true
                                text: win.sections[win.currentTab].name
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 27
                                font.bold: true
                            }

                            ColumnLayout {
                                visible: win.currentTab === 0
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
                            Rectangle {
                                visible: win.currentTab === 1
                                Layout.fillWidth: true
                                implicitHeight: access.implicitHeight + 28
                                radius: Theme.radiusMd
                                color: Theme.tint
                                border.color: Theme.borderCard

                                AccessibilityPanel {
                                    id: access
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    panelActive: win.currentTab === 1 && win.visible
                                }
                            }
                            ColumnLayout {
                                visible: win.currentTab === 2
                                Layout.fillWidth: true
                                spacing: 10
                                SettingsDevicePicker {
                                    label: "Dispositivo de salida"
                                    devices: Audio.outputs
                                    currentDevice: Audio.output
                                    fallbackName: Audio.outputName
                                    onDeviceSelected: node => Audio.setDefaultOutput(node)
                                }
                                SettingsSettingSlider {
                                    enabled: Audio.hasOutput
                                    label: "Volumen de salida"
                                    level: System.volume
                                    onChanged: level => System.setVolume(level)
                                }
                                SettingRow {
                                    icon: "󰖁"
                                    enabled: Audio.hasOutput
                                    available: enabled
                                    title: "Silenciar salida"
                                    on: System.muted
                                    onToggled: System.toggleMute()
                                }
                                SettingsDevicePicker {
                                    label: "Dispositivo de entrada"
                                    devices: Audio.inputs
                                    currentDevice: Audio.input
                                    fallbackName: Audio.inputName
                                    onDeviceSelected: node => Audio.setDefaultInput(node)
                                }
                                SettingsSettingSlider {
                                    label: "Volumen del micrófono"
                                    level: Audio.inputVolume
                                    enabled: Audio.input !== null
                                    onChanged: level => System.setMicVolume(level)
                                }
                                SettingRow {
                                    icon: "󰍭"
                                    available: enabled
                                    title: "Silenciar micrófono"
                                    on: Audio.inputMuted
                                    enabled: Audio.input !== null
                                    onToggled: System.toggleMicMute()
                                }
                            }
                            SettingsNotifications {
                                visible: win.currentTab === 3
                            }
                            SettingsSystemPage {
                                visible: win.currentTab === 4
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
