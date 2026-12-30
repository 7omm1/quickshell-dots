import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "services"
import "bar"
import "sidebar"
import "osd"
import "notifications"
import "launcher"

ShellRoot {
    Component.onCompleted: Weather.refresh()

    // Create themed surfaces only after the saved palette has been applied.
    LazyLoader {
        active: Theme.ready
        Scope {
            PanelCatcher {}
            ScreenFrame {}
            Bar {}
            AlarmPanel {}
            BarPopout {}
            AlertEdgePanel {}
            LeftSidebar {}
            LeftEdgeTabs {}
            RightSidebar {}
            CaptureOverlay {}
            OSD {}
            BatteryWarning {}
            NotificationPopups {}
            Launcher {}
            BottomLauncherTrigger {}
        }
    }
    PersistentProperties {
        id: quickControlSession
        reloadableId: "quickControls"
        property bool dnd: false
        property bool rightOpen: false
        property string toolDialog: ""
        property bool captureDialog: false
        property bool recordDialog: false
        onReloaded: {
            UIState.dnd = dnd
            UIState.rightOpen = rightOpen
            UIState.toolDialog = toolDialog
            UIState.captureDialog = captureDialog
            UIState.recordDialog = recordDialog
        }
    }
    Connections {
        target: UIState
        function onDndChanged() { quickControlSession.dnd = UIState.dnd }
        function onRightOpenChanged() { quickControlSession.rightOpen = UIState.rightOpen }
        function onToolDialogChanged() { quickControlSession.toolDialog = UIState.toolDialog }
        function onCaptureDialogChanged() { quickControlSession.captureDialog = UIState.captureDialog }
        function onRecordDialogChanged() { quickControlSession.recordDialog = UIState.recordDialog }
    }
    // Conserva la solicitud antes de que la nueva superficie adopte el bloqueo.
    PersistentProperties {
        id: lockSession
        reloadableId: "sessionLock"
        property double lockedSince: 0

        onReloaded: {
            if (lockedSince > 0) {
                LockState.lockedAt = lockedSince
                LockState.locked = true
            }
        }
    }
    Connections {
        target: LockState
        function onLockedChanged() {
            lockSession.lockedSince = LockState.locked ? LockState.lockedAt : 0
        }
    }
    LockScreen {}

    // Manejador IPC global: permite controlar Quickshell desde Hyprland (qs ipc call shell <fn>)
    IpcHandler {
        target: "shell"

        function toggleLauncher(): void { LauncherState.toggle() }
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
        function toggleNightLight(): void { UIState.toggleNightLight() }
        function toggleRecord(): void { UIState.toggleRecording() }
        function closeRecord(): void { UIState.recordDialog = false }
        function stopRecord(): void { UIState.stopRecording() }
        function testAlarm(): void {
            ReminderService.ring({ title: "Prueba de alarma", note: "", allday: false }, Qt.formatTime(new Date(), "HH:mm"))
        }

        function lock(): void { LockState.show() }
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
