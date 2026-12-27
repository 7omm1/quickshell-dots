#!/usr/bin/env bash
# Run the real services offscreen, without the desktop or its notification daemon.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp"/{services,scripts,bin,data/quickshell}
cp scripts/persistent-list.sh "$tmp/scripts/"
cp services/{AlarmSchedule.js,ReminderService.qml,PersistentList.qml} "$tmp/services/"
cd "$tmp"
cat > services/UIState.qml <<'QML'
pragma Singleton
import Quickshell
Singleton { property bool dnd: false }
QML
cat > shell.qml <<'QML'
import Quickshell
import QtQuick
import "services"
ShellRoot {
    readonly property bool ready: ReminderService.loaded
    PersistentList {
        filename: "burst.json"
        onLoaded: {
            save(["first"])
            save(["second"])
            save(["ñ".repeat(150000)])
        }
    }
    Timer {
        running: true
        interval: Quickshell.env("RUN_MS") || 1200
        onTriggered: {
            console.log("alarms", ReminderService.activeAlarms.length)
            Qt.quit()
        }
    }
}
QML
for command in notify-send paplay pw-play; do
    ln -s /bin/true "bin/$command"
done
run() {
    env -i HOME="$tmp" PATH="$tmp/bin:$PATH" XDG_RUNTIME_DIR="$tmp" LANG=C.UTF-8 \
        XDG_DATA_HOME="$tmp/data" QT_QPA_PLATFORM=offscreen RUN_MS="${2:-1200}" timeout 12 qs -p "$tmp" 2>&1 | tee log
    grep -q "alarms $1" log
}
data=data/quickshell
printf '[{"id":"abc","title":"test","date":"%s","time":"%s","alarm":true}]' \
    "$(date -d '3 hours ago' +%F)" "$(date -d '3 hours ago' +%H:%M)" > original
cp original "$data/calendar_reminders.json"
cat > bin/mv <<'SH'
#!/usr/bin/env bash
if [[ ${!#} == */calendar_alarm_history.json && ! -e $HOME/failed ]]; then
    touch "$HOME/failed"
    exit 1
fi
exec /usr/bin/mv "$@"
SH
chmod +x bin/mv
run 1 6500
test "$(grep -c 'No se pudo guardar calendar_alarm_history.json' log)" = 1
test -s "$data/calendar_alarm_history.json"
python3 -c 'import json; assert json.load(open("data/quickshell/burst.json")) == ["ñ"*150000]'
run 0
cmp original "$data/calendar_reminders.json"
printf '[{}]' > "$data/calendar_alarm_history.json"
run 1
grep -q 'No se pudo leer calendar_alarm_history.json' log
test "$(cat "$data/calendar_alarm_history.json")" = '[{}]'
printf '{' > "$data/calendar_reminders.json"
run 0
grep -q 'No se pudo leer calendar_reminders.json' log
test "$(cat "$data/calendar_reminders.json")" = '{'
