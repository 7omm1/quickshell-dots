#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cp -r sidebar services "$tmp/"
cp assets/weather/partly.jpg "$tmp/cover.jpg"
cat > "$tmp/shell.qml" <<'QML'
import Quickshell
import QtQuick
import "sidebar"
ShellRoot {
    Window {
        id: panel
        property Item overlay
        width: 338
        height: 474
        visible: true
        Item { id: background; anchors.fill: parent }
        MediaPlayerFull {
            id: view
            anchors.fill: parent
            backgroundItem: background
        }
        LyricsCache { id: stored }
        Timer {
            running: true
            interval: 100
            onTriggered: {
                const thumb = "https://lh3.googleusercontent.com/album=w120-h120-l90-rj"
                if (view.bestArtworkUrl(thumb) !== "https://lh3.googleusercontent.com/album=s1600-l90-rj"
                        || view.bestArtworkUrl("file:///cover.jpg") !== "file:///cover.jpg")
                    throw Error("Incorrect artwork selection")
                view.artSource = "file://" + Quickshell.shellDir + "/cover.jpg"
                view.lyricKey = view.versionKey
                view.syncedLines = view.parseLrc("[00:01][00:05][Coro]<00:01>Ho<00:02>la\n[00:08]Final")
                view.showLyrics = true
                view.nudgeLyricDelay(-6)
                const entry = stored.read(view.versionKey)
                if (view.currentLineIndex !== 1 || entry.delay !== -6 ||
                    entry.lines[1].voice !== "Coro" || entry.lines[1].words[1].time !== 6)
                    throw Error("Invalid timing or cache")
                view.nudgeLyricDelay(5)
                checkFirst.start()
            }
        }
        Timer {
            id: checkFirst
            interval: 700
            onTriggered: {
                panel.overlay = view.children.find(child => child.objectName === "karaokeOverlay")
                const loader = panel.overlay.children.find(child => child.objectName === "sidebarLyrics")
                const list = loader.item.children.find(child => child.objectName === "karaokeList")
                const top = list.itemAtIndex(0).y - list.contentY
                if (top < list.height * 0.18 || top >= list.height * 0.5)
                    throw Error("First line outside focus area: " + top)
                view.fullscreen = true
                hidePanel.start()
            }
        }
        Timer {
            id: hidePanel
            interval: 200
            onTriggered: {
                const sidebar = panel.overlay.children.find(child => child.objectName === "sidebarLyrics")
                if (!panel.overlay.visible || !sidebar.item?.visible || !view.stageVisible || !view.hasAurora)
                    throw Error("Missing sidebar lyrics or background during fullscreen")
                panel.visible = false
                finish.start()
            }
        }
        Timer {
            id: finish
            interval: 350
            onTriggered: {
                if (!view.stageVisible || !view.karaokeActive)
                    throw Error("Fullscreen hidden with its panel")
                panel.visible = true
                view.fullscreen = false
                view.nudgeLyricDelay(1)
                if (view.currentLineIndex !== -1) throw Error("Invalid backward seek")
                view.showLyrics = false
                reopen.start()
            }
        }
        Timer {
            id: reopen
            interval: 400
            onTriggered: {
                view.syncedLines = Array.from({length: 60}, (_, i) => ({time: i * 3, text: "Verso " + i}))
                view.lyricDelay = -91
                view.showLyrics = true
                checkReopen.start()
            }
        }
        Timer {
            id: checkReopen
            interval: 120
            onTriggered: {
                const loader = panel.overlay.children.find(child => child.objectName === "sidebarLyrics")
                const list = loader.item.children.find(child => child.objectName === "karaokeList")
                const line = list.itemAtIndex(30)
                if (view.currentLineIndex !== 30 || !line ||
                        Math.abs(line.y + line.verseHeight / 2 - list.contentY - list.height * 0.42) > 2)
                    throw Error("Reopened karaoke did not focus the current verse")
                console.log("Karaoke passed")
                Qt.quit()
            }
        }
    }
}
QML
env -i HOME="$tmp" PATH="$PATH" XDG_RUNTIME_DIR="$tmp" LANG=C.UTF-8 \
    QT_QPA_PLATFORM=offscreen timeout 8 qs -p "$tmp" 2>&1 | tee "$tmp/log"
grep -q 'Karaoke passed' "$tmp/log"
! grep -Eq 'Cannot use same item on different windows|Cannot make QOpenGLContext current|TypeError|ReferenceError' "$tmp/log"
