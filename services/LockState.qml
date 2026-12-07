pragma Singleton
import Quickshell
import Quickshell.Services.Pam
import Quickshell.Services.Mpris
import QtQuick

// Pantalla de bloqueo propia (sin depender de hyprlock/swaylock).
// Verifica la contraseña con PAM y mantiene el bloqueo hasta que sea correcta.
//
// Al bloquear también pausa los reproductores MPRIS que estuvieran sonando y
// los reanuda al desbloquear. La UI de bloqueo se anima a partir de `locked`,
// `unlocking` y `failCount`.
Singleton {
    id: root

    property bool locked: false
    property string password: ""
    property string errorText: ""
    property bool authenticating: false
    property bool unlocking: false
    property int failCount: 0

    // Si se desactiva, la música se queda en pausa después de desbloquear.
    property bool resumeOnUnlock: true

    // Referencias a los reproductores que pausamos nosotros. Se reanudan solo
    // esos (no se arranca música que ya estuviera parada al bloquear).
    property var _pausedPlayers: []

    readonly property string user: Quickshell.env("USER") || "user"

    function show() {
        if (locked && !unlocking) return
        unlockDelay.stop()
        password = ""
        errorText = ""
        authenticating = false
        unlocking = false
        locked = true
        UIState.closeAll()
        pauseMedia()
    }

    function hide() {
        unlockDelay.stop()
        if (pam.active) pam.abort()
        locked = false
        password = ""
        errorText = ""
        authenticating = false
        unlocking = false
        resumeMedia()
    }

    function attempt() {
        if (authenticating || unlocking) return
        if (password.length === 0) {
            errorText = "Introduce tu contraseña"
            return
        }
        errorText = ""
        authenticating = true
        if (!pam.start()) {
            authenticating = false
            errorText = "No se pudo iniciar PAM"
        }
    }

    // ── Pausa / reanudación de lo que suena detrás del bloqueo ──────────────
    function pauseMedia() {
        const paused = []
        const players = Mpris.players.values
        for (let i = 0; i < players.length; i++) {
            const p = players[i]
            if (!p) continue
            try {
                if (p.playbackState === MprisPlaybackState.Playing) {
                    p.pause()
                    paused.push(p)
                }
            } catch (e) {}
        }
        _pausedPlayers = paused
    }

    function resumeMedia() {
        const paused = _pausedPlayers || []
        _pausedPlayers = []
        if (!resumeOnUnlock) return
        for (let i = 0; i < paused.length; i++) {
            const p = paused[i]
            if (!p) continue
            try {
                if (p.playbackState !== MprisPlaybackState.Playing)
                    p.play()
            } catch (e) {}
        }
    }

    // Da un instante de feedback visual (candado abriéndose / check) antes de
    // retirar la capa de bloqueo, para que el desbloqueo no sea un corte seco.
    Timer {
        id: unlockDelay
        interval: 460
        onTriggered: root.hide()
    }

    PamContext {
        id: pam
        config: "login"
        user: root.user

        onResponseRequiredChanged: {
            if (responseRequired) pam.respond(root.password)
        }

        onCompleted: function(result) {
            root.authenticating = false
            if (result === PamResult.Success) {
                root.errorText = ""
                root.unlocking = true
                root.password = ""
                unlockDelay.restart()
            } else {
                root.errorText = (result === PamResult.MaxTries)
                    ? "Demasiados intentos. Espera un momento."
                    : "Contraseña incorrecta"
                root.password = ""
                root.failCount++
            }
        }

        onError: function(err) {
            root.authenticating = false
            root.errorText = "Error de autenticación: " + PamError.toString(err)
            root.password = ""
            root.failCount++
        }
    }
}
