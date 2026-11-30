import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "../services"

// Superficie de captura offscreen para grabar ventanas: Quickshell pinta la
// ventana elegida en el monitor virtual HEADLESS y wf-recorder graba ese
// monitor. Si la ventana queda oculta (otro workspace), record.sh la traslada
// al workspace del monitor virtual en fullscreen para que siga renderizándose
// a plena calidad, y la devuelve al terminar. El SELECTOR de grabación vive
// ahora dentro del panel derecho (RightSidebar), bajo el botón "Grabar".
Scope {
    // ═══ Superficie de captura offscreen (solo mientras dura la sesión) ═══
    Variants {
        // Solo existen mientras dura la sesión: al terminar se destruyen y la
        // siguiente grabación crea una ScreencopyView nueva (reutilizarla hacía
        // que no llegara ningún frame en la segunda grabación).
        model: UIState.windowRecording ? Quickshell.screens : []
        PanelWindow {
            id: captureWin
            required property var modelData
            screen: modelData
            visible: UIState.windowRecording
                     && UIState.windowRecOutput !== ""
                     && modelData.name === UIState.windowRecOutput
            color: Theme.bgShell
            WlrLayershell.namespace: "qs-record-capture"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true

            ScreencopyView {
                anchors.fill: parent
                captureSource: captureWin.visible && UIState.windowRecToplevel
                               ? UIState.windowRecToplevel.wayland
                               : null
                live: true
                paintCursor: false
                onHasContentChanged: {
                    if (hasContent) {
                        contentFallback.stop()
                        UIState.windowPreviewReady()
                    }
                }
                // Si la ventana se cierra o el compositor corta el stream,
                // terminamos la grabación en vez de grabar negro.
                onStopped: {
                    if (UIState.recording && UIState.windowRecording) UIState.stopRecording()
                }
            }

            // Fallback: si el PanelWindow ya es visible pero ScreencopyView
            // no emite hasContent en 1500 ms, señalamos ready de todos modos.
            // En ese punto el HEADLESS output ya recibe frames del compositor
            // aunque Quickshell no lo haya notificado; wf-recorder capturará
            // contenido real. Sin esto, el grabador esperaría 10-18 s y abortaría.
            Timer {
                id: contentFallback
                interval: 1500
                running: false
                onTriggered: {
                    if (captureWin.visible && UIState.windowRecording
                            && !UIState.windowPreviewSignaled) {
                        console.warn("[record] contentFallback: visible sin hasContent → forzando ready")
                        UIState.windowPreviewReady()
                    }
                }
            }
            Connections {
                target: captureWin
                function onVisibleChanged() {
                    if (captureWin.visible) contentFallback.restart()
                    else contentFallback.stop()
                }
            }
        }
    }
}
