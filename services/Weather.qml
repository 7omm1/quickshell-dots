pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // Vacío = autodetección por IP. Para fijarla: export QS_LOCATION="Ciudad,País"
    readonly property string location: Quickshell.env("QS_LOCATION") || ""
    readonly property string lang: (Quickshell.env("LANG") || "en").slice(0, 2)

    property string cityLabel: ""
    property string emoji:     "󰖐"
    property string temp:      "--°C"
    property string feelsLike: "--°C"
    property string humidity:  "--%"
    property string wind:      "-- km/h"
    property string minMax:    "--° / --°"
    property string desc:      ""
    property string condition: "cloudy"
    property bool fog: false
    property bool hail: false
    property string precipitation: "—"
    property string gusts: "—"
    property int uv: -1
    property int pressure: -1
    property string visibility: "—"
    property string direction: ""
    property string sunshine: ""
    property string updatedAt: ""
    property var    forecast:  []

    function emo(code) {
        code = parseInt(code)
        if (code === 113) return "󰖙"
        if (code === 116) return "󰖕"
        if ([119, 122].includes(code)) return "󰖐"
        if ([143, 248, 260].includes(code)) return "󰖑"
        if ([200, 386, 389, 392, 395].includes(code)) return "󰖓"
        if ([179, 182, 185, 227, 230, 317, 320, 323, 326, 329, 332, 335, 338, 350, 368, 371, 374, 377].includes(code)) return "󰼶"
        if (code >= 176) return "󰖗"
        return "󰖕"
    }

    function conditionFor(code) {
        code = parseInt(code)
        if (code === 113) return "sunny"
        if (code === 116) return "partly"
        if ([119, 122, 143, 248, 260].includes(code)) return "cloudy"
        if ([200, 386, 389, 392, 395].includes(code)) return "storm"
        if ([179, 182, 185, 227, 230, 317, 320, 323, 326, 329, 332, 335, 338, 350, 368, 371, 374, 377].includes(code)) return "snow"
        if (code >= 176) return "rain"
        return "cloudy"
    }

    function refresh() { wp.running = true }

    Process {
        id: wp
        command: ["bash", "-c",
            'f="/tmp/qs_weather.json"; ' +
            'if [ ! -s "$f" ] || [ $(($(date +%s) - $(stat -c %Y "$f" 2>/dev/null || echo 0))) -gt 900 ]; then ' +
            '  curl -sf --max-time 8 "https://wttr.in/' + encodeURIComponent(root.location) + '?format=j1&lang=' + root.lang + '" -o "$f.tmp" && mv "$f.tmp" "$f"; ' +
            'fi; cat "$f" 2>/dev/null'
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!this.text || this.text.trim() === "") return
                try {
                    const d = JSON.parse(this.text)
                    const c = d?.current_condition?.[0]
                    if (!c) return

                    root.temp      = c.temp_C + "°C"
                    root.feelsLike = (c.FeelsLikeC || c.temp_C) + "°C"
                    root.humidity  = c.humidity + "%"
                    root.wind      = (c.windspeedKmph || "0") + " km/h"
                    root.desc      = c["lang_" + root.lang]?.[0]?.value || c.weatherDesc?.[0]?.value || ""
                    root.emoji     = root.emo(c.weatherCode)
                    root.condition = root.conditionFor(c.weatherCode)
                    root.fog = [143, 248, 260].includes(Number(c.weatherCode))
                    root.hail = [350, 374, 377].includes(Number(c.weatherCode))
                    root.precipitation = c.precipMM != null ? c.precipMM + " mm" : "—"
                    root.uv = parseInt(c.uvIndex) >= 0 ? parseInt(c.uvIndex) : -1
                    root.pressure = parseInt(c.pressure) > 0 ? parseInt(c.pressure) : -1
                    root.visibility = c.visibility != null ? c.visibility + " km" : "—"
                    root.direction = (c.winddir16Point || "").replace(/W/g, "O")
                    root.updatedAt = Qt.formatDateTime(new Date(), "HH:mm")

                    const w = d?.weather || []
                    const gusts = (w[0]?.hourly || []).map(h => parseFloat(h.WindGustKmph)).filter(Number.isFinite)
                    root.gusts = gusts.length ? Math.max(...gusts) + " km/h" : "—"
                    const minutes = Math.round(Number(w[0]?.sunHour) * 60)
                    root.sunshine = minutes > 0 ? Math.floor(minutes / 60) + " h " + minutes % 60 + " min" : ""
                    if (w[0]) root.minMax = w[0].mintempC + "° / " + w[0].maxtempC + "°"
                    const labels = ["Hoy", "Mañana", "Pasado"]
                    let fc = []
                    for (let i = 0; i < Math.min(3, w.length); i++) {
                        const hours = w[i].hourly || []
                        const mid = hours.find(hour => Number(hour.time) === 1200) || {}
                        fc.push({
                            day:   labels[i] || w[i].date,
                            emoji: root.emo(mid.weatherCode),
                            min:   w[i].mintempC != null ? w[i].mintempC + "°" : "--",
                            max:   w[i].maxtempC != null ? w[i].maxtempC + "°" : "--",
                            rain:  mid.chanceofrain != null ? mid.chanceofrain + "%" : "--",
                            snow:  mid.chanceofsnow != null ? mid.chanceofsnow + "%" : "--"
                        })
                    }
                    root.forecast = fc

                    const a    = d?.nearest_area?.[0]
                    const name = a?.areaName?.[0]?.value || ""
                    const ctry = a?.country?.[0]?.value || ""
                    root.cityLabel = name ? (ctry ? name + ", " + ctry : name) : root.location
                } catch (e) {
                    console.log("Error parsing weather JSON:", e)
                }
            }
        }
    }

    Timer {
        interval: 900000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: wp.running = true
    }
}
