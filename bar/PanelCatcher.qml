import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"

// Capa transparente que cubre el escritorio mientras hay algún panel abierto.
// Un clic fuera de los paneles y de la barra cierra todos los paneles.
// Debe declararse antes de Bar para quedar por debajo de ella en la misma capa.
Scope {
    id: root

    Variants {
        model: UIState.realScreens

        PanelWindow {
            required property var modelData
            screen: modelData
            visible: UIState.anyPanelOpen
            color: "transparent"
            WlrLayershell.namespace: "qs-panel-catcher"
            WlrLayershell.layer: WlrLayer.Top
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors.top: true; anchors.bottom: true; anchors.left: true; anchors.right: true

            MouseArea {
                anchors.fill: parent
                onPressed: UIState.closeAll()
            }
        }
    }
}
