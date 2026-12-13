import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import QtQuick.Controls as Controls
import "../services"

Rectangle {
    id: card
    property string result: ""
    property var imported: []
    readonly property bool video: /\.(mp4|mkv|webm|mov|avi)$/i.test(WallApply.applied)
    readonly property string fileName: WallApply.applied.split("/").pop()
    Layout.fillWidth: true
    implicitHeight: body.implicitHeight + 28
    radius: Theme.radiusMd
    color: Theme.tint
    border.color: Theme.borderCard

    function fileUrl(path) {
        return "file://" + path.split("/").map(part => encodeURIComponent(part)).join("/");
    }

    FileDialog {
        id: picker
        title: "Importar imágenes de fondo"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Imágenes (*.jpg *.jpeg *.png *.webp *.gif *.bmp *.JPG *.JPEG *.PNG *.WEBP *.GIF *.BMP)"]
        onAccepted: {
            const paths = selectedFiles.map(url => decodeURIComponent(String(url).replace(/^file:\/\//, "")));
            card.result = "";
            card.imported = [];
            imports.command = ["bash", Quickshell.shellDir + "/scripts/import-wallpapers.sh", WallApply.libraryPath].concat(paths);
            imports.running = true;
        }
    }

    Process {
        id: imports
        stdout: StdioCollector {
            id: copied
        }
        onExited: function (code) {
            card.imported = copied.text.split("\n").filter(Boolean);
            if (card.imported.length)
                WallApply.libraryChanged();
            if (code !== 0)
                card.result = card.imported.length ? "Se importaron " + card.imported.length + " imágenes. Algunos archivos quedaron sin copiar." : "No se pudieron importar las imágenes.";
            else
                card.result = card.imported.length === 1 ? "1 imagen disponible en la carpeta de fondos." : card.imported.length + " imágenes disponibles en la carpeta de fondos.";
        }
    }

    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: 14
        spacing: 9

        SettingsHeading {
            text: "Fondo actual"
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.max(150, Math.min(270, width * 0.43))
            clip: true
            color: Theme.bgInput

            Image {
                id: preview
                anchors.fill: parent
                asynchronous: true
                sourceSize.width: 1050
                fillMode: Image.PreserveAspectCrop
                source: !WallApply.applied ? "" : card.video ? card.fileUrl(Quickshell.env("HOME") + "/.cache/quickshell-wallthumbs/" + card.fileName.replace(/[^\w.-]/g, "_") + ".jpg") : card.fileUrl(WallApply.applied)
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: 250
                    }
                }
            }

            SettingsInfoLabel {
                anchors.centerIn: parent
                visible: preview.status !== Image.Ready
                text: preview.status === Image.Loading ? "Cargando vista previa…" : !WallApply.applied ? "Sin fondo registrado" : card.video ? "Fondo de video" : "Vista previa no disponible"
            }
        }

        SettingsCaption {
            visible: !!WallApply.applied
            text: card.fileName
            font.bold: true
        }
        SettingsCaption {
            visible: !!WallApply.applied
            text: WallApply.applied
        }
        SettingsCaption {
            text: "Carpeta de importación\n" + WallApply.libraryPath
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8

            MiniBtn {
                icon: "󰋩"
                label: imports.running ? "Importando…" : "Importar imágenes"
                enabled: !imports.running
                onAct: picker.open()
            }
            MiniBtn {
                icon: "󰉋"
                label: "Abrir carpeta"
                onAct: Qt.openUrlExternally(card.fileUrl(WallApply.libraryPath))
            }
        }

        SettingsCaption {
            visible: !!card.result
            text: card.result
        }

        Controls.ComboBox {
            id: importedChoice
            Layout.fillWidth: true
            visible: count > 0
            model: card.imported.map(path => path.split("/").pop())
            Accessible.name: "Imagen importada"
        }
        MiniBtn {
            visible: importedChoice.visible
            enabled: importedChoice.currentIndex >= 0 && !WallApply.applying
            icon: "󰸉"
            label: "Aplicar imagen seleccionada"
            onAct: WallApply.apply(card.imported[importedChoice.currentIndex])
        }
    }
}
