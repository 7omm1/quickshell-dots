import QtQuick
import QtQuick.Layouts

Rectangle {
    id: card

    property var observation: null
    readonly property var conditions: {
        const code = Number(observation?.weatherCode)
        if (code === 113) return ["Despejado", "clear-day"]
        if (code === 116) return ["Parcialmente nublado", "partly-cloudy-day"]
        if ([119, 122].includes(code)) return ["Nublado", "overcast"]
        if ([143, 248, 260].includes(code)) return ["Niebla", "overcast"]
        if ([200, 386, 389, 392, 395].includes(code)) return ["Tormenta", "thunderstorms-rain"]
        if ([179, 182, 185, 227, 230, 317, 320, 323, 326, 329, 332, 335, 338, 350, 368, 371, 374, 377].includes(code))
            return ["Nieve", "overcast-snow"]
        if (code >= 176) return ["Lluvia", "overcast-rain"]
        return ["Clima no disponible", "overcast"]
    }

    function readWeather(url, cached) {
        const request = new XMLHttpRequest()
        request.open("GET", url)
        request.onload = function() {
            if ((cached && card.observation) || (!cached && request.status !== 200))
                return
            try {
                const current = JSON.parse(request.responseText).current_condition?.[0]
                if (current && /^-?\d+$/.test(String(current.temp_C)))
                    card.observation = current
            } catch (_) {}
        }
        request.send()
    }

    function refreshWeather() {
        const location = new XMLHttpRequest()
        location.open("GET", "https://ipapi.co/json/")
        location.onload = function() {
            if (location.status !== 200) return
            try {
                const place = JSON.parse(location.responseText)
                if (place.latitude == null || place.longitude == null || !Number.isFinite(Number(place.latitude)) || !Number.isFinite(Number(place.longitude))) return
                const weather = new XMLHttpRequest()
                weather.open("GET", "https://api.open-meteo.com/v1/forecast?latitude=" + encodeURIComponent(place.latitude)
                             + "&longitude=" + encodeURIComponent(place.longitude)
                             + "&current=temperature_2m,weather_code")
                weather.onload = function() {
                    if (weather.status !== 200) return
                    try {
                        const current = JSON.parse(weather.responseText).current
                        if (!current || !Number.isFinite(current.temperature_2m)) return
                        const code = current.weather_code
                        const mapped = code === 0 ? 113 : code <= 2 ? 116 : code === 3 ? 122
                                     : code === 45 || code === 48 ? 143 : code >= 95 ? 389
                                     : [71, 73, 75, 77, 85, 86].includes(code) ? 326
                                     : [56, 57, 66, 67].includes(code) ? 317 : 353
                        card.observation = { temp_C: Math.round(current.temperature_2m), weatherCode: mapped }
                    } catch (_) {}
                }
                weather.send()
            } catch (_) {}
        }
        location.send()
    }

    implicitHeight: 92
    radius: 16
    border.color: "#66547c"
    clip: true
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: "#eb241832" }
        GradientStop { position: 1; color: "#c3363356" }
    }

    Component.onCompleted: readWeather("file:///tmp/qs_weather.json", true)

    Timer {
        interval: 900000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: card.refreshWeather()
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 12

        Image {
            Layout.preferredWidth: 70
            Layout.preferredHeight: 64
            source: "weather/" + card.conditions[1] + ".svg"
            fillMode: Image.PreserveAspectFit
            opacity: card.observation ? 1 : 0.45
            transform: Translate {
                SequentialAnimation on y {
                    running: card.visible && !!card.observation
                    loops: Animation.Infinite
                    NumberAnimation { from: -3; to: 3; duration: 1450; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 3; to: -3; duration: 1450; easing.type: Easing.InOutSine }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text {
                Layout.fillWidth: true
                text: "Clima"
                color: "#caa4ff"
                font.pixelSize: 13
            }
            Text {
                Layout.fillWidth: true
                text: card.conditions[0]
                elide: Text.ElideRight
                color: "#f6eeff"
                font.pixelSize: 17
            }
        }

        Text {
            text: card.observation ? card.observation.temp_C + "°C" : "—"
            color: "#f6eeff"
            font.pixelSize: card.width >= 350 ? 33 : 23
            font.weight: Font.DemiBold
        }
    }
}
