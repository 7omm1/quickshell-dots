import QtQuick
import "../services"
import "ResourceScene.js" as Scene

Rectangle {
    id: view
    required property bool active
    implicitHeight: 434
    radius: 18
    color: "#ed0d1929"
    border.color: "#394f67"

    readonly property bool hasMemory: isFinite(System.ramUsedGiB) && System.ramTotalGiB > 0
    property real memory: hasMemory ? System.ramUsedGiB / System.ramTotalGiB : 0
    Behavior on memory { enabled: view.active; NumberAnimation { duration: 850; easing.type: Easing.OutCubic } }
    readonly property bool hasDisk: isFinite(System.diskFreeFraction)
    property real blocks: hasDisk ? Math.round(8 * System.diskFreeFraction) : 0
    Behavior on blocks { enabled: view.active; NumberAnimation { duration: 800; easing.type: Easing.InOutCubic } }
    property real fanLoad: System.hasGpu ? System.gpu / 100 : 0
    Behavior on fanLoad { enabled: view.active && System.hasGpu; NumberAnimation { duration: 650 } }
    property var gpuHistory: []
    property var previous: []
    property var current: []
    property var history: []
    property double sampledAt: 0
    function sample() {
        const cores = System.coreLoads
        const bars = []
        const count = Math.min(16, cores.length)
        for (let i = 0; i < count; ++i) {
            const start = Math.floor(i * cores.length / count)
            const end = Math.floor((i + 1) * cores.length / count)
            let sum = 0
            for (let j = start; j < end; ++j) sum += cores[j]
            bars.push(sum / (end - start))
        }
        previous = current
        current = bars
        history = count ? history.slice(-23).concat(System.cpu) : []
        gpuHistory = System.hasGpu ? gpuHistory.slice(-17).concat(System.gpu) : []
        sampledAt = Date.now()
    }

    Component.onCompleted: sample()
    Connections {
        target: System
        function onResourcesSampled() { view.sample() }
    }

    Canvas {
        anchors.fill: parent
        onPaint: Scene.base(getContext("2d"), width)
    }
    Canvas {
        id: lights
        property real angle: 0
        property double lastFrame: 0
        anchors.fill: parent
        onPaint: {
            const now = Date.now()
            const load = System.hasGpu ? view.fanLoad : 0
            const elapsed = Math.max(0, Math.min(100, now - lastFrame)) / 1000
            lastFrame = now
            // Bound the step so the blades keep moving forward even at 10 fps.
            if (load > 0) angle = (angle + Math.min(0.5, elapsed * (0.6 + load * 9))) % (Math.PI * 2)
            const blend = 1 - Math.pow(1 - Math.min(1, (now - view.sampledAt) / 850), 3)
            Scene.animate(getContext("2d"), width, now / 1000, view.previous, view.current, view.history,
                          blend, view.memory, view.blocks, view.gpuHistory, angle, load)
        }
    }
    Timer {
        running: view.active && view.visible && !System.visualsPaused
        repeat: true
        interval: System.powerProfile === "power-saver" ? 100 : 40
        onTriggered: lights.requestPaint()
    }

    Column {
        x: 16
        y: 12
        spacing: 2
        Text {
            color: "#86c8ff"
            font.pixelSize: 19
            font.bold: true
            text: "CPU  " + (view.current.length ? System.cpu + "%" : "—")
        }
        Text {
            color: "#ccdff5"
            font.pixelSize: 12
            text: !view.current.length ? "Midiendo…" : System.coreLoads.length + " hilos"
                  + (System.coreLoads.length > 16 ? " · 16 grupos" : "")
        }
    }

    Column {
        x: 199
        y: 166
        spacing: 2
        Text {
            color: "#59edc7"
            font.pixelSize: 19
            font.bold: true
            text: "RAM  " + (view.hasMemory ? System.ram + "%" : "—")
        }
        Text {
            color: "#ccdff5"
            font.pixelSize: 12
            text: view.hasMemory ? System.ramUsedGiB.toFixed(1) + " / "
                  + System.ramTotalGiB.toFixed(1) + " GiB" : "Sin datos"
        }
    }

    Column {
        x: 16
        y: 382
        spacing: 2
        Text {
            color: "#ffa374"
            font.pixelSize: 18
            font.bold: true
            text: "DISCO  " + (view.hasDisk ? Math.round(100 * System.diskFreeFraction) + "%" : "—")
        }
        Text {
            color: "#ccdff5"
            font.pixelSize: 12
            text: view.hasDisk ? System.diskFreeGiB.toFixed(1) + " GiB libres" : "Sin datos"
        }
    }

    Column {
        x: 173
        y: 358
        spacing: 2
        Text {
            color: "#55dbee"
            font.pixelSize: 18
            font.bold: true
            text: "GPU  " + (System.hasGpu ? System.gpu + "%" : "Sin datos")
        }
        Text {
            color: "#ccdff5"
            font.pixelSize: 12
            text: isFinite(System.gpuTemp) ? Math.round(System.gpuTemp) + " °C" : "Temp. sin datos"
        }
    }
}
