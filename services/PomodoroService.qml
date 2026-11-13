pragma Singleton
import Quickshell
import QtQuick

Singleton {
    id: root

    // Duraciones en minutos
    property int workMin:  25
    property int shortMin: 5
    property int longMin:  15
    property int cyclesBeforeLong: 4

    property string mode: "work"          // "work" | "short" | "long"
    property bool   running: false
    property int    remaining: 25 * 60    // segundos
    property int    sessionsDone: 0
    property double endAt: 0

    function durationOf(m) {
        return (m === "work" ? workMin : m === "short" ? shortMin : longMin) * 60
    }

    readonly property int  total:    durationOf(mode)
    readonly property real progress: total > 0 ? 1 - remaining / total : 0
    readonly property bool active:   running || remaining !== total
    readonly property string display: {
        const m = Math.floor(remaining / 60), s = remaining % 60
        return String(m).padStart(2, "0") + ":" + String(s).padStart(2, "0")
    }

    function tick() { remaining = Math.max(0, Math.round((endAt - Date.now()) / 1000)) }

    function start() {
        if (running) return
        if (remaining <= 0) remaining = total
        endAt = Date.now() + remaining * 1000
        running = true
    }
    function pause()  { if (!running) return; tick(); running = false }
    function toggle() { running ? pause() : start() }
    function reset()  { running = false; remaining = total }
    function setMode(m) { running = false; mode = m; remaining = durationOf(m) }
    function skip()   { running = false; advance() }

    // dir = +1 / -1 (5 min en foco, 1 min en descansos). Solo en reposo.
    function adjust(dir) {
        if (active) return
        const step = mode === "work" ? 5 : 1
        const cur  = mode === "work" ? workMin : mode === "short" ? shortMin : longMin
        const v    = Math.max(1, Math.min(120, cur + dir * step))
        if (mode === "work") workMin = v
        else if (mode === "short") shortMin = v
        else longMin = v
        remaining = total
    }

    function advance() {
        if (mode === "work") {
            sessionsDone++
            setMode(sessionsDone % cyclesBeforeLong === 0 ? "long" : "short")
        } else {
            setMode("work")
        }
    }

    function finish() {
        const wasWork = mode === "work"
        Quickshell.execDetached(["notify-send", "-a", "Pomodoro",
            wasWork ? "Pomodoro terminado" : "Descanso terminado",
            wasWork ? "Hora de descansar." : "Listo para otra sesión de enfoque."])
        advance()
    }

    Timer {
        interval: 500
        running: root.running
        repeat: true
        onTriggered: { root.tick(); if (root.remaining <= 0) root.finish() }
    }
}
