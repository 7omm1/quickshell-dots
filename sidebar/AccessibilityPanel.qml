import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../services"

ColumnLayout {
    id: root
    Layout.fillWidth: true
    spacing: 6

    property bool magnifierOn: false
    property bool voiceOn: false
    property bool voiceAvailable: false
    property string voiceTool: ""
    property bool voicePending: false
    property bool keyboardOn: false
    property bool keyboardAvailable: false
    property string keyboardTool: ""
    property bool keyboardPending: false
    property string language: "latam"

    readonly property string home: Quickshell.env("HOME")
    readonly property string scriptsDir: home + "/.config/quickshell/scripts"

    function notify(title, body) {
        Quickshell.execDetached(["notify-send", title, body])
    }

    function refreshAll() {
        queryZoom.running = true
        queryLayout.running = true
        checkVoice.running = true
        checkVoiceRunning.running = true
        checkKeyboard.running = true
        checkKeyboardRunning.running = true
    }

    // ── Lupa: rueda del ratón + pellizco de dos dedos ──
    function toggleMagnifier() {
        magnifierOn = !magnifierOn
        Quickshell.execDetached(["bash", "-c",
            "bash " + scriptsDir + "/magnifier.sh " + (magnifierOn ? "on" : "off")])
        if (magnifierOn)
            notify("Lupa activada", "Rueda del ratón para acercar o alejar. En el touchpad, pellizca con dos dedos.")
        else
            notify("Lupa desactivada", "Zoom restablecido al 100 %.")
        zoomRefreshTimer.restart()
    }

    // ── Dictado por voz ──
    function startVoice() {
        if (voiceTool === "") {
            installVoice()
            return
        }
        const model = home + "/.config/nerd-dictation/model"
        Quickshell.execDetached(["bash", "-c",
            "nohup " + voiceTool + " begin --input=PW-CAT --simulate-input-tool=WTYPE"
            + " --vosk-model-dir=\"" + model + "\" --continuous --timeout=0"
            + " >/dev/null 2>&1 &"])
        voiceOn = true
        notify("Dictado por voz", "Habla y el texto se escribirá en la ventana activa.")
        voiceRefreshTimer.restart()
    }

    function stopVoice() {
        if (voiceTool !== "")
            Quickshell.execDetached(["bash", "-c",
                voiceTool + " end >/dev/null 2>&1; pkill -f '[n]erd-dictation begin' 2>/dev/null"])
        else
            Quickshell.execDetached(["bash", "-c", "pkill -f '[n]erd-dictation begin' 2>/dev/null"])
        voiceOn = false
        voiceRefreshTimer.restart()
    }

    function toggleVoice() {
        if (voiceOn) stopVoice()
        else if (voiceAvailable) startVoice()
        else installVoice()
    }

    function installVoice() {
        if (voicePending) return
        voicePending = true
        notify("Dictado por voz", "Instalando nerd-dictation y el modelo de español. Puede tardar un momento…")
        Quickshell.execDetached(["bash", "-c",
            "bash " + scriptsDir + "/install-voice.sh >/tmp/quickshell-voice-install.log 2>&1"])
        voiceInstallTimer.restart()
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

    Component.onCompleted: refreshAll()

    Connections {
        target: UIState
        function onToolDialogChanged() {
            if (UIState.toolDialog === "accessibility") root.refreshAll()
        }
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
        onTriggered: { checkVoiceRunning.running = true; checkVoice.running = true }
    }

    Timer {
        id: keyboardRefreshTimer
        interval: 800
        repeat: false
        onTriggered: checkKeyboardRunning.running = true
    }

    Timer {
        id: voiceInstallTimer
        interval: 2500
        repeat: true
        running: root.voicePending
        onTriggered: checkVoice.running = true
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
        running: UIState.toolDialog === "accessibility"
        triggeredOnStart: true
        onTriggered: {
            queryZoom.running = true
            checkVoiceRunning.running = true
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
        command: ["bash", "-c",
            "p=\"$HOME/.local/bin/nerd-dictation\"; " +
            "if [ -x \"$p\" ]; then echo \"$p\"; else command -v nerd-dictation 2>/dev/null; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = (this.text || "").trim()
                root.voiceTool = v
                root.voiceAvailable = v !== ""
                if (v !== "" && root.voicePending) {
                    root.voicePending = false
                    notify("Dictado por voz", "Instalado. Pulsa el botón para empezar a dictar.")
                }
            }
        }
    }

    Process {
        id: checkVoiceRunning
        command: ["bash", "-c",
            "pgrep -f '[n]erd-dictation begin' >/dev/null 2>&1 && echo yes || echo no"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.voicePending) return
                root.voiceOn = (this.text || "").trim() === "yes"
            }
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

    PillBtn {
        Layout.fillWidth: true
        icon: "󰙎"
        label: "Lupa"
        detail: root.magnifierOn ? "Activa" : "Inactiva"
        ink: Theme.foam
        active: root.magnifierOn
        onAct: root.toggleMagnifier()
    }

    PillBtn {
        Layout.fillWidth: true
        icon: "󰍬"
        label: "Interacción por voz"
        detail: root.voicePending ? "Instalando…"
            : (root.voiceOn ? "Escuchando" : (root.voiceAvailable ? "Inactiva" : "Instalar"))
        ink: Theme.accent
        active: root.voiceOn
        onAct: root.toggleVoice()
    }

    PillBtn {
        Layout.fillWidth: true
        icon: "󰌌"
        label: "Teclado virtual"
        detail: root.keyboardPending ? "Instalando…"
            : (root.keyboardOn ? "Visible" : (root.keyboardAvailable ? "Oculto" : "Instalar"))
        ink: Theme.gold
        active: root.keyboardOn
        onAct: root.toggleKeyboard()
    }

    Text {
        visible: root.magnifierOn
        Layout.fillWidth: true
        text: "Rueda del ratón: acercar / alejar · Pellizco de dos dedos en el touchpad"
        color: Theme.fgMute
        font.family: Theme.font
        font.pixelSize: 9
        wrapMode: Text.WordWrap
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
