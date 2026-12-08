pragma ComponentBehavior: Bound
import Quickshell.Wayland
import "../services"

WlSessionLock {
    id: sessionLock
    locked: LockState.locked

    WlSessionLockSurface {
        color: "transparent"
        onVisibleChanged: if (visible) lockView.forceActiveFocus()

        LockView {
            id: lockView
            anchors.fill: parent
            secure: sessionLock.secure
        }
    }
}
