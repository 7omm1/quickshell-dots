import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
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
        title: "Importar fondos"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Fondos (*.jpg *.jpeg *.png *.webp *.gif *.bmp *.mp4 *.mkv *.webm *.mov *.avi *.JPG *.JPEG *.PNG *.WEBP *.GIF *.BMP *.MP4 *.MKV *.WEBM *.MOV *.AVI)"]
        onAccepted: {
            const paths = selectedFiles.map(url => decodeURIComponent(String(url).replace(/^file:\/\//, "")));
            card.result = "";
            card.imported = [];
            imports.command = ["bash", Quickshell.shellDir + "/scripts/import-wallpapers.sh", WallApply.libraryPath].concat(paths);
            imports.running = true;
        }
    }

    FileDialog {
        id: loginPicker
        title: "Elegir fondo de inicio de sesión"
        nameFilters: picker.nameFilters
        onAccepted: card.saveLoginMedia("wallpaper", decodeURIComponent(String(selectedFile).replace(/^file:\/\//, "")))
    }

    function saveLoginMedia(kind, path) {
        card.result = "";
        loginMedia.kind = kind;
        loginMedia.command = ["bash", Quickshell.shellDir + "/scripts/set-sddm-media.sh", kind, path];
        loginMedia.running = true;
    }

    Process {
        id: loginMedia
        property string kind: ""
        onExited: function (code) {
            card.result = code !== 0 ? "No se pudo guardar en SDDM. Comprueba que FFmpeg esté disponible y autoriza el cambio."
                : kind === "avatar" ? "Logo de inicio de sesión actualizado." : "Fondo de inicio de sesión actualizado.";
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
                card.result = card.imported.length ? "Se importaron " + card.imported.length + " fondos. Algunos archivos quedaron sin copiar." : "No se pudieron importar los fondos.";
            else
                card.result = card.imported.length === 1 ? "1 fondo disponible en la carpeta de fondos." : card.imported.length + " fondos disponibles en la carpeta de fondos.";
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
                label: imports.running ? "Importando…" : "Importar fondos"
                enabled: !imports.running
                onAct: picker.open()
            }
            MiniBtn {
                icon: "󰉋"
                label: "Abrir carpeta"
                onAct: Qt.openUrlExternally(card.fileUrl(WallApply.libraryPath))
            }
        }

        SettingsHeading {
            text: "Inicio de sesión"
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8

            MiniBtn {
                icon: "󰋩"
                label: loginMedia.running ? "Guardando…" : "Elegir fondo de inicio de sesión"
                enabled: !loginMedia.running
                onAct: loginPicker.open()
            }

            MiniBtn {
                icon: "󰀄"
                label: "Usar logo de perfil"
                enabled: !loginMedia.running && !!System.avatar
                onAct: card.saveLoginMedia("avatar", System.avatar)
            }
        }

        SettingsCaption {
            visible: !!WallApply.error
            text: WallApply.error
        }

        SettingsCaption {
            visible: !!card.result
            text: card.result
        }

        SettingsSelect {
            id: importedChoice
            Layout.fillWidth: true
            visible: count > 0
            model: card.imported.map(path => path.split("/").pop())
            Accessible.name: "Fondo importado"
        }
        MiniBtn {
            visible: importedChoice.visible
            enabled: importedChoice.currentIndex >= 0 && !WallApply.applying
            icon: "󰸉"
            label: "Aplicar fondo seleccionado"
            onAct: WallApply.apply(card.imported[importedChoice.currentIndex])
        }
    }
}
