import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: sampler
    required property var system
    readonly property bool detailed: system.settingsSystemVisible || (UIState.leftOpen && UIState.leftSelectedTab === 0)
    readonly property bool batteryVisible: UIState.barPanel === "battery" || system.settingsSystemVisible
    readonly property bool saving: system.powerProfile === "power-saver" || LockState.locked

    Connections {
        target: sampler.system
        function onDisplaysOffChanged() {
            if (!sampler.system.displaysOff) return
            sampler.system.previousTicks = ({})
            networkFile.lastBytes = -1
        }
    }

    function refresh() {
        if (system.displaysOff) return
        cpuFile.reload()
        memoryFile.reload()
        networkFile.reload()
        for (const query of [battery, temperature, gpu, disk])
            if (!query.running) query.running = true
    }

    component SampleTimer: Timer {
        required property int idleMs
        required property int activeMs
        property bool detailed: sampler.detailed
        property bool critical: false
        interval: critical ? (detailed && !sampler.system.visualsPaused ? activeMs : idleMs)
                           : (detailed && !LockState.locked ? activeMs : idleMs) * (sampler.saving ? 2 : 1)
        running: critical || !sampler.system.displaysOff
        repeat: true
        triggeredOnStart: true
        onIntervalChanged: if (running) restart()
    }

    FileView {
        id: cpuFile
        path: "/proc/stat"
        preload: true
        onLoaded: {
            sampler.system.updateCpu(text())
            sampler.system.resourcesSampled()
        }
    }
    SampleTimer { idleMs: 5000; activeMs: 1000; triggeredOnStart: false; onTriggered: cpuFile.reload() }

    FileView {
        id: memoryFile
        path: "/proc/meminfo"
        preload: true
        onLoaded: {
            const data = text()
            const total = Number(/^MemTotal:\s+(\d+)/m.exec(data)?.[1])
            const available = Number(/^MemAvailable:\s+(\d+)/m.exec(data)?.[1])
            if (!(total > 0 && available >= 0 && available <= total)) return
            sampler.system.ramUsedGiB = (total - available) / 1048576
            sampler.system.ramTotalGiB = total / 1048576
            sampler.system.ram = Math.round(100 * (1 - available / total))
        }
    }
    SampleTimer { idleMs: 10000; activeMs: 2000; triggeredOnStart: false; onTriggered: memoryFile.reload() }

    FileView {
        id: networkFile
        path: "/proc/net/dev"
        preload: true
        property double lastBytes: -1
        property double lastTime: 0
        onLoaded: {
            let bytes = 0
            for (const line of text().split("\n")) {
                const match = /^\s*[ew][^:]*:\s*(\d+)/.exec(line)
                if (match) bytes += Number(match[1])
            }
            const now = Date.now()
            const rate = lastBytes >= 0 && bytes >= lastBytes && now > lastTime
                ? (bytes - lastBytes) * 1000 / (now - lastTime) / 1024 : 0
            sampler.system.downloadKiBps = rate
            sampler.system.netSpeed = rate > 1024 ? (rate / 1024).toFixed(1) + " MB/s" : Math.floor(rate) + " KB/s"
            lastBytes = bytes
            lastTime = now
        }
    }
    SampleTimer {
        idleMs: 3000
        triggeredOnStart: false
        activeMs: 1000
        detailed: sampler.system.settingsSystemVisible
        onTriggered: networkFile.reload()
    }

    Process {
        id: gpu
        command: ["bash", Quickshell.shellPath("scripts/gpu-stats.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                const adapter = text.trim().split(",")
                const load = parseInt(adapter[0])
                sampler.system.gpuTemp = parseFloat(adapter[1])
                sampler.system.hasGpu = load >= 0 && load <= 100
                sampler.system.gpu = sampler.system.hasGpu ? load : 0
            }
        }
    }
    SampleTimer { idleMs: 15000; activeMs: 2000; onTriggered: if (!gpu.running) gpu.running = true }

    Process {
        id: temperature
        command: ["bash", "-c", 'for f in /sys/class/thermal/thermal_zone*/temp; do [[ -r $f ]] && read -r value < "$f" && echo "$value"; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const values = text.trim().split("\n").map(Number).filter(isFinite)
                sampler.system.cpuTemp = Math.round(Math.max(0, ...values) / 1000)
            }
        }
    }
    SampleTimer { idleMs: 10000; activeMs: 3000; onTriggered: if (!temperature.running) temperature.running = true }

    Process {
        id: disk
        command: ["df", "-Pk", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const fields = text.trim().split("\n").pop().split(/\s+/)
                if (!(Number(fields[1]) > 0)) return
                sampler.system.disk = Math.min(100, parseInt(fields[4]))
                sampler.system.diskFreeGiB = Number(fields[3]) / 1048576
                sampler.system.diskFreeFraction = Number(fields[3]) / Number(fields[1])
            }
        }
    }
    SampleTimer { idleMs: 60000; activeMs: 10000; onTriggered: if (!disk.running) disk.running = true }

    Process {
        id: battery
        command: ["bash", "-c",
            'for b in /sys/class/power_supply/BAT*; do [[ -r $b/capacity ]] || continue; ' +
            'for key in capacity status energy_now energy_full power_now; do ' +
            'value=""; [[ -r $b/$key ]] && read -r value < "$b/$key"; echo "$value"; done; break; done']
        stdout: StdioCollector {
            onStreamFinished: sampler.system.updateBattery(text.split("\n"))
        }
    }
    SampleTimer {
        idleMs: 15000
        activeMs: 5000
        detailed: sampler.batteryVisible
        critical: true
        onTriggered: if (!battery.running) battery.running = true
    }
}
