#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
src=$PWD
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home with spaces"
export XDG_CONFIG_HOME="$HOME/config" XDG_STATE_HOME="$HOME/state" XDG_DATA_HOME="$HOME/data"
export XDG_CACHE_HOME="$HOME/cache" XDG_PICTURES_DIR="$HOME/pictures"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0
unset HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS QS_DOTS_SELECTED
mkdir -p "$tmp/bin" "$XDG_CONFIG_HOME/hypr" "$XDG_DATA_HOME/quickshell" "$XDG_CACHE_HOME"
export PATH="$tmp/bin:/usr/bin:/bin"
for cmd in pkill sudo pkexec systemctl hyprctl qs quickshell curl wget; do
    printf '#!/bin/sh\necho %s >> "$HOME/unexpected"\nexit 1\n' "$cmd" > "$tmp/bin/$cmd"
    chmod +x "$tmp/bin/$cmd"
done

# Use existing history only. Overlay uncommitted code in the disposable clone.
git clone -q --bare --no-tags --no-hardlinks "$src" "$tmp/remote"
# A pull request runner may start in detached HEAD mode.
git -C "$tmp/remote" update-ref refs/heads/fixture HEAD
git -C "$tmp/remote" symbolic-ref HEAD refs/heads/fixture
git clone -q --no-tags "$tmp/remote" "$tmp/repo"
cd "$tmp/repo"
for file in install.sh update.sh uninstall.sh scripts/{install-files.py,system-backup.sh,sync-theme-external.sh,sync-sddm-theme.sh} scripts/persistent-list.sh services/{AlarmSchedule.js,ReminderService.qml,PersistentList.qml}; do
    cp "$src/$file" "$file"
    if git ls-files --error-unmatch "$file" &>/dev/null; then
        git update-index --assume-unchanged "$file"
    else
        echo "/$file" >> .git/info/exclude
    fi
done
# Keep the app fixture small and avoid invoking graphics and compiler tools.
git ls-files -z dotfiles | xargs -0 git update-index --assume-unchanged
mv dotfiles "$tmp/original"
mkdir -p dotfiles/{config/kitty,home}
cp "$tmp/original/home/.zshrc" dotfiles/home/
cp "$tmp/original/config/kitty/kitty.conf" dotfiles/config/kitty/
export REAL_GIT=$(command -v git)
export HEAD_ID=$(git rev-parse HEAD)
# Only the remote tag advertisement and its refspec are simulated. Fetch the
# advertised object from the local clone without creating tags or commits.
cat > "$tmp/bin/git" <<'SH'
#!/usr/bin/env bash
set -eu
case "$1" in
    ls-remote)
        [[ "${FAIL:-}" != network ]] || exit 1
        for tag in ${TAGS:-}; do printf '%s\trefs/tags/%s\n' "$HEAD_ID" "$tag"; done
        exit 0 ;;
    fetch)
        echo "$*" >> "$HOME/fetch"
        [[ "${FAIL:-}" != fetch ]] || exit 1
        exec "$REAL_GIT" fetch --no-tags origin HEAD ;;
    merge-base) [[ "${FAIL:-}" != divergent ]] || exit 1 ;;
    pull) echo "$*" >> "$HOME/pull" ;;
esac
exec "$REAL_GIT" "$@"
SH
chmod +x "$tmp/bin/git"
run() {
    "$@" > "$tmp/log" 2>&1 </dev/null || { cat "$tmp/log"; exit 1; }
}
reject() {
    if "$@" > "$tmp/log" 2>&1 </dev/null; then echo "Unexpected success: $*"; cat "$tmp/log"; exit 1; fi
}
opts=(--yes --lang es --no-deps --no-sddm --no-font --no-restart)
config="$XDG_CONFIG_HOME/quickshell"
hypr="$XDG_CONFIG_HOME/hypr/hyprland.lua"
host="$XDG_CONFIG_HOME/hypr/quickshell-host.lua"
data="$XDG_DATA_HOME/quickshell"
mkdir "$config"
echo personal > "$config/mine"
echo host > "$host"
ln -s missing "$hypr"
echo task > "$data/todos.json"
echo alarm > "$data/calendar_reminders.json"
echo custom > "$HOME/.zshrc"
mkdir -p "$XDG_CONFIG_HOME/yazi/theme.toml"
echo custom > "$XDG_CONFIG_HOME/yazi/theme.toml/mine"
echo 'touch "$HOME/unexpected"' > "$XDG_CACHE_HOME/quickshell_theme_colors"

run ./uninstall.sh --lang=es --yes
grep -q "Desinstalación terminada" "$tmp/log"
test -f "$config/mine"
reject ./update.sh --no-restart
reject ./install.sh --stable "${opts[@]}"
test -f "$config/mine"
run ./install.sh "${opts[@]}" --dotfiles
test "$(readlink "$config")" = "$PWD"
test "$(readlink "$hypr")" = "$PWD/hypr/hyprland.lua"
test -L "$HOME/.zshrc"
test -f "$XDG_CONFIG_HOME/yazi/theme.toml"
test ! -e "$HOME/unexpected"
manifest="$XDG_STATE_HOME/quickshell-dots/install.json"
mv "$manifest" "$tmp/records"
echo '{"bad":{}}' > "$manifest"
reject ./uninstall.sh --yes
reject ./install.sh "${opts[@]}" --copy --no-dotfiles --no-hypr
test -L "$config"
mv "$tmp/records" "$manifest"
run ./update.sh --dev --no-restart
grep -q -- '--ff-only' "$HOME/pull"
mv "$hypr" "$tmp/hypr-link"
run ./update.sh --dev --no-restart
test "$(readlink "$hypr")" = "$PWD/hypr/hyprland.lua"
export TAGS='v0.1.0-beta.1 nonsense v01.2.3'
reject ./update.sh --no-restart
reject ./update.sh --version v0.1.0 --no-restart
reject ./update.sh --version ../HEAD
test ! -e "$HOME/fetch"
export TAGS='v0.1.0-beta.1 v1.2.9 v1.10.2 v1.10.10 v2.0.0-rc.1 v9.0.0-beta.1 v99.01.0'
echo dirty >> README.md
reject ./update.sh --no-restart
grep -q 'Local changes' "$tmp/log"
git show HEAD:README.md > README.md
touch dirty
reject ./update.sh --no-restart
test -f dirty
test ! -e "$HOME/fetch"
mv dirty "$tmp/"
for failure in network fetch divergent; do
    FAIL=$failure reject ./update.sh --no-restart
    test "$(git branch --show-current)" != ""
done
HEAD_ID=0000000000000000000000000000000000000000 reject ./update.sh --no-restart
run ./install.sh --update --no-restart
grep -q 'refs/tags/v1.10.10$' "$HOME/fetch"
test -z "$(git branch --show-current)"
reject ./update.sh --dev --no-restart
run ./update.sh --version v0.1.0-beta.1 --no-restart
tail -1 "$HOME/fetch" | grep -q 'refs/tags/v0.1.0-beta.1$'
mkdir "$config.backup.999999"
echo unrelated > "$config.backup.999999/mine"
run ./uninstall.sh --yes
test "$(cat "$config/mine")" = personal
test "$(readlink "$hypr")" = missing
test "$(cat "$HOME/.zshrc")" = custom
test -f "$XDG_CONFIG_HOME/yazi/theme.toml/mine"
test -f "$config.backup.999999/mine"
run ./install.sh --version v0.1.0-beta.1 "${opts[@]}" --copy --hypr --no-dotfiles
test ! -L "$config"
test ! -L "$hypr"
cmp shell.qml "$config/shell.qml"
cmp scripts/persistent-list.sh "$config/scripts/persistent-list.sh"
diff -r assets/weather "$config/assets/weather"
echo extra > "$config/personal"
echo edit >> "$hypr"
run ./update.sh --no-restart
test ! -L "$config"
test ! -L "$hypr"
cmp hypr/hyprland.lua "$hypr"
cmp services/AlarmSchedule.js "$config/services/AlarmSchedule.js"
test ! -e "$config/personal"
grep -q extra "$config".backup.*/original/personal
run ./uninstall.sh --yes
test "$(cat "$config/mine")" = personal
grep -q edit "$hypr".backup.*/original
test "$(readlink "$hypr")" = missing
test "$(cat "$host")" = host
test "$(cat "$data/todos.json")" = task
test "$(cat "$data/calendar_reminders.json")" = alarm
run ./install.sh "${opts[@]}" --no-dotfiles --no-hypr
mv "$config" "$tmp/link"
ln -s "$tmp/unrelated" "$config"
reject ./update.sh --no-restart
run ./uninstall.sh --yes
test "$(readlink "$config")" = "$tmp/unrelated"
mv "$config" "$tmp/foreign"
mv "$tmp/link" "$config"
backup=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))[sys.argv[2]]["backup"])' "$XDG_STATE_HOME/quickshell-dots/install.json" "$config")
mv "$backup" "$tmp/saved"
reject ./uninstall.sh --yes
test -L "$config"
mv "$tmp/saved" "$backup"
run ./uninstall.sh --yes
test "$(cat "$config/mine")" = personal
test ! -e "$HOME/unexpected"
test -z "$(git tag)"
# Exercise the privileged backup logic on ordinary temporary files.
source scripts/system-backup.sh
run_root() { "$@"; }
echo original > "$tmp/example"
system_backup "$tmp/example"
system_backup "$tmp/example"
copies=("$tmp"/example.backup.*/original)
test "${#copies[@]}" = 2
cmp "$tmp/example" "${copies[0]}"
ln -s "$tmp/example" "$tmp/alias"
reject system_backup "$tmp/alias"
run scripts/sync-sddm-theme.sh --dest "$tmp/theme"
cmp sddm-theme-quickshell/theme.conf "$tmp/theme/theme.conf"

echo "Lifecycle tests passed"
