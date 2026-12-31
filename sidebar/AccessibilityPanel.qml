import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../services"

ColumnLayout {
    id: root
    Layout.fillWidth: true
    spacing: 6

    property bool panelActive: UIState.toolDialog === "accessibility"

    property bool magnifierOn: false
    property bool voiceOn: false
    property bool voiceAvailable: false
    property var voiceStatus: ({ phase: "idle", missing: [] })
    property bool voicePending: false
    property string voiceMode: "mix"
    property string pendingVoiceMode: ""
    property bool keyboardOn: false
    property bool keyboardAvailable: false
    property string keyboardTool: ""
    property bool keyboardPending: false
    property string language: "latam"

    readonly property string home: Quickshell.env("HOME")
    readonly property string scriptsDir: Quickshell.shellDir + "/scripts"

    function notify(title, body) {
        Quickshell.execDetached(["notify-send", title, body])
    }

    function refreshAll() {
        queryZoom.running = true
        queryLayout.running = true
        checkVoice.running = true
        checkKeyboard.running = true
        checkKeyboardRunning.running = true
    }

    // ── Lupa: rueda del ratón + pellizco de dos dedos ──
    function toggleMagnifier() {
        magnifierOn = !magnifierOn
        Quickshell.execDetached(["bash", scriptsDir + "/magnifier.sh", magnifierOn ? "on" : "off"])
        if (magnifierOn)
            notify("Lupa activada", "Rueda del ratón para acercar o alejar. En el touchpad, pellizca con dos dedos.")
        else
            notify("Lupa desactivada", "Zoom restablecido al 100 %.")
        zoomRefreshTimer.restart()
    }

    function voiceCommand(action) {
        if (action === "install") {
            voicePending = true
            voiceStatus = { phase: "installing", message: "Autoriza la instalación en la terminal." }
        }
        Quickshell.execDetached(["python3", scriptsDir + "/voice-control.py", action, voiceMode])
        voiceRefreshTimer.restart()
    }

    function toggleVoice() {
        if (voiceOn) voiceCommand("stop")
        else if (voicePending || voiceSelect.running) return
        else if (!Audio.hasInput) notify("Dictado por voz", "No hay micrófono disponible.")
        else if (Audio.inputMuted) notify("Dictado por voz", "El micrófono está silenciado.")
        else if (voiceAvailable) voiceCommand("start")
        else {
            notify("Dictado por voz", "Instalando el modelo de voz. El micrófono se activará al terminar.")
            voiceCommand("install")
        }
    }

    function selectVoiceMode(mode) {
        if (voiceOn || voicePending || voiceSelect.running || mode === voiceMode) return
        pendingVoiceMode = mode
        voiceSelect.running = true
    }

    // ── Teclado virtual ──
    function toggleKeyboard() {
        if (!keyboardAvailable) {
            if (!keyboardPending) {
                keyboardPending = true
                notify("Teclado virtual", "Instalando wvkbd…")
                Quickshell.execDetached(["bash", "-c",
                    "bash " + scriptsDir + "/ensure-tools.sh keyboard >/tmp/quickshell-keyboard-install.log 2>&1"])
                keyboardInstallTimer.restart()
            }
            return
        }
        keyboardOn = !keyboardOn
        const tool = keyboardTool
        const args = tool === "wvkbd-mobintl" ? " -L 260" : ""
        const start = "nohup " + tool + args + " >/dev/null 2>&1 &"
        const stop = "pkill -x " + tool + " 2>/dev/null"
        Quickshell.execDetached(["bash", "-c", keyboardOn ? start : stop])
        keyboardRefreshTimer.restart()
    }

    function setLanguage(code) {
        language = code
        Quickshell.execDetached(["hyprctl", "eval",
            'hl.config({ input = { kb_layout = "' + code + '" } })'])
        Qt.callLater(function() { queryLayout.running = true })
    }

    Component.onCompleted: {
        if (panelActive)
            refreshAll()
    }

    onPanelActiveChanged: {
        if (panelActive)
            refreshAll()
    }

    Timer {
        id: zoomRefreshTimer
        interval: 350
        onTriggered: queryZoom.running = true
    }

    Timer {
        id: voiceRefreshTimer
        interval: 1200
        repeat: false
        onTriggered: checkVoice.running = true
    }

    Timer {
        id: keyboardRefreshTimer
        interval: 800
        repeat: false
        onTriggered: checkKeyboardRunning.running = true
    }

    Timer {
        id: keyboardInstallTimer
        interval: 2000
        repeat: true
        running: root.keyboardPending
        onTriggered: checkKeyboard.running = true
    }

    // Mantiene sincronizados los estados mientras el panel está abierto.
    Timer {
        interval: 2500
        repeat: true
        running: root.panelActive
        triggeredOnStart: true
        onTriggered: {
            queryZoom.running = true
            checkVoice.running = true
            checkKeyboardRunning.running = true
        }
    }

    Process {
        id: queryZoom
        command: ["bash", "-c",
            "hyprctl getoption cursor:zoom_factor 2>/dev/null | sed -n 's/^float: //p'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = parseFloat(this.text || "1")
                if (!isNaN(v)) root.magnifierOn = v > 1.05
            }
        }
    }

    Process {
        id: queryLayout
        command: ["bash", "-c",
            "hyprctl getoption input:kb_layout 2>/dev/null | sed -n 's/^str: //p'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = (this.text || "").trim()
                if (v !== "") root.language = v
            }
        }
    }

    Process {
        id: checkVoice
        command: ["python3", root.scriptsDir + "/voice-control.py", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const state = JSON.parse(this.text)
                    if (!voiceSelect.running) root.voiceMode = state.mode || "mix"
                    root.voiceStatus = state
                    root.voicePending = state.phase === "installing"
                    root.voiceOn = state.phase === "starting" || state.phase === "listening"
                    root.voiceAvailable = (state.missing || []).length === 0
                } catch (e) {
                    root.voiceStatus = { phase: "error", message: "No se pudo consultar el dictado." }
                    root.voiceOn = false
                }
            }
        }
    }

    Process {
        id: voiceSelect
        command: ["python3", root.scriptsDir + "/voice-control.py", "select", root.pendingVoiceMode]
        onExited: (code) => {
            if (code === 0) root.voiceMode = root.pendingVoiceMode
            root.pendingVoiceMode = ""
            checkVoice.running = true
        }
    }

    Process {
        id: checkKeyboard
        command: ["bash", "-c",
            "if command -v wvkbd-mobintl >/dev/null 2>&1; then echo wvkbd-mobintl; " +
            "elif command -v squeekboard >/dev/null 2>&1; then echo squeekboard; " +
            "elif command -v onboard >/dev/null 2>&1; then echo onboard; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = (this.text || "").trim()
                root.keyboardTool = v
                root.keyboardAvailable = v !== ""
                if (v !== "" && root.keyboardPending) {
                    root.keyboardPending = false
                    notify("Teclado virtual", "Instalado. Pulsa el botón para mostrarlo.")
                }
            }
        }
    }

    Process {
        id: checkKeyboardRunning
        command: ["bash", "-c",
            "p=\"${1}\"; [ -n \"$p\" ] && pgrep -x \"$p\" >/dev/null 2>&1 && echo yes || echo no",
            "bash", root.keyboardTool]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.keyboardPending) return
                root.keyboardOn = (this.text || "").trim() === "yes"
            }
        }
    }

    MiniBtn {
        Layout.fillWidth: true
        icon: "󰙎"
        label: "Lupa"
        detail: root.magnifierOn ? "Activa" : "Inactiva"
        ink: Theme.foam
        active: root.magnifierOn
        onAct: root.toggleMagnifier()
    }

    MiniBtn {
        Layout.fillWidth: true
        icon: "󰍬"
        label: "Interacción por voz"
        ink: Theme.accent
        active: root.voiceOn
        onAct: root.toggleVoice()
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: [
                { code: "mix", label: "Español" },
                { code: "en", label: "English" }
            ]
            delegate: MiniBtn {
                required property var modelData
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                label: modelData.label
                active: root.voiceMode === modelData.code
                enabled: !root.voiceOn && !root.voicePending && !voiceSelect.running
                onAct: root.selectVoiceMode(modelData.code)
            }
        }
    }

    MiniBtn {
        Layout.fillWidth: true
        icon: "󰌌"
        label: "Teclado virtual"
        detail: root.keyboardPending ? "Instalando…"
            : (root.keyboardOn ? "Visible" : (root.keyboardAvailable ? "Oculto" : "Instalar"))
        ink: Theme.gold
        active: root.keyboardOn
        onAct: root.toggleKeyboard()
    }



    GridLayout {
        Layout.fillWidth: true
        columns: 5
        columnSpacing: 4
        rowSpacing: 4

        Repeater {
            model: [
                { code: "latam", label: "LATAM" },
                { code: "es",    label: "ES" },
                { code: "us",    label: "US" },
                { code: "fr",    label: "FR" },
                { code: "de",    label: "DE" }
            ]

            delegate: MiniBtn {
                required property var modelData
                Layout.fillWidth: true
                label: modelData.label
                active: root.language === modelData.code
                onAct: root.setLanguage(modelData.code)
            }
        }
    }
}
