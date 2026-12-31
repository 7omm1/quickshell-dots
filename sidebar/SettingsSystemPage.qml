import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../services"

ColumnLayout {
    id: page
    property bool active: false
    Binding { target: System; property: "settingsSystemVisible"; value: page.active }
    property var details: ({})
    readonly property string logoName: /^[a-zA-Z0-9][a-zA-Z0-9_.-]*$/.test(details.logo || "") ? details.logo : ""
    spacing: 14

    onActiveChanged: if (active)
        probe.running = true

    Process {
        id: probe
        command: ["sh", Quickshell.shellDir + "/scripts/settings-system-info.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                const result = {};
                for (const line of text.split("\n")) {
                    const separator = line.indexOf("|");
                    if (separator > 0)
                        result[line.slice(0, separator)] = line.slice(separator + 1).trim();
                }
                page.details = result;
            }
        }
    }

    Rectangle {
        id: banner
        Layout.fillWidth: true
        implicitHeight: hero.implicitHeight + 40
        radius: Theme.radiusXl
        color: Theme.accentSoft
        border.color: Theme.accentLine

        GridLayout {
            id: hero
            anchors.fill: parent
            anchors.margins: 20
            columns: banner.width >= 510 ? 2 : 1
            rowSpacing: 14
            columnSpacing: 20

            Rectangle {
                id: emblem
                Layout.alignment: hero.columns === 2 ? Qt.AlignVCenter : Qt.AlignHCenter
                implicitWidth: 144
                implicitHeight: 144
                radius: width / 2
                color: Theme.tint
                border.color: Theme.accentLine

                SequentialAnimation on scale {
                    running: page.active
                    loops: Animation.Infinite
                    NumberAnimation {
                        to: 1.045
                        duration: 1250
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        to: 1
                        duration: 1250
                        easing.type: Easing.InOutSine
                    }
                    onStopped: emblem.scale = 1
                }

                Image {
                    id: logo
                    anchors.fill: parent
                    anchors.margins: 24
                    source: page.details.logoFile ? "file://" + page.details.logoFile : page.logoName ? Quickshell.iconPath(page.logoName, true) : ""
                    fillMode: Image.PreserveAspectFit
                    Accessible.name: page.details.distro || System.distro
                }
                Text {
                    anchors.centerIn: parent
                    visible: logo.status !== Image.Ready
                    text: System.distroGlyph
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 84
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 7

                SettingsInfoLabel {
                    Layout.fillWidth: true
                    text: page.details.distro || System.distro
                    font.pixelSize: 28
                    font.bold: true
                    horizontalAlignment: hero.columns === 2 ? Text.AlignLeft : Text.AlignHCenter
                }
                SettingsInfoLabel {
                    Layout.fillWidth: true
                    text: [System.hostname, page.details.desktop, page.details.arch].filter(Boolean).join("  ·  ")
                    color: Theme.fgDim
                    horizontalAlignment: hero.columns === 2 ? Text.AlignLeft : Text.AlignHCenter
                }
                Controls.Button {
                    id: refreshButton
                    Layout.alignment: hero.columns === 2 ? Qt.AlignLeft : Qt.AlignHCenter
                    padding: 9
                    text: probe.running ? "Actualizando…" : "Actualizar información"
                    enabled: !probe.running
                    onClicked: probe.running = true
                    contentItem: SettingsInfoLabel {
                        text: "󰑐  " + refreshButton.text
                        color: refreshButton.enabled ? Theme.fg : Theme.fgDim
                    }
                    background: Rectangle {
                        radius: Theme.radiusSm
                        color: refreshButton.hovered ? Theme.accentMedium : Theme.tintHover
                        border.color: refreshButton.visualFocus ? Theme.accent : Theme.borderCard
                        Behavior on color {
                            ColorAnimation {
                                duration: 160
                            }
                        }
                    }
                }
            }
        }
    }

    SettingsHeading {
        text: "Uso de recursos en vivo"
    }

    GridLayout {
        Layout.fillWidth: true
        columns: width >= 650 ? 4 : 2
        rowSpacing: 8
        columnSpacing: 8

        SettingsMeter {
            icon: "󰻠"
            label: "CPU"
            usage: System.cpu
            detail: System.cpuTemp > 0 ? System.cpuTemp + " °C" : ""
        }
        SettingsMeter {
            icon: "󰍛"
            label: "Memoria"
            usage: System.ram
            detail: page.details.ram || ""
        }
        SettingsMeter {
            visible: System.hasGpu || !!page.details.gpu
            icon: "󰢮"
            label: "GPU"
            usage: System.hasGpu ? System.gpu : -1
            detail: usage < 0 ? "Sin lectura de uso" : ""
        }
        SettingsMeter {
            icon: "󰋊"
            label: "Disco raíz"
            usage: System.disk
            detail: page.details.rootFree ? page.details.rootFree + " libres" : ""
        }
    }

    SettingsInfoGroup {
        heading: "Especificaciones del dispositivo"
        icon: "󰌢"
        entries: [["Fabricante", page.details.vendor], ["Modelo", page.details.model], ["Procesador", page.details.cpu], ["Procesadores lógicos disponibles", page.details.threads], ["Memoria RAM", page.details.ram], ["Memoria de intercambio", page.details.swap], ["Gráficos", page.details.gpu], ["Firmware", page.details.firmware], ["Fecha del firmware", page.details.firmwareDate], ["Modo de arranque", page.details.boot]]
    }

    SettingsInfoGroup {
        heading: "Sistema operativo y sesión"
        icon: "󰣇"
        entries: [["Distribución", page.details.distro || System.distro], ["Versión", page.details.release], ["Kernel", System.kernel], ["Arquitectura", page.details.arch], ["Nombre del equipo", System.hostname], ["Usuario", System.username], ["Entorno de escritorio", page.details.desktop], ["Tipo de sesión", page.details.session], ["Tiempo activo", System.uptime]]
    }

    SettingsInfoGroup {
        heading: "Almacenamiento, red y energía"
        icon: "󰒋"
        entries: [["Capacidad de la raíz", page.details.rootTotal], ["Espacio libre en la raíz", page.details.rootFree], ["Sistema de archivos", page.details.rootFs], ["Conexión", System.netSsid], ["Tráfico de red", System.netSpeed], ["Batería", System.hasBattery ? System.batPercent + "% · " + (System.batCharging ? "Cargando" : System.batTimeLabel) : ""], ["Perfil de energía", System.powerProfileAvailable ? ({
                        "power-saver": "Ahorro",
                        "balanced": "Equilibrado",
                        "performance": "Rendimiento"
                    })[System.powerProfile] || System.powerProfile : ""]]
    }

    SettingsInfoGroup {
        heading: "Pantallas y sonido"
        icon: "󰍹"
        entries: UIState.realScreens.map(screen => [screen.name, screen.width + " × " + screen.height + " · escala " + screen.devicePixelRatio + "×"]).concat([["Salida de audio", Audio.outputName], ["Entrada de audio", Audio.inputName]])
    }
}
