import Quickshell.Io
import QtQuick

Process {
    id: monitor

    signal refreshRequested()

    running: true
    stdout: SplitParser { onRead: monitor.refreshRequested() }
    onStarted: refreshRequested()
    onExited: {
        refreshRequested()
        reconnect.restart()
    }

    property Timer reconnect: Timer {
        interval: 5000
        onTriggered: monitor.running = true
    }
}
