import QtQuick
import Qt5Compat.GraphicalEffects
import "../services"

Item {
    id: card
    readonly property bool cloudy: Weather.condition === "cloudy"
    readonly property bool sunny: Weather.condition === "sunny"
    readonly property bool storm: Weather.condition === "storm"
    readonly property bool snow: Weather.condition === "snow"
    readonly property bool wet: storm || snow || Weather.condition === "rain"
    readonly property bool moving: visible && opacity > 0 && (!Window.window || Window.window.visible)
    readonly property color accent: cloudy ? "#c5e3ef" : storm ? "#ffd394" : wet ? "#a2eaff" : "#ffd394"
    readonly property string title: storm ? "TORMENTA" : snow ? (Weather.hail ? "GRANIZO" : "NIEVE")
                                    : wet ? "LLUVIA" : sunny ? "SOLEADO" : !cloudy ? "PARCIALMENTE NUBLADO"
                                    : Weather.fog ? "NUBLADO / NIEBLA" : "NUBLADO"
    readonly property color ink: sunny ? accent : "#d9efff"
    readonly property int uv: Weather.uv
    readonly property string level: uv < 3 ? "BAJO" : uv < 6 ? "MODERADO" : uv < 8 ? "ALTO" : uv < 11 ? "MUY ALTO" : "EXTREMO"
    readonly property string breeze: Weather.wind + " " + Weather.direction
    readonly property real reading: wet ? parseFloat(storm ? Weather.wind : Weather.humidity) / 100
                                        : cloudy ? (Weather.pressure - 960) / 100 : uv / 11
    readonly property bool available: wet ? Number.isFinite(reading) : cloudy ? Weather.pressure > 0 : uv >= 0
    readonly property int fullHeight: Weather.forecast.length ? 525 : 390
    implicitHeight: hover.hovered ? fullHeight : 146
    Behavior on implicitHeight { NumberAnimation { duration: 310; easing.type: Easing.OutCubic } }
    HoverHandler { id: hover }
    clip: true
    layer.enabled: true
    layer.effect: OpacityMask {
        maskSource: Rectangle { width: card.width; height: card.height; radius: 20 }
    }

    component Label: Text {
        color: "#f4f9ff"
        font.family: "Sans Serif"
        font.pixelSize: 14
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 10
        elide: Text.ElideRight
        style: Text.Raised
        styleColor: "#550c1822"
    }
    component Glass: Rectangle {
        radius: 10
        color: "#20ffffff"
        border.color: "#42ffffff"
    }
    component Metric: Glass {
        required property string caption
        required property string value
        height: 32
        Label {
            anchors.centerIn: parent
            width: parent.width - 10
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 13
            text: parent.caption + "  <b>" + parent.value + "</b>"
            textFormat: Text.StyledText
        }
    }

    Image {
        width: parent.width + 22
        height: 552
        y: -8
        source: "../assets/weather/" + Weather.condition + ".jpg"
        fillMode: Image.PreserveAspectCrop
        SequentialAnimation on x {
            running: card.moving
            loops: Animation.Infinite
            NumberAnimation { from: 0; to: -22; duration: card.cloudy ? 8500 : 14000; easing.type: Easing.InOutSine }
            NumberAnimation { from: -22; to: 0; duration: 12000; easing.type: Easing.InOutSine }
        }
    }
    Rectangle {
        anchors.fill: parent
        id: skyLight
        color: card.storm ? "#ddd5ff" : "#ffdb8f"
        opacity: 0
        visible: card.storm || card.sunny || Weather.condition === "partly"
        SequentialAnimation on opacity {
            running: card.moving && card.storm
            loops: Animation.Infinite
            PauseAnimation { duration: 5700 }
            NumberAnimation { from: 0; to: 0.24; duration: 100 }
            NumberAnimation { to: 0; duration: 510 }
        }
        SequentialAnimation on opacity {
            running: card.moving && !card.wet && !card.cloudy
            loops: Animation.Infinite
            NumberAnimation { from: 0; to: 0.12; duration: 3200; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0; duration: 3200; easing.type: Easing.InOutSine }
        }
        Connections {
            target: Weather
            function onConditionChanged() { skyLight.opacity = 0 }
        }
    }
    Repeater {
        model: card.wet && card.moving ? (card.height > 150 ? 32 : 12) : 0
        Rectangle {
            id: particle
            required property int index
            readonly property bool flake: card.snow && !Weather.hail
            property real phase: 0
            readonly property real fall: (phase + index * 0.618) % 1
            x: ((index * 83) % 401) / 401 * (card.width + 130) - (flake ? 60 + 14 * Math.sin(fall * 9 + index) : 130 * fall)
            y: fall * (card.height + 44) - 22
            width: card.snow ? 2 + index % 3 : 1.3
            height: card.snow ? width : 10 + index % 11
            rotation: flake ? 0 : 13
            radius: width / 2
            color: "#e1f6ff"
            opacity: (card.snow ? 0.45 : 0.18) + index % 4 * 0.08
            NumberAnimation on phase {
                from: 0; to: 1; loops: Animation.Infinite
                duration: Math.round((card.height + 44) / 570 *
                          ((particle.flake ? 5200 : card.storm ? 550 : 850) + particle.index % 7 * 75))
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#180c1e31" }
            GradientStop { position: 0.43; color: card.sunny ? "#55302212" : "#77102334" }
            GradientStop { position: 1; color: card.sunny ? "#90312216" : "#98102334" }
        }
    }
    Rectangle {
        width: parent.width
        height: 525
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#660e2236" }
            GradientStop { position: 1; color: "transparent" }
        }
    }
    Label {
        x: 27; y: 26
        width: parent.width - 65
        color: card.wet ? card.accent : card.ink
        font.pixelSize: 20
        font.weight: Font.DemiBold
        text: card.title + "  •"
    }
    Row {
        x: 25; y: 49
        spacing: 15
        Label { text: Weather.temp; font.pixelSize: 57; color: card.ink }
        Label { anchors.verticalCenter: parent.verticalCenter; text: Weather.emoji; font.family: Theme.font; font.pixelSize: 46; color: card.ink }
    }
    Label {
        x: 28; y: 115
        width: parent.width - 54
        text: card.wet ? (Weather.desc || card.title) + " · " + Weather.precipitation
                       : "Sensación: " + Weather.feelsLike + (Weather.desc ? " · " + Weather.desc : "")
    }

    Canvas {
        id: dial
        anchors.horizontalCenter: parent.horizontalCenter
        y: 155; width: 230; height: 122
        property real fraction: hover.hovered && valid ? Math.max(0, Math.min(1, card.reading)) : 0
        Behavior on fraction { NumberAnimation { duration: 620; easing.type: Easing.OutCubic } }
        property color tint: card.accent
        property bool valid: card.available
        onFractionChanged: requestPaint()
        onTintChanged: requestPaint()
        onValidChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.translate(115, 116)
            ctx.rotate(-Math.PI / 2)
            for (let i = 0; i <= 60; ++i) {
                ctx.fillStyle = i % 10 ? "#60ffffff" : tint
                ctx.fillRect(-0.7, -111, 1.4, i % 10 ? 6 : 11)
                ctx.rotate(Math.PI / 60)
            }
            ctx.resetTransform()
            ctx.translate(115, 116)
            ctx.lineCap = "round"
            ctx.lineWidth = 4
            ctx.strokeStyle = "#40ffffff"
            ctx.beginPath()
            ctx.arc(0, 0, 92, Math.PI, 2 * Math.PI)
            ctx.stroke()
            if (!valid) return
            const end = Math.PI * (1 + fraction)
            ctx.strokeStyle = tint
            ctx.shadowColor = tint
            ctx.shadowBlur = 8
            ctx.beginPath()
            ctx.arc(0, 0, 92, Math.PI, end)
            ctx.stroke()
            ctx.fillStyle = tint
            ctx.beginPath()
            ctx.arc(92 * Math.cos(end), 92 * Math.sin(end), 6, 0, 2 * Math.PI)
            ctx.fill()
        }
    }
    Column {
        y: 199
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 2
        Label { anchors.horizontalCenter: parent.horizontalCenter; font.family: Theme.font; font.pixelSize: 25; color: card.accent; text: card.storm ? "󰖝" : card.wet ? "󰖎" : card.cloudy ? "󰓅" : "󰖙" }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            color: card.accent
            font.bold: true
            text: card.storm ? "VIENTO " + Weather.wind : card.wet ? "HUMEDAD " + Weather.humidity
                  : card.cloudy ? "PRESIÓN " + (card.available ? Weather.pressure + " hPa" : "—")
                              : "UV " + (card.available ? card.uv + " · " + card.level : "—")
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: 12
            text: card.storm ? "Dirección: " + (Weather.direction || "—")
                  : card.wet ? "Ráfaga máx.: " + Weather.gusts
                  : card.cloudy ? "Viento: " + card.breeze : Weather.sunshine ? "Luz solar: " + Weather.sunshine : "Mín/Máx: " + Weather.minMax
        }
    }
    Grid {
        x: 22; y: 292
        columns: 2; spacing: 8
        property real cell: (card.width - 52) / 2
        Metric { width: parent.cell; caption: card.storm ? "Ráfaga máx." : card.cloudy ? "Visibilidad" : "Viento"; value: card.storm ? Weather.gusts : card.cloudy ? Weather.visibility : card.breeze }
        Metric { width: parent.cell; caption: card.wet ? "Sensación" : "Humedad"; value: card.wet ? Weather.feelsLike : Weather.humidity }
        Metric { width: parent.cell; caption: card.wet ? "Mín/Máx" : card.cloudy ? "Mínima" : "Visibilidad"; value: card.wet ? Weather.minMax : card.cloudy ? Weather.minMax.split(" / ")[0] : Weather.visibility }
        Metric {
            width: parent.cell
            caption: card.storm ? "Humedad" : card.wet ? "Visibilidad" : card.cloudy ? "Máxima" : "Presión"
            value: card.storm ? Weather.humidity : card.wet ? Weather.visibility : card.cloudy ? Weather.minMax.split(" / ")[1] : Weather.pressure > 0 ? Weather.pressure + " hPa" : "—"
        }
    }
    Glass {
        x: 17; y: 380; width: parent.width - 34; height: 116
        visible: Weather.forecast.length > 0
        Label { x: 10; y: 8; text: "PRONÓSTICO"; font.pixelSize: 13; opacity: 0.85 }
        Row {
            x: 10; y: 30; spacing: 8
            Repeater {
                model: Weather.forecast
                Glass {
                    required property var modelData
                    width: (card.width - 70) / 3; height: 76
                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.day; font.bold: true; font.pixelSize: 13 }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 5
                            Label { text: modelData.emoji; font.family: Theme.font; color: card.accent; font.pixelSize: 18 }
                            Label { text: modelData.max; font.bold: true; font.pixelSize: 17 }
                        }
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: card.snow ? "Nieve " + modelData.snow : card.wet ? "Lluvia " + modelData.rain : "Mín. " + modelData.min; font.pixelSize: 12 }
                    }
                }
            }
        }
    }
}
