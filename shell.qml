import Quickshell
import Quickshell.Io
import QtQuick
import "services"
import "bar"
import "sidebar"
import "osd"
import "notifications"
import "launcher"
import "clipboard"

ShellRoot {
    // Primero el capturador externo: queda debajo de la barra y de los paneles.
    PanelCatcher {}
    Bar {}
    BatteryPanel {}
    AlertPanel {}
    WifiPanel {}
    BluetoothPanel {}
    VolumePanel {}
    LeftSidebar {}
    RightSidebar {}
    LockScreen {}
    CaptureOverlay {}
    RecordWindow {}
    CalendarPopup {}
    OSD {}
    NotificationPopups {}
    Launcher {}
    ClipboardPanel {}

    // Manejador IPC global: permite controlar Quickshell desde Hyprland (qs ipc call shell <fn>)
    IpcHandler {
        target: "shell"

        function toggleLauncher(): void { UIState.toggleLauncher() }
        function toggleLeft(): void { UIState.toggleLeft() }
        function toggleRight(): void { UIState.toggleRight() }
        function toggleCalendar(): void { UIState.toggleCalendar() }
        function toggleClipboard(): void { UIState.toggleClipboard() }
        function openWallpapers(): void { LeftSidebarState.showTab(2) }
        function openTranslator(): void { LeftSidebarState.showTab(3) }
        function toggleBatteryPanel(): void { BatteryPanelState.toggle() }
        function toggleAlerts(): void { AlertCenter.toggle() }
        function clearAlerts(): void { AlertCenter.clearAll() }
        function toggleWifiPanel(): void { WifiPanelState.toggle() }
        function toggleBluetoothPanel(): void { BluetoothPanelState.toggle() }
        function toggleVolumePanel(): void { VolumePanelState.toggle() }
        function toggleDnd(): void { UIState.dnd = !UIState.dnd }
        function toggleRecord(): void { UIState.toggleRecording() }
        function closeRecord(): void { UIState.recordDialog = false }
        function recordWindow(addr: string): void { UIState.startRecordingWindow(addr) }
        function stopRecord(): void { UIState.stopRecording() }

        function lock(): void { LockState.show() }
        function unlock(): void { LockState.hide() }
        function logout(): void { UIState.logout() }
        function restartShell(): void { Quickshell.reload(true) }

        function toggleCapture(): void { UIState.toggleCaptureDialog() }
        function captureFullScreen(): void { UIState.captureFullScreen() }
        function captureRegion(): void { UIState.captureRegion() }
        function captureFreehand(): void { UIState.startFreehandCapture() }
        function captureCancel(): void { UIState.freehandCapture = false }

        function toggleTool(name: string): void { UIState.toggleTool(name) }

        function volUp(): void { System.changeVolume(0.05) }
        function volDown(): void { System.changeVolume(-0.05) }
        function volMute(): void { System.toggleMute() }

        function brightUp(): void { System.changeBrightness(0.05) }
        function brightDown(): void { System.changeBrightness(-0.05) }

        function reloadTheme(): void { Theme.reloadWalColors() }
    }
}
