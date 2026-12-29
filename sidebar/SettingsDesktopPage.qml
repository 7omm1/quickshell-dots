import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import QtQuick.Dialogs
import "../services"

ColumnLayout {
    id: page
    property string kind: ""
    property bool active: false
    property var cards: []
    property string status: ""
    property bool monitorPending: false
    property int monitorSeconds: 0
    readonly property string script: Quickshell.shellDir + "/scripts/settings-desktop.py"
    Layout.fillWidth: true
    Layout.fillHeight: true
    spacing: 14

    onKindChanged: {
        cards = [];
        status = "";
        refresh();
    }
    onActiveChanged: if (active)
        refresh()

    function refresh() {
        if (active && kind && !probe.running) {
            probe.requested = kind;
            probe.command = ["python3", script, "read", kind];
            probe.running = true;
        }
    }

    function invoke(action, values) {
        if (change.running)
            return;
        change.command = ["python3", script, "write", JSON.stringify({
                name: action.name,
                args: action.args,
                values
            })];
        status = "Procesando…";
        change.running = true;
    }

    function monitorAction(name) {
        invoke({
            name,
            args: []
        }, []);
    }

    Process {
        id: probe
        property string requested: ""
        stdout: StdioCollector {
            id: probeResult
        }
        onExited: {
            if (requested !== page.kind) {
                Qt.callLater(page.refresh);
                return;
            }
            try {
                const result = JSON.parse(probeResult.text);
                page.cards = result.cards || [];
                if (result.error)
                    page.status = result.error;
            } catch (error) {
                page.status = "No se pudo consultar la configuración.";
            }
        }
    }

    Process {
        id: change
        stdout: StdioCollector {
            id: changeResult
        }
        onExited: {
            try {
                const result = JSON.parse(changeResult.text);
                page.status = result.error || result.message;
                if (result.avatar)
                    System.avatar = result.avatar;
                if (result.pending !== undefined) {
                    page.monitorPending = result.pending;
                    if (result.pending) {
                        page.monitorSeconds = 15;
                        previewTimeout.restart();
                    }
                    else
                        previewTimeout.stop();
                }
            } catch (error) {
                page.status = "La herramienta no devolvió un resultado válido.";
            }
            page.refresh();
        }
    }

    Timer {
        id: previewTimeout
        interval: 1000
        repeat: true
        onTriggered: {
            page.monitorSeconds--;
            if (page.monitorSeconds > 0)
                return;
            stop();
            page.monitorPending = false;
            page.status = "Terminó la prueba de pantalla.";
            page.refresh();
        }
    }

    FileDialog {
        id: avatarPicker
        title: "Elegir foto de perfil"
        fileMode: FileDialog.OpenFile
        nameFilters: ["Imágenes (*.png *.jpg *.jpeg *.gif *.webp *.PNG *.JPG *.JPEG *.GIF *.WEBP)"]
        onAccepted: {
            const path = decodeURIComponent(String(selectedFile).replace(/^file:\/\//, ""));
            page.invoke({
                name: "avatar",
                args: [path]
            }, []);
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        SettingsCaption {
            text: page.status || (probe.running ? "Consultando configuración…" : "")
        }
        MiniBtn {
            icon: "󰑐"
            label: "Actualizar"
            enabled: !probe.running && !change.running
            onAct: page.refresh()
        }
    }

    Flow {
        visible: page.monitorPending
        Layout.fillWidth: true
        spacing: 8

        SettingsCaption {
            text: "Se restaurará la configuración anterior en " + page.monitorSeconds + " s."
        }
        MiniBtn {
            label: "Conservar este modo"
            enabled: !change.running
            onAct: page.monitorAction("monitor-confirm")
        }
        MiniBtn {
            label: "Restaurar ahora"
            enabled: !change.running
            onAct: page.monitorAction("monitor-revert")
        }
    }

    Rectangle {
        visible: page.kind === "users"
        Layout.fillWidth: true
        readonly property int inset: width >= 470 ? 22 : 14
        implicitHeight: profile.implicitHeight + inset * 2
        radius: Theme.radiusLg
        color: Theme.tint
        border.color: Theme.borderCard

        RowLayout {
            id: profile
            anchors.fill: parent
            anchors.margins: parent.inset
            spacing: parent.width >= 470 ? 22 : 12

            Rectangle {
                implicitWidth: profile.width >= 470 ? 120 : 78
                implicitHeight: implicitWidth
                radius: Theme.radiusMd
                clip: true
                color: Theme.bgInput

                Text {
                    anchors.centerIn: parent
                    text: "󰀄"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: parent.width >= 100 ? 54 : 36
                    visible: portrait.status !== Image.Ready
                }
                Image {
                    id: portrait
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 256
                    source: System.avatar ? "file://" + System.avatar.split("/").map(part => encodeURIComponent(part)).join("/") : ""
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10
                SettingsHeading {
                    text: "Foto de perfil"
                    font.pixelSize: 21
                }
                SettingsCaption {
                    text: System.avatar || "Selecciona la imagen que usará el perfil de Quickshell."
                }
                MiniBtn {
                    label: "Elegir imagen…"
                    implicitHeight: 44
                    enabled: !change.running
                    onAct: avatarPicker.open()
                }
            }
        }
    }

    SettingRow {
        visible: page.kind === "region"
        icon: "󰥔"
        title: "Reloj de 24 horas"
        on: Clock.use24Hour
        onToggled: Clock.use24Hour = !Clock.use24Hour
    }

    SettingRow {
        visible: page.kind === "displays"
        icon: "󰖔"
        title: "Modo nocturno"
        on: UIState.nightLight
        onToggled: UIState.toggleNightLight()
    }

    ColumnLayout {
        visible: page.kind === "displays"
        Layout.fillWidth: true
        SettingsCaption { text: "Intensidad de luz nocturna: " + Math.round((6500 - UIState.nightLightTemperature) / 55) + "%" }
        Controls.Slider {
            Layout.fillWidth: true
            from: 0
            to: 100
            stepSize: 1
            value: (6500 - UIState.nightLightTemperature) / 55
            Accessible.name: "Intensidad de luz nocturna"
            onMoved: UIState.setNightLightTemperature(6500 - value * 55)
        }
    }

    GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        columns: page.kind === "users" && width >= 640 ? 2 : 1
        uniformCellWidths: true
        columnSpacing: 14
        rowSpacing: 14

        Repeater {
            model: page.cards
            delegate: SettingsDesktopCard {
                Layout.preferredWidth: 1
                busy: change.running || (page.monitorPending && page.kind === "displays")
                onInvoked: (action, values) => page.invoke(action, values)
            }
        }
    }
}
