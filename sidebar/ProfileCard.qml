import Quickshell
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../services"

// Cabecera de perfil estilo mockup: avatar circular centrado con GIF animado,
// anillo punteado girando en sentido horario, nombre de usuario y una línea
// con el logo de la distro (CDN público de Simple Icons) + uptime de sesión.
Rectangle {
    id: root
    implicitHeight: headCol.implicitHeight + 4
    color: "transparent"
    border.width: 0
    signal clicked

    function hex6(c) {
        const p = v => {
            const s = Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16)
            return s.length < 2 ? "0" + s : s
        }
        return p(c.r) + p(c.g) + p(c.b)
    }

    // Slug de Simple Icons según la distro detectada (caída a Tux de Linux)
    readonly property var slugMap: ({
        nixos: "nixos", arch: "archlinux", debian: "debian", ubuntu: "ubuntu",
        fedora: "fedora", gentoo: "gentoo", opensuse: "suse",
        linuxmint: "linuxmint", manjaro: "manjaro"
    })
    readonly property string logoSlug: slugMap[System.distroId] || "linux"
    // cdn.simpleicons.org sirve el SVG con el color pedido (sin "#")
    readonly property string logoUrl: "https://cdn.simpleicons.org/" + logoSlug + "/" + hex6(Theme.accent)

    readonly property string avatarPath: System.avatar
    readonly property bool hasAvatar: avatarPath !== ""
    readonly property bool avatarIsGif: hasAvatar && avatarPath.toLowerCase().endsWith(".gif")

    ColumnLayout {
        id: headCol
        anchors { left: parent.left; right: parent.right; top: parent.top }
        spacing: 7

        // ── Avatar con anillo punteado giratorio ──
        Item {
            implicitWidth: 84
            implicitHeight: 84
            Layout.alignment: Qt.AlignHCenter

            // Disco estático que bordea la imagen/GIF
            Rectangle {
                id: disc
                anchors.centerIn: parent
                width: 72; height: 72; radius: 36
                color: Theme.tint
                border.color: Theme.borderFocus
                border.width: 1.5
            }

            // Anillo de guiones girando en sentido horario, FUERA del disco estático
            Item {
                id: dashSpin
                width: 84; height: 84
                anchors.centerIn: parent

                Repeater {
                    model: 24
                    delegate: Item {
                        required property int index
                        width: 84; height: 84
                        anchors.centerIn: parent
                        rotation: index * 15

                        Rectangle {
                            x: 38.5
                            y: 1.5
                            width: 6
                            height: 2.2
                            radius: 1.1
                            color: Theme.accent
                            opacity: 0.9
                        }
                    }
                }

                // Rotación continua horaria (rotación positiva = clockwise)
                SequentialAnimation on rotation {
                    loops: Animation.Infinite
                    NumberAnimation { from: 0; to: 360; duration: 14000; easing.type: Easing.Linear }
                }
            }

            // Avatar: GIF animado o imagen estática, recortado en círculo
            Loader {
                anchors.fill: disc
                active: root.hasAvatar
                sourceComponent: root.avatarIsGif ? gifAvatar : stillAvatar
            }

            Component {
                id: gifAvatar
                Item {
                    AnimatedImage {
                        id: gif
                        anchors.fill: parent
                        source: root.avatarPath
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        playing: true
                        visible: false
                    }
                    Rectangle { id: gifMask; anchors.fill: parent; radius: width / 2; visible: false }
                    OpacityMask { anchors.fill: parent; source: gif; maskSource: gifMask; visible: gif.status === Image.Ready }
                }
            }

            Component {
                id: stillAvatar
                Item {
                    Image {
                        id: img
                        anchors.fill: parent
                        source: root.avatarPath
                        sourceSize: Qt.size(176, 176)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: false
                    }
                    Rectangle { id: imgMask; anchors.fill: parent; radius: width / 2; visible: false }
                    OpacityMask { anchors.fill: parent; source: img; maskSource: imgMask; visible: img.status === Image.Ready }
                }
            }

            // Fallback sin avatar: glifo de la distro
            Text {
                anchors.centerIn: disc
                visible: !root.hasAvatar
                text: System.distroGlyph
                color: Theme.accent
                font.family: Theme.font
                font.pixelSize: 24
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.clicked()
            }
        }

        // ── Nombre de usuario ──
        Text {
            text: System.username
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 14
            font.bold: true
            Layout.alignment: Qt.AlignHCenter
        }

        // ── Logo de la distro + nombre + uptime ──
        Row {
            spacing: 7
            Layout.alignment: Qt.AlignHCenter

            // Logo desde CDN público (SVG con color del tema); si falla la red,
            // cae al glifo local de la distro.
            Text {
                visible: logoImg.status !== Image.Ready
                text: System.distroGlyph
                color: Theme.accent
                font.family: Theme.font
                font.pixelSize: 12
                anchors.verticalCenter: parent.verticalCenter
            }
            Image {
                id: logoImg
                width: 15; height: 15
                anchors.verticalCenter: parent.verticalCenter
                source: root.logoUrl
                sourceSize: Qt.size(30, 30)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                visible: status === Image.Ready
            }

            Text {
                text: System.distro + " · Sesión " + (System.uptime !== "—" ? System.uptime : "activa")
                color: Theme.fgDim
                font.family: Theme.font
                font.pixelSize: 10
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
