pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property int    cpu:       0
    property var previousTicks: ({})
    property var coreLoads: []
    signal resourcesSampled()

    function updateCpu(ticks) {
        const next = {}
        const loads = []
        for (const entry of ticks.split(",")) {
            if (!entry) continue
            const fields = entry.split(":")
            const key = fields[0]
            const last = previousTicks[key]
            const total = Number(fields[1])
            const idle = Number(fields[2])
            next[key] = {total, idle}
            if (!last || total <= last.total) continue
            const load = Math.max(0, Math.min(100, 100 * (1 - (idle - last.idle) / (total - last.total))))
            if (key === "cpu") cpu = Math.round(load)
            else loads.push(load)
        }
        previousTicks = next
        coreLoads = loads
    }

    property real ramUsedGiB: NaN
    property real ramTotalGiB: NaN
    property int    ram:       0
    property int    gpu:       0
    property real gpuTemp: NaN
    property real diskFreeFraction: NaN
    property real diskFreeGiB: NaN
    property int    disk:      0
    property int    cpuTemp:   0
    property bool   hasGpu:    false
    property real downloadKiBps: 0
    property string netSpeed:  "0 KB/s"
    property string netType:   "offline"
    property string netSsid:   "Desconectado"
    property string keyboardLayout: ""
    readonly property string keyboardLayoutShort: {
        const layout = keyboardLayout.toLowerCase()
        if (layout.includes("latin american")) return "LATAM"
        if (layout.includes("english (us")) return "US"
        if (layout.includes("english (uk")) return "UK"
        const codes = { spanish: "ES", english: "EN", french: "FR", german: "DE",
                        portuguese: "PT", italian: "IT", russian: "RU" }
        const name = layout.split(/[ (]/)[0]
        return codes[name] || name.slice(0, 2).toUpperCase()
    }
    property string vpnName:   ""
    property string vpnTunnel: ""
    property bool vpnPreview: false
    readonly property bool vpnActive: vpnName !== "" || vpnTunnel !== "" || vpnPreview
    property string vpnDevice: ""
    property string vpnAddress: ""
    property string vpnGateway: ""
    property real vpnRx: -1
    property real vpnTx: -1
    property string uptime:    "—"
    property string distro:    "Linux"
    property string distroId:  "linux"
    property string avatar:    ""
    readonly property string distroGlyph: ({
        nixos: "\uf313", arch: "\uf303", cachyos: "\uf385", debian: "\uf306", ubuntu: "\uf31b",
        fedora: "\uf30a", gentoo: "\uf30d", opensuse: "\uf314"
    })[distroId] || "\uf17c"
    property string username:  "user"
    property string hostname:  "nixos"
    property string kernel:    "—"

    property bool   hasBattery: false
    property int    batPercent: 100
    property bool   batCharging: false
    property bool   batLowNotified: false
    property bool   batWarningVisible: false
    property bool   _batChargingSeen: false
    property bool   _batChargingKnown: false
    property int    batMinutes: -1
    property real   batPower: 0

    readonly property string batTimeLabel: {
        if (!root.hasBattery) return ""
        if (root.batMinutes <= 0)
            return root.batCharging ? "Cargando" : ""
        const total = Math.round(root.batMinutes)
        const h = Math.floor(total / 60)
        const m = total % 60
        const time = h > 0 ? h + " h " + (m < 10 ? "0" : "") + m + " min" : m + " min"
        if (root.batCharging) return "Carga completa en " + time
        const watts = root.batPower > 0.1 ? " · " + root.batPower.toFixed(1) + " W" : ""
        return "Autonomía ~" + time + watts
    }

    property string powerProfile: "balanced"
    property bool   powerProfileAvailable: false
    property bool   _powerProfileSynced: false

    property real   volume:     0.5
    property bool   muted:      false
    property real   brightness: 0.7
    property int    _pendingBrightness: -1

    property bool   osdVisible: false
    property string osdIcon:    ""
    property real   osdValue:   0.5
    property string osdLabel:   "50%"

    // Estado Wi-Fi y Bluetooth
    property bool   wifiEnabled: true
    property bool   wifiAvailable: true
    property string wifiStatus:  ""
    property var    wifiList:    []
    property var    savedWifi:   ({})
    property string lastWifiSsid: ""
    readonly property bool wifiDemo: Quickshell.env("QS_WIFI_DEMO") === "1"
    property string demoWifiActive: "Casa Aurora"
    readonly property var demoWifiNetworks: [
        { ssid: "Casa Aurora", signal: 94, secure: true },
        { ssid: "Cafe del Parque", signal: 78, secure: true },
        { ssid: "Nube Azul", signal: 65, secure: true },
        { ssid: "Estudio Norte", signal: 53, secure: true },
        { ssid: "Invitados", signal: 42, secure: false }
    ]
    property bool   btAvailable: true
    property bool   btPowered:   false
    property bool   btScanning:  false
    property string btStatus:    ""
    property var    btDevices:   []

    property real   _rx: 0
    property real   _rt: 0
    property bool   _initialized: false

    Timer {
        id: osdHideTimer
        interval: 2000
        onTriggered: root.osdVisible = false
    }

    function triggerOsd(icon, val, label) {
        root.osdIcon    = icon
        root.osdValue   = val
        root.osdLabel   = label
        root.osdVisible = true
        osdHideTimer.restart()
    }

    function notifyLowBattery(percent) {
        root.batWarningVisible = true
        root.playLowBatterySound()
        Quickshell.execDetached([
            "notify-send",
            "-u", "critical",
            "-a", "Batería",
            "-i", "battery-caution",
            "Batería baja",
            "Queda " + percent + "% de batería. Conecta el cargador."
        ])
    }

    // Reproduce el primer archivo que exista del tema freedesktop, con
    // `paplay` y respaldo a `pw-play`; no hace nada si no hay ninguno.
    function playSoundFiles(files) {
        const list = files.map(f => '"' + f + '"').join(" ")
        Quickshell.execDetached(["bash", "-c",
            'for f in ' + list + '; do ' +
            '  if [ -f "$f" ]; then ' +
            '    paplay "$f" 2>/dev/null || pw-play "$f" 2>/dev/null; ' +
            '    exit 0; ' +
            '  fi; ' +
            'done'])
    }

    // Sonido de aviso al llegar al 20 %.
    function playLowBatterySound() {
        root.playSoundFiles([
            "/run/current-system/sw/share/sounds/freedesktop/stereo/dialog-warning.oga",
            "/usr/share/sounds/freedesktop/stereo/dialog-warning.oga",
            "/usr/share/sounds/freedesktop/stereo/bell.oga"
        ])
    }

    // Sonido al enchufar (power-plug) o desenchufar (power-unplug).
    function playPowerSound(charging) {
        const name = charging ? "power-plug.oga" : "power-unplug.oga"
        root.playSoundFiles([
            "/run/current-system/sw/share/sounds/freedesktop/stereo/" + name,
            "/usr/share/sounds/freedesktop/stereo/" + name,
            "/usr/share/sounds/freedesktop/stereo/bell.oga"
        ])
    }

    function setPowerProfile(profile) {
        if (!root.powerProfileAvailable) return
        if (profile !== "power-saver" && profile !== "balanced" && profile !== "performance") return
        root.applyPowerProfile(profile)
        powerProfileRefresh.restart()
    }

    // No basta con `powerprofilesctl`: el script aplica/restaura también la
    // frecuencia de la pantalla y los efectos de Hyprland, que son los que
    // marcan la diferencia real en el consumo.
    function applyPowerProfile(profile) {
        if (profile !== "power-saver" && profile !== "balanced" && profile !== "performance") return
        root.powerProfile = profile
        root._powerProfileSynced = true
        const script = Quickshell.shellPath("scripts/power-profile.sh")
        root.execCmd('bash "' + script + '" ' + profile)
    }

    function setVolume(newVal) {
        const clamped = Math.max(0, Math.min(1.0, newVal))
        root.volume = clamped
        const pct = Math.round(clamped * 100)
        const ico = root.muted || pct === 0 ? "󰝟" : (pct < 35 ? "󰕿" : (pct < 70 ? "󰖀" : "󰕾"))
        triggerOsd(ico, clamped, pct + "%")
        Audio.setOutputVolume(clamped)
    }

    function changeVolume(delta) { setVolume(root.volume + delta) }

    function toggleMute() {
        root.muted = !root.muted
        triggerOsd(root.muted ? "󰝟" : "󰕾", root.muted ? 0 : root.volume, root.muted ? "Mute" : Math.round(root.volume * 100) + "%")
        Audio.setOutputMuted(root.muted)
    }

    // ── Micrófono ─────────────────────────────────────────────────
    function setMicVolume(newVal) {
        const clamped = Math.max(0, Math.min(1.0, newVal))
        const pct = Math.round(clamped * 100)
        triggerOsd(Audio.inputMuted ? "󰍭" : "󰍬", clamped, "Mic " + pct + "%")
        Audio.setInputVolume(clamped)
    }

    function changeMicVolume(delta) { setMicVolume(Audio.inputVolume + delta) }

    function toggleMicMute() {
        const next = !Audio.inputMuted
        Audio.setInputMuted(next)
        triggerOsd(next ? "󰍭" : "󰍬", next ? 0 : Audio.inputVolume,
            next ? "Mic mute" : "Mic " + Math.round(Audio.inputVolume * 100) + "%")
    }

    function setBrightness(newVal) {
        const clamped = Math.max(0.05, Math.min(1.0, newVal))
        root.brightness = clamped
        const pct = Math.round(clamped * 100)
        triggerOsd("󰃠", clamped, pct + "%")
        root._pendingBrightness = pct
        if (!brightnessSet.running) root.applyPendingBrightness()
    }

    function changeBrightness(delta) { setBrightness(root.brightness + delta) }

    function applyPendingBrightness() {
        if (root._pendingBrightness < 0) return
        const pct = root._pendingBrightness
        root._pendingBrightness = -1
        brightnessSet.command = ["brightnessctl", "-q", "-c", "backlight", "set", pct + "%"]
        brightnessSet.running = true
    }

    Process {
        id: brightnessSet
        onExited: function(exitCode) {
            if (exitCode !== 0) console.warn("No se pudo ajustar el brillo (brightnessctl: " + exitCode + ")")
            if (root._pendingBrightness >= 0) root.applyPendingBrightness()
            else p_fast.running = true
        }
    }

    function scanWifi() {
        if (wifiDemo) {
            root.wifiAvailable = true
            root.wifiList = root.wifiEnabled ? root.demoWifiNetworks.map(function(net) {
                return { ssid: net.ssid, signal: net.signal, secure: net.secure,
                         active: net.ssid === root.demoWifiActive }
            }) : []
            root.netType = root.wifiEnabled && root.demoWifiActive !== "" ? "wifi" : "offline"
            root.netSsid = root.netType === "wifi" ? root.demoWifiActive : "Sin conexión"
            return
        }
        p_wifiScan.running = true
    }

    function toggleWifiPower() {
        const next = !root.wifiEnabled
        root.wifiEnabled = next
        if (wifiDemo) {
            scanWifi()
            return
        }
        execCmd("nmcli radio wifi " + (next ? "on" : "off"))
        if (next) Qt.callLater(scanWifi)
        else root.wifiList = []
    }

    function disconnectWifi(ssid) {
        if (wifiDemo) {
            root.demoWifiActive = ""
            root.wifiStatus = "Redes Wi-Fi"
            scanWifi()
            return
        }
        const safe = (ssid || "").replace(/'/g, "'\\''")
        root.wifiStatus = "Desconectando..."
        execCmd("nmcli connection down id '" + safe + "' 2>/dev/null || nmcli device disconnect wlan0 2>/dev/null")
        Qt.callLater(scanWifi)
    }

    signal wifiAuthResult(bool ok)

    function getWifiPassword(ssid) {
        if (wifiDemo) return ""
        const store = root.savedWifi || {}
        const v = store[ssid]
        return typeof v === "string" ? v : ""
    }

    function saveWifiPassword(ssid, password) {
        if (!ssid || !password) return
        let copy = Object.assign({}, root.savedWifi || {})
        copy[ssid] = password
        root.savedWifi = copy
        persistWifi()
    }

    function forgetWifiPassword(ssid) {
        if (!root.savedWifi || !(ssid in root.savedWifi)) return
        let copy = Object.assign({}, root.savedWifi)
        delete copy[ssid]
        root.savedWifi = copy
        persistWifi()
    }

    function persistWifi() {
        Quickshell.execDetached(["bash", "-c",
            'f="${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/wifi-passwords.json"; mkdir -p "$(dirname "$f")"; umask 077; printf "%s" "$1" > "$f"; chmod 600 "$f" 2>/dev/null',
            "bash", JSON.stringify(root.savedWifi || {})])
    }

    function connectWifiWithPassword(ssid, password, remember) {
        if (!ssid) return
        if (wifiDemo) {
            root.lastWifiSsid = ssid
            root.demoWifiActive = ssid
            root.wifiStatus = "Conectado a " + ssid
            scanWifi()
            root.wifiAuthResult(true)
            return
        }
        const rem = (remember === undefined) ? true : remember
        const cleanPass = (password || "").trim()
        if (cleanPass.length > 0 && cleanPass.length < 8) {
            root.wifiAuthResult(false)
            return
        }
        const sSsid = ssid.replace(/'/g, "'\\''")
        const sPass = cleanPass.replace(/'/g, "'\\''")
        root.lastWifiSsid = ssid
        root.wifiStatus = "Conectando a " + ssid + "..."
        const cmd = sPass !== ""
            ? ("nmcli connection delete id '" + sSsid + "' >/dev/null 2>&1; nmcli -w 12 device wifi connect '" + sSsid + "' password '" + sPass + "' 2>&1")
            : ("nmcli -w 10 connection up id '" + sSsid + "' 2>&1 || nmcli -w 10 device wifi connect '" + sSsid + "' 2>&1")
        const p = Qt.createQmlObject('import Quickshell.Io; Process { stdout: StdioCollector {} }', root)
        p.command = ["bash", "-c", cmd]
        p.onExited.connect(function(code) {
            const out = (p.stdout.text || "")
            const ok = (code === 0 && !out.includes("Error:") && !out.includes("Secrets were required"))
            root.wifiStatus = ok ? ("Conectado a " + ssid) : "Redes Wi-Fi"
            if (ok) {
                if (rem && cleanPass !== "") root.saveWifiPassword(ssid, cleanPass)
                else if (!rem) root.forgetWifiPassword(ssid)
            }
            root.wifiAuthResult(ok)
            root.scanWifi()
            p.destroy()
        })
        p.running = true
    }

    function scanBluetooth() {
        p_btScan.running = true
    }

    function startBtDiscovery() {
        if (root.btScanning) return
        root.btScanning = true
        root.btStatus = "Buscando dispositivos..."
        const p = Qt.createQmlObject('import Quickshell.Io; Process {}', root)
        p.command = [
            "bash", "-c",
            "export PATH=\"/run/current-system/sw/bin:$PATH\"; " +
            "rfkill unblock bluetooth 2>/dev/null; " +
            "bluetoothctl power on >/dev/null 2>&1; " +
            "bluetoothctl --timeout 6 scan on >/dev/null 2>&1"
        ]
        p.onExited.connect(function() {
            root.btScanning = false
            root.btStatus = ""
            root.scanBluetooth()
            p.destroy()
        })
        p.running = true
        root.scanBluetooth()
    }

    function toggleBluetoothPower() {
        const next = !root.btPowered
        root.btPowered = next
        if (next) {
            startBtDiscovery()
        } else {
            root.btStatus = ""
            execCmd("export PATH=\"/run/current-system/sw/bin:$PATH\"; bluetoothctl power off")
            root.btDevices = []
        }
    }

    function toggleBtDevice(mac, connected) {
        if (!mac) return
        root.btStatus = connected ? "Desconectando..." : "Conectando..."
        const cmd = connected
            ? ("export PATH=\"/run/current-system/sw/bin:$PATH\"; bluetoothctl disconnect '" + mac + "'")
            : ("export PATH=\"/run/current-system/sw/bin:$PATH\"; bluetoothctl trust '" + mac + "' >/dev/null 2>&1; bluetoothctl pair '" + mac + "' >/dev/null 2>&1; bluetoothctl connect '" + mac + "'")
        const p = Qt.createQmlObject('import Quickshell.Io; Process {}', root)
        p.command = ["bash", "-c", cmd]
        p.onExited.connect(function() {
            root.btStatus = ""
            root.scanBluetooth()
            p.destroy()
        })
        p.running = true
    }

    function execCmd(cmd) {
        const p = Qt.createQmlObject('import Quickshell.Io; Process {}', root)
        p.command = ["bash", "-c", cmd]
        p.onExited.connect(function() { p.destroy() })
        p.running = true
    }

    Process {
        id: p_fast
        command: [
            "bash", "-c",
            // LC_ALL=C: pactl/nmcli responden en inglés aunque el locale del
            // usuario sea es_*, si no "Mute: sí" nunca coincide con 'yes' y el
            // poller cree que nunca hay mute (probando el desmuteo muerto).
            "export LC_ALL=C; " +
            "VOL=$(pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null | grep -Po '[0-9]+(?=%)' | head -1 || echo 50); " +
            "MUTE=$(pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null | grep -q 'yes' && echo 1 || echo 0); " +
            "BRI=$(brightnessctl -c backlight -m 2>/dev/null | grep -oE '[0-9]+%' | head -1 | tr -d '%'); " +
            "echo \"$VOL|$MUTE|$BRI\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = this.text.trim().split("|")
                if (parts.length < 3) return
                const newVol  = (parseFloat(parts[0]) || 0) / 100.0
                const newMute = parts[1] === "1"
                const parsedBri = parseFloat(parts[2])
                const newBri = isNaN(parsedBri) ? root.brightness : parsedBri / 100.0

                if (root._initialized) {
                    if (newMute !== root.muted) {
                        root.muted = newMute
                        root.triggerOsd(newMute ? "󰝟" : "󰕾", newMute ? 0 : newVol, newMute ? "Mute" : Math.round(newVol * 100) + "%")
                    } else if (Math.abs(newVol - root.volume) > 0.015) {
                        root.volume = newVol
                        const pct = Math.round(newVol * 100)
                        root.triggerOsd(pct === 0 ? "󰝟" : (pct < 35 ? "󰕿" : (pct < 70 ? "󰖀" : "󰕾")), newVol, pct + "%")
                    } else if (!brightnessSet.running && root._pendingBrightness < 0 && Math.abs(newBri - root.brightness) > 0.02) {
                        root.brightness = newBri
                        root.triggerOsd("󰃠", newBri, Math.round(newBri * 100) + "%")
                    }
                } else {
                    root.volume     = newVol
                    root.muted      = newMute
                    root.brightness = newBri
                    root._initialized = true
                }
            }
        }
    }

    Process {
        id: p_vpn
        command: ["nmcli", "--terse", "--escape", "no", "--fields", "TYPE,NAME", "connection", "show", "--active"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.split("\n")
                let name = ""
                for (let i = 0; i < lines.length; i++) {
                    const separator = lines[i].indexOf(":")
                    const type = lines[i].substring(0, separator)
                    if (separator >= 0 && (type === "vpn" || type === "wireguard")) {
                        name = lines[i].substring(separator + 1)
                        break
                    }
                }
                root.vpnName = name
                if (name === "") {
                    root.vpnDevice = ""
                    root.vpnAddress = ""
                    root.vpnGateway = ""
                    root.vpnRx = -1
                    root.vpnTx = -1
                    if (!root.vpnActive && UIState.barPanel === "vpn") UIState.barPanel = ""
                } else if (!p_vpnDetails.running) {
                    p_vpnDetails.requestedName = name
                    p_vpnDetails.running = true
                }
            }
        }
    }

    Process {
        id: p_vpnTunnel
        command: ["ip", "-j", "-d", "link", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const links = JSON.parse(this.text)
                    const tunnel = links.find(link => {
                        const kind = link.linkinfo && link.linkinfo.info_kind
                        return (kind === "wireguard" || (kind === "tun" && link.linkinfo.info_data?.type !== "tap"))
                            && link.flags && link.flags.indexOf("UP") !== -1
                    })
                    root.vpnTunnel = tunnel ? tunnel.ifname : ""
                } catch (e) {
                    root.vpnTunnel = ""
                }
                if (!root.vpnActive && UIState.barPanel === "vpn") UIState.barPanel = ""
            }
        }
    }

    Process {
        id: p_vpnPreview
        command: ["test", "-f", "/tmp/quickshell-vpn-preview"]
        onExited: (exitCode) => {
            root.vpnPreview = exitCode === 0
            if (!root.vpnActive && UIState.barPanel === "vpn") UIState.barPanel = ""
        }
    }

    Process {
        id: p_vpnDetails
        property string requestedName: ""
        command: ["bash", "-c", 'mapfile -t info < <(nmcli -g GENERAL.DEVICES,IP4.ADDRESS,IP4.GATEWAY connection show --active id "$1" 2>/dev/null); dev=${info[0]}; printf "%s\\n%s\\n%s\\n" "$dev" "${info[1]}" "${info[2]}"; if [[ "$dev" =~ ^[a-zA-Z0-9_.-]+$ && -d "/sys/class/net/$dev/statistics" ]]; then cat "/sys/class/net/$dev/statistics/rx_bytes" "/sys/class/net/$dev/statistics/tx_bytes" 2>/dev/null; fi', "bash", root.vpnName]
        stdout: StdioCollector {
            onStreamFinished: {
                if (p_vpnDetails.requestedName !== root.vpnName || root.vpnName === "") return
                const lines = this.text.split("\n")
                root.vpnDevice = lines[0] || ""
                root.vpnAddress = lines[1] || ""
                root.vpnGateway = lines[2] || ""
                root.vpnRx = lines[3] ? Number(lines[3]) : -1
                root.vpnTx = lines[4] ? Number(lines[4]) : -1
            }
        }
    }

    Process {
        id: p_stats
        command: [
            "bash", "-c",
            // LC_ALL=C: nmcli en locale es_* dice "conectado", no "connected".
            "export LC_ALL=C; " +
            // Guest ticks are already counted in user and nice.
            "CPU=$(awk '/^cpu[0-9]* / {total=0; for(i=2;i<=9;i++) total+=$i; " +
            "printf \"%s:%.0f:%.0f,\", $1,total,$5+$6}' /proc/stat); " +
            "RAM=$(free -k | awk '/^Mem:/{print $3 \",\" $2}'); " +
            'GPU=$(bash "$1"); ' +
            "TMP=$(cat /sys/class/thermal/thermal_zone*/temp 2>/dev/null | sort -n | tail -1 || echo 0); " +
            "RX=$(cat /sys/class/net/[ew]*/statistics/rx_bytes 2>/dev/null | awk '{s+=$1}END{print s+0}'); " +
            "NET=$(nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null | grep ':connected:' | head -1 || echo ''); " +
            "BAT_CAP=$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -1 || echo -1); " +
            "BAT_ST=$(cat /sys/class/power_supply/BAT*/status 2>/dev/null | head -1 || echo ''); " +
            "BAT_ENERGY=$(cat /sys/class/power_supply/BAT*/energy_now 2>/dev/null | head -1 || echo 0); " +
            "BAT_FULL=$(cat /sys/class/power_supply/BAT*/energy_full 2>/dev/null | head -1 || echo 0); " +
            "BAT_POWER=$(cat /sys/class/power_supply/BAT*/power_now 2>/dev/null | head -1 || echo 0); " +
            "DF=$(df -Pk / 2>/dev/null | awk 'NR==2{print $5 \",\" $4 \",\" $2}'); " +
            "echo \"$CPU|$RAM|$GPU|$TMP|$RX|$NET|$BAT_CAP|$BAT_ST|$DF|$BAT_ENERGY|$BAT_FULL|$BAT_POWER\"",
            "bash", Quickshell.shellPath("scripts/gpu-stats.sh")
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text.trim().split("|")
                if (p.length < 12) return
                const memory = p[1].split(",")
                root.ramUsedGiB = parseFloat(memory[0]) / 1048576
                root.ramTotalGiB = parseFloat(memory[1]) / 1048576
                root.ram = Math.round(100 * root.ramUsedGiB / root.ramTotalGiB) || 0
                root.updateCpu(p[0])
                const adapter = p[2].split(",")
                root.gpuTemp = parseFloat(adapter[1])
                const g = parseInt(adapter[0])
                root.hasGpu = g >= 0 && g <= 100
                root.gpu = root.hasGpu ? Math.min(100, g) : 0
                root.cpuTemp = Math.round((parseInt(p[3]) || 0) / 1000)
                const storage = p[8].split(",")
                root.disk = Math.min(100, parseInt(storage[0]) || 0)
                root.diskFreeGiB = parseFloat(storage[1]) / 1048576
                root.diskFreeFraction = parseFloat(storage[1]) / parseFloat(storage[2])
                root.resourcesSampled()

                const rx = parseFloat(p[4]) || 0
                const now = Date.now() / 1000
                if (root._rx > 0 && rx >= root._rx && (now - root._rt) > 0) {
                    const k = ((rx - root._rx) / (now - root._rt)) / 1024
                    root.downloadKiBps = k
                    root.netSpeed = k > 1024 ? (k / 1024).toFixed(1) + " MB/s" : Math.floor(k) + " KB/s"
                }
                root._rx = rx
                root._rt = now

                const netInfo = p[5] || ""
                if (!root.wifiDemo && netInfo !== "") {
                    const np = netInfo.split(":")
                    root.netType = np[0] === "ethernet" ? "ethernet" : "wifi"
                    root.netSsid = np[2] || (root.netType === "ethernet" ? "Ethernet" : "Wi-Fi")
                } else if (!root.wifiDemo) {
                    root.netType = "offline"
                    root.netSsid = "Sin conexión"
                }

                const bCap = parseInt(p[6])
                if (!isNaN(bCap) && bCap >= 0) {
                    const charging = (p[7] === "Charging" || p[7] === "Full")
                    root.hasBattery  = true
                    root.batPercent  = bCap
                    root.batCharging = charging

                    // Sonido al enchufar/desenchufar el cargador. Se ignora la
                    // primera lectura para no sonar al iniciar la sesión.
                    if (root._batChargingKnown && charging !== root._batChargingSeen)
                        root.playPowerSound(charging)
                    root._batChargingSeen = charging
                    root._batChargingKnown = true

                    // Aviso único al llegar al 20%; se rearma al cargar o superar el 25%.
                    if (charging || bCap >= 25) root.batLowNotified = false
                    if (bCap <= 20 && !charging && !root.batLowNotified) {
                        root.batLowNotified = true
                        root.notifyLowBattery(bCap)
                    }

                    // La alerta de batería baja desaparece sola en cuanto la
                    // batería supera el 20 % o se conecta el cargador.
                    if (charging || bCap > 20) {
                        root.batWarningVisible = false
                        AlertCenter.resolveSource("battery")
                    }

                    // Autonomía estimada: energy_now / potencia (µWh / µW).
                    const eNow  = parseFloat(p[9]) || 0
                    const eFull = parseFloat(p[10]) || 0
                    const pNow  = parseFloat(p[11]) || 0
                    root.batPower = pNow / 1000000
                    if (pNow > 0 && eNow > 0) {
                        if (charging)
                            root.batMinutes = eFull > eNow ? (eFull - eNow) / pNow * 60 : -1
                        else
                            root.batMinutes = eNow / pNow * 60
                    } else {
                        root.batMinutes = -1
                    }
                }
            }
        }
    }

    Process {
        id: p_powerProfile
        command: [
            "bash", "-c",
            "if command -v powerprofilesctl >/dev/null 2>&1; then " +
            "  printf '1\\n'; powerprofilesctl get 2>/dev/null || printf 'balanced\\n'; " +
            "else printf '0\\nbalanced\\n'; fi; " +
            "for supply in /sys/class/power_supply/*; do " +
            "  [ \"$(cat \"$supply/type\" 2>/dev/null)\" = Battery ] && { printf 'battery\\n'; exit; }; " +
            "done; printf 'desktop\\n'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n")
                root.powerProfileAvailable = (lines[0] || "0").trim() === "1"
                const profile = (lines[1] || "balanced").trim()
                const desktop = (lines[2] || "").trim() === "desktop"
                if (desktop)
                    root.powerProfile = "balanced"
                else if (profile === "power-saver" || profile === "balanced" || profile === "performance")
                    root.powerProfile = profile
                // Al arrancar, sincroniza Hyprland con el perfil que ya tenía
                // power-profiles-daemon (por ejemplo, si quedó en ahorro).
                if (!root._powerProfileSynced) {
                    if (desktop) {
                        root._powerProfileSynced = true
                        const script = Quickshell.shellPath("scripts/power-profile.sh")
                        root.execCmd('bash "' + script + '" restore-desktop')
                    } else {
                        root.applyPowerProfile(root.powerProfile)
                    }
                }
            }
        }
    }

    // sort -r garantiza que la red con '*' (conectada) salga primera y no sea pisada por otro AP del mismo SSID
    Process {
        id: p_wifiScan
        command: [
            "bash", "-c",
            "RAD=$(nmcli radio wifi 2>/dev/null | grep -q 'enabled' && echo 1 || echo 0); " +
            "echo \"RAD:$RAD\"; " +
            "nmcli -t -f TYPE device status 2>/dev/null | grep -qx wifi && echo DEV:1 || echo DEV:0; " +
            "nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list --rescan auto 2>/dev/null | sort -r | head -n 20"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n")
                let list = []
                let seen = {}
                for (let i = 0; i < lines.length; i++) {
                    const l = lines[i]
                    if (!l) continue
                    if (l.startsWith("RAD:")) {
                        root.wifiEnabled = l.substring(4).trim() === "1"
                        continue
                    }
                    if (l.startsWith("DEV:")) {
                        root.wifiAvailable = l.substring(4).trim() === "1"
                        continue
                    }
                    const parts = l.split(":")
                    if (parts.length >= 3) {
                        const inUse = parts[0].trim() === "*"
                        const ssid  = parts[1].trim()
                        const sig   = parseInt(parts[2]) || 0
                        const sec   = (parts[3] || "").trim()
                        if (ssid !== "" && !seen[ssid]) {
                            seen[ssid] = true
                            list.push({
                                active: inUse,
                                ssid:   ssid,
                                signal: sig,
                                secure: sec !== "" && sec !== "--"
                            })
                        }
                    }
                }
                root.wifiList = list
            }
        }
    }

    Process {
        id: p_wifiSaved
        command: ["bash", "-c", 'cat "${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/wifi-passwords.json" 2>/dev/null']
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = this.text.trim()
                if (raw === "") return
                try {
                    const parsed = JSON.parse(raw)
                    if (parsed && typeof parsed === "object" && !Array.isArray(parsed))
                        root.savedWifi = parsed
                } catch (e) {}
            }
        }
    }

    Process {
        id: p_btScan
        command: [
            "bash", "-c",
            "export PATH=\"/run/current-system/sw/bin:$PATH\"; " +
            "if ! command -v bluetoothctl >/dev/null 2>&1; then echo 'NOBT'; exit 0; fi; " +
            "PWR=$(bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && echo 1 || echo 0); " +
            "echo \"PWR:$PWR\"; " +
            "bluetoothctl devices 2>/dev/null | while read -r _ mac name; do " +
            "  [ -z \"$mac\" ] && continue; " +
            "  CONN=$(bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Connected: yes' && echo 1 || echo 0); " +
            "  echo \"DEV:$CONN|$mac|$name\"; " +
            "done | sort -r"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = this.text.trim()
                if (raw === "NOBT") {
                    root.btAvailable = false
                    root.btPowered = false
                    root.btDevices = []
                    return
                }
                root.btAvailable = true
                const lines = raw.split("\n")
                let devs = []
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim()
                    if (line.startsWith("PWR:")) {
                        root.btPowered = line.substring(4) === "1"
                    } else if (line.startsWith("DEV:")) {
                        const p = line.substring(4).split("|")
                        if (p.length >= 3) {
                            devs.push({ connected: p[0] === "1", mac: p[1], name: p[2] || p[1] })
                        }
                    }
                }
                root.btDevices = devs
            }
        }
    }

    Process {
        id: p_static
        command: ["bash", "-c", "echo \"$(whoami)|$(hostname)|$(uname -r)|$({ awk '{h=int($1/3600); m=int(($1%3600)/60); printf \"%dh %02dm\", h, m}' /proc/uptime; })\""]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text.trim().split("|")
                if (p.length >= 4) {
                    root.username = p[0]
                    root.hostname = p[1]
                    root.kernel   = p[2]
                    root.uptime   = p[3]
                }
            }
        }
    }

    Process {
        id: p_distro
        running: true
        command: ["sh", "-c", '. /etc/os-release 2>/dev/null; printf "%s\\n" "${NAME:-Linux}" "${ID:-linux}"; avatar=$(cat "${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/avatar-path" 2>/dev/null); for f in "$avatar" "$HOME/.face" "$HOME/.config/quickshell/avatar.gif" "$HOME/.config/quickshell/avatar.png"; do if [ -f "$f" ]; then printf "%s\\n" "$f"; break; fi; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const l = this.text.trim().split("\n")
                root.distro   = l[0] || "Linux"
                const id      = l[1] || "linux"
                root.distroId = id.startsWith("opensuse") ? "opensuse" : id
                root.avatar   = l[2] || ""
            }
        }
    }

    // En ahorro se espacian las consultas: cada proceso que despierta al CPU
    // cuenta en un portátil. Los valores se siguen actualizando, solo que
    // con menos frecuencia.
    Process {
        id: keyboardQuery
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const keyboards = JSON.parse(this.text).keyboards || []
                    const keyboard = keyboards.find(k => k.main) || keyboards.find(k => k.active_keymap)
                    root.keyboardLayout = keyboard ? (keyboard.active_keymap || "") : ""
                } catch (e) {
                    root.keyboardLayout = ""
                }
            }
        }
    }

    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: keyboardQuery.running = true }
    Timer { interval: root.powerProfile === "power-saver" ? 1800 : 700;  running: true; repeat: true; triggeredOnStart: true; onTriggered: p_fast.running = true }
    Timer { interval: root.powerProfile === "power-saver" ? 5000 : 2500; running: true; repeat: true; triggeredOnStart: true; onTriggered: p_stats.running = true }
    Timer { interval: root.powerProfile === "power-saver" ? 5000 : 2500; running: true; repeat: true; triggeredOnStart: true; onTriggered: p_vpn.running = true }
    Timer { interval: root.powerProfile === "power-saver" ? 5000 : 2500; running: true; repeat: true; triggeredOnStart: true; onTriggered: p_vpnTunnel.running = true }
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: p_vpnPreview.running = true }
    Timer { interval: root.powerProfile === "power-saver" ? 10000 : 4000; running: true; repeat: true; triggeredOnStart: true; onTriggered: p_powerProfile.running = true }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: p_static.running = true }

    Timer { id: powerProfileRefresh; interval: 900;  onTriggered: p_powerProfile.running = true }

    Component.onCompleted: { scanWifi(); scanBluetooth() }
}
