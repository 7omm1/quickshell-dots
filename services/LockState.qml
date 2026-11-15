pragma Singleton
import Quickshell
import Quickshell.Services.Pam
import QtQuick

// Pantalla de bloqueo propia (sin depender de hyprlock/swaylock).
// Verifica la contraseña con PAM y mantiene el bloqueo hasta que sea correcta.
Singleton {
    id: root

    property bool locked: false
    property string password: ""
    property string errorText: ""
    property bool authenticating: false
    property int failCount: 0

    readonly property string user: Quickshell.env("USER") || "user"

    function show() {
        password = ""
        errorText = ""
        authenticating = false
        locked = true
    }

    function hide() {
        if (pam.active) pam.abort()
        locked = false
        password = ""
        errorText = ""
        authenticating = false
    }

    function attempt() {
        if (authenticating) return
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
                root.hide()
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
