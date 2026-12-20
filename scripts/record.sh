#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════
#  Graba pantalla / ventana / región (siempre con audio de escritorio)
#
#  Uso:
#    record.sh portal            → selector flotante del portal: ventana
#                                  blanca para elegir pantalla completa,
#                                  una ventana o una pestaña del navegador
#                                  (gpu-screen-recorder -w portal)
#    record.sh screen            → el monitor activo completo (wf-recorder)
#    record.sh region            → selección con el ratón (slurp + wf-recorder)
#    record.sh window [TOKEN]    → la ventana activa, en segundo plano
#    record.sh winaddr 0x… [TOKEN] → ventana por dirección, aunque viva en
#                                  OTRO workspace. Se renderiza en un monitor
#                                  virtual HEADLESS y se graba ese monitor:
#                                  no cambia tu workspace, no enfoca ni mueve
#                                  la ventana. Al detener se elimina el
#                                  monitor virtual.
#    record.sh stop              → detiene la grabación activa y restaura
#    record.sh cleanup           → limpia restos de una sesión anterior
#
#  El audio del escritorio se incluye en todos los modos.
# ═══════════════════════════════════════════════════════════════
set -u

MODE="${1:-screen}"

# Registro para diagnosticar lanzamientos desde la UI (quickshell execDetached)
LOG="$HOME/.cache/qs-record.log"
{
    echo "──── $(date '+%F %T') ────"
    echo "modo=$MODE args=$* WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-unset} XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-unset}"
} >> "$LOG"
exec >> "$LOG" 2>&1

DIR="$(xdg-user-dir VIDEOS 2>/dev/null || echo "$HOME/Videos")"
mkdir -p "$DIR"
FILE="$DIR/Rec_$(date +%Y-%m-%d_%H-%M-%S).mp4"
WFR="${WFR:-$HOME/.nix-profile/bin/wf-recorder}"
[ -x "$WFR" ] || WFR="$(command -v wf-recorder)"
STATE="$HOME/.cache/qs-record-state"
READY="$HOME/.cache/qs-record-ready"
CANCEL="$HOME/.cache/qs-record-cancel"
MOVED="$HOME/.cache/qs-record-moved"
WATCH_PID="$HOME/.cache/qs-record-watch.pid"
REC_WS="qs_rec"   # (legado) workspace temporal del antiguo flujo headless

# ── Audio del escritorio ──────────────────────────────────────────
# wf-recorder --audio sin argumento graba el *micrófono* por defecto (sale
# en silencio). Para capturar lo que suena hay que usar el `.monitor` del
# altavoz por defecto. Se puede forzar con REC_AUDIO=<fuente>.
audio_args() {
    local src="${REC_AUDIO:-}"
    if [ -z "$src" ]; then
        src=$(pactl get-default-sink 2>/dev/null || true)
        [ -n "$src" ] && src="$src.monitor"
        if [ -z "$src" ] || ! pactl list short sources 2>/dev/null | grep -qF "$src"; then
            src=$(pactl list short sources 2>/dev/null | awk '$2 ~ /\.monitor$/ {print $2; exit}')
        fi
    fi
    if [ -n "$src" ]; then
        printf '%s' "--audio=$src"
    else
        printf '%s' "--audio"
    fi
}
AUDIO_ARGS="$(audio_args)"

# ── Frecuencia de captura y codificador ───────────────────────────
# Por defecto se graba a la frecuencia real del monitor (p. ej. 165 Hz) y se
# usa NVENC si hay una GPU NVIDIA, para que el encoder no pierda frames. Con
# una GPU sin NVENC se mantiene 60 fps y x264, que es lo que puede sostener la
# CPU. Se puede forzar con QS_RECORD_FPS=<n>.
monitor_refresh() {  # $1 = monitor (opcional)
    local json hz
    if [ -n "${1:-}" ]; then
        json="$(monitor_json "$1")"
    else
        json="$(hyprctl -j monitors 2>/dev/null)"
    fi
    hz=$(printf '%s' "$json" | grep -m1 -oP '"refreshRate": *\K[0-9.]+')
    printf '%s' "${hz%%.*}"
}

setup_record_format() {  # $1 = monitor (opcional), $2 = fps forzados (opcional)
    local hz="${QS_RECORD_FPS:-${2:-$(monitor_refresh "${1:-}")}}"
    hz="${hz%%.*}"
    case "$hz" in ''|*[!0-9]*) hz=60 ;; esac
    [ "$hz" -ge 30 ] || hz=60
    [ "$hz" -le 240 ] || hz=165

    REC_VENC_ARGS=()
    if [ -e /dev/nvidia0 ] && command -v ffmpeg >/dev/null 2>&1 \
       && ffmpeg -hide_banner -encoders 2>/dev/null | grep -q 'h264_nvenc'; then
        REC_VENC_ARGS=(-c h264_nvenc -p preset=p1 -p tune=ull -p b:v=40M)
    elif [ "$hz" -gt 60 ]; then
        # Sin encoder hardware, 165 fps en x264 acabaría perdiendo frames.
        hz=60
    fi
    REC_FPS="$hz"
}

# ── utilidades Hyprland (0.56+: dispatch/keyword migraron a Lua) ──
hl_dispatch() { hyprctl eval "hl.dispatch($1)" >/dev/null 2>&1; }

# Hyprland puede recentrar el puntero al retirar un monitor HEADLESS, aunque
# el cursor esté en un monitor real y no_warps esté activado. Solo restaurar
# si la propia eliminación cambió su posición.
remove_headless() {  # $1 = nombre del monitor virtual
    local before after x y
    before=$(hyprctl cursorpos 2>/dev/null)
    hyprctl output remove "$1" >/dev/null 2>&1 || return 1
    after=$(hyprctl cursorpos 2>/dev/null)
    if [ -n "$before" ] && [ -n "$after" ] && [ "$before" != "$after" ]; then
        x=${before%%,*}; y=${before#*,}
        x=${x//[[:space:]]/}; y=${y//[[:space:]]/}
        if [[ $x =~ ^-?[0-9]+$ && $y =~ ^-?[0-9]+$ ]]; then
            hl_dispatch "hl.dsp.cursor.move({ x = $x, y = $y })"
        fi
    fi
}

state_get() { grep -m1 "^$1=" "$STATE" 2>/dev/null | cut -d= -f2-; }

# Datos de un monitor desde `hyprctl -j monitors` (bloque JSON completo).
# Evita los grep -A<N> frágiles: activeWorkspace/height están a >10 líneas.
monitor_json() {  # $1 = nombre del monitor
    hyprctl -j monitors 2>/dev/null | awk -v want="$1" '
        { buf = buf $0 "\n" }
        /^\},\{$/ || /^\}\]$/ {
            if (buf ~ ("\"name\": \"" want "\"")) printf "%s", buf
            buf = ""
        }
        END { if (buf ~ ("\"name\": \"" want "\"")) printf "%s", buf }
    '
}

# Monitor activo (donde está el foco) — evita que wf-recorder pregunte
# interactivamente qué output grabar cuando existe algún monitor virtual.
active_monitor() {
    hyprctl -j activeworkspace 2>/dev/null | grep -m1 -oP '"monitor": *"\K[^"]*'
}

# Elimina monitores virtuales HEADLESS huérfanos de ejecuciones anteriores
# (p. ej. si el proceso murió sin pasar por stop). Solo si no hay una
# grabación en curso ni una sesión de estado activa. Antes de borrarlos,
# devuelve a tu workspace activo cualquier ventana varada en el workspace
# temporal qs_rec (si no, quedaría invisible e inaccesible).
cleanup_headless_orphans() {
    [ -f "$STATE" ] && return 0
    pgrep -x wf-recorder >/dev/null 2>&1 && return 0
    pgrep -f '[g]pu-screen-recorder' >/dev/null 2>&1 && return 0

    # Sesión que murió antes de limpiar: cortar su vigilante y devolver la
    # ventana movida al workspace original.
    if [ -f "$WATCH_PID" ]; then
        kill "$(cat "$WATCH_PID" 2>/dev/null)" 2>/dev/null
        rm -f "$WATCH_PID"
    fi
    restore_moved_window

    local aw
    aw=$(hyprctl -j activeworkspace 2>/dev/null | grep -m1 -oP '"name": *"\K[^"]*')
    [ -z "$aw" ] && aw=1
    hyprctl -j clients 2>/dev/null | awk -v want="$REC_WS" '
        { buf = buf $0 "\n" }
        /^\},\{$/ || /^\}\]$/ {
            if (buf ~ ("\"name\": \"" want "\"")) {
                if (match(buf, /"address": "0x[0-9a-f]+"/)) {
                    s = substr(buf, RSTART, RLENGTH)
                    gsub(/.*"address": "/, "", s); gsub(/".*/, "", s)
                    print s
                }
            }
            buf = ""
        }
        END {
            if (buf ~ ("\"name\": \"" want "\"")) {
                if (match(buf, /"address": "0x[0-9a-f]+"/)) {
                    s = substr(buf, RSTART, RLENGTH)
                    gsub(/.*"address": "/, "", s); gsub(/".*/, "", s)
                    print s
                }
            }
        }
    ' | while read -r a; do
        echo "rescatando ventana varada $a → ws $aw"
        hl_dispatch "hl.dsp.window.move({ workspace = $(ws_spec "$aw"), follow = false, window = \"address:$a\" })"
    done

    local h busy focused
    for h in $(hyprctl -j monitors 2>/dev/null | grep -oP '"name": *"\KHEADLESS-[0-9]+'); do
        # No tocar monitores virtuales que el usuario tenga en uso.
        busy=$(hyprctl -j workspaces 2>/dev/null | awk -v mon="\"monitor\": \"$h\"" '
            { buf = buf $0 "\n" }
            /^\},\{$/ || /^\}\]$/ {
                if (buf ~ mon && buf ~ /"windows": [1-9]/) print "yes"
                buf = ""
            }
            END { if (buf ~ mon && buf ~ /"windows": [1-9]/) print "yes" }
        ')
        [ "$busy" = "yes" ] && { echo "dejando $h (tiene ventanas)"; continue; }
        focused=$(hyprctl -j monitors 2>/dev/null | awk -v mon="\"name\": \"$h\"" '
            $0 ~ mon { f=1 }
            f && /"focused": true/ { print "yes"; exit }
        ')
        [ "$focused" = "yes" ] && continue
        remove_headless "$h"
    done
}

# Datos de una ventana desde `hyprctl -j clients` (JSON pretty):
#   $1 = dirección   →  imprime "ws_id|ws_name|at|size|fullscreen"
client_info() {
    local cj; cj=$(mktemp "${TMPDIR:-/tmp}/qs-clients.XXXXXX")
    hyprctl -j clients > "$cj" 2>/dev/null
    local blk
    blk=$(grep -A32 "\"address\": \"$1\"" "$cj" | head -40)
    rm -f "$cj"
    [ -z "$blk" ] && return 1
    local ws wname at size fullscreen
    ws=$(echo "$blk" | grep -m1 -oP '"id": *\K-?[0-9]+' || true)
    wname=$(echo "$blk" | sed -n '/"workspace": {/,/}/p' | grep -m1 -oP '"name": *"\K[^"]*' || true)
    at=$(echo "$blk" | grep -m1 -oP '"at": *\[\K-?[0-9]+, -?[0-9]+' || true)
    size=$(echo "$blk" | grep -m1 -oP '"size": *\[\K[0-9]+, [0-9]+' || true)
    fullscreen=$(echo "$blk" | grep -m1 -oP '"fullscreen": *\K[0-9]+' || true)
    echo "$ws|$wname|$at|$size|${fullscreen:-0}"
}

# Nombre del workspace activo de un monitor concreto.
headless_ws_of() {  # $1 = nombre del monitor
    monitor_json "$1" | awk '
        /"activeWorkspace"/ { a=1; next }
        a && /"name":/ {
            if (match($0, /"name": *"[^"]*"/)) {
                s = substr($0, RSTART, RLENGTH)
                sub(/.*"name": *"/, "", s); sub(/"$/, "", s)
                print s; exit
            }
        }'
}

# Workspaces que el usuario está viendo ahora (uno por monitor, más los
# especiales activos). Una ventana en cualquiera de ellos ya se renderiza.
visible_workspaces() {
    hyprctl -j monitors 2>/dev/null | awk '
        /"(activeWorkspace|specialWorkspace)": *\{/ { a=1; next }
        a && /"name":/ {
            if (match($0, /"name": *"[^"]*"/)) {
                s = substr($0, RSTART, RLENGTH)
                sub(/.*"name": *"/, "", s); sub(/"$/, "", s)
                if (s != "") print s
            }
            a=0
        }'
}

window_ws_name() {  # $1 = dirección
    client_info "$1" | cut -d'|' -f2
}

# ¿La ventana está en un workspace que se está renderizando?
window_visible() {  # $1 = dirección
    local wsn
    wsn=$(window_ws_name "$1")
    [ -z "$wsn" ] && return 0   # sin datos: no tocarla
    visible_workspaces | grep -qxF "$wsn"
}

# Monitor de un workspace (por id) desde `hyprctl -j workspaces`
ws_monitor() {
    hyprctl -j workspaces 2>/dev/null | grep -A4 -E "\"id\": *$1," | grep -m1 -oP '"monitor": *"\K[^"]*'
}

# Workspace activo de un monitor desde `hyprctl -j monitors`   $1 = monitor
active_ws_of() {
    hyprctl -j monitors 2>/dev/null | awk -v m="\"name\": \"$1\"" '
        $0 ~ m {f=1} f && /"activeWorkspace"/ {aw=1} aw && /"id"/ {gsub(/[^0-9]/,""); print; exit}'
}

# Literal Lua para un workspace: los numéricos SIN "name:" (con prefijo
# crearía un workspace con nombre de id negativo, distinto e invisible
# para el usuario, aunque el número sea el mismo).
ws_spec() {  # $1 = nombre del workspace
    case "$1" in
        ''|*[!0-9]*) printf '"name:%s"' "$1" ;;
        *)            printf '%s' "$1" ;;
    esac
}

# Crea un monitor virtual HEADLESS y devuelve su nombre por stdout.
# Se compara la lista de monitores antes/después para no asumir HEADLESS-1.
create_headless() {
    local before after new
    before=$(hyprctl -j monitors 2>/dev/null | grep -oP '"name": *"\K[^"]+' | sort)
    hyprctl output create headless >/dev/null 2>&1 || return 1
    for _ in $(seq 1 30); do
        after=$(hyprctl -j monitors 2>/dev/null | grep -oP '"name": *"\K[^"]+' | sort)
        new=$(comm -13 <(printf '%s\n' "$before") <(printf '%s\n' "$after") | grep -m1 '^HEADLESS' || true)
        if [ -n "$new" ]; then
            printf '%s' "$new"
            return 0
        fi
        sleep 0.1
    done
    return 1
}

# Configura el monitor virtual con el tamaño de la ventana. Lo coloca lejos
# del layout real para que el cursor no pueda entrar en él.
configure_headless() {  # $1 = output, $2 = ancho, $3 = alto
    local out="$1" w="$2" h="$3" maxw=3840 maxh=2160 cw ch
    (( w < 1 || h < 1 )) && return 1
    # Escalar manteniendo la proporción si la ventana es enorme.
    if (( w > maxw || h > maxh )); then
        if (( w * maxh > h * maxw )); then
            h=$(( h * maxw / w )); w=$maxw
        else
            w=$(( w * maxh / h )); h=$maxh
        fi
    fi
    # H.264 necesita dimensiones pares.
    w=$(( w - (w % 2) )); h=$(( h - (h % 2) ))
    (( w < 320 )) && w=320
    (( h < 240 )) && h=240

    hyprctl eval "hl.monitor({ output = \"$out\", mode = \"${w}x${h}@60\", position = \"10000x10000\", scale = 1 })" >/dev/null 2>&1 || return 1
    for _ in $(seq 1 30); do
        cw=$(monitor_json "$out" | grep -m1 -oP '"width": *\K[0-9]+')
        ch=$(monitor_json "$out" | grep -m1 -oP '"height": *\K[0-9]+')
        [ "$cw" = "$w" ] && [ "$ch" = "$h" ] && return 0
        sleep 0.1
    done
    return 1
}

move_window_to_ws() {  # $1 = dirección, $2 = nombre de workspace
    hl_dispatch "hl.dsp.window.move({ workspace = $(ws_spec "$2"), follow = false, window = \"address:$1\" })"
}

# Lleva la ventana al workspace del monitor virtual y la pone en fullscreen
# para que ocupe exactamente el tamaño grabado. Así el compositor y la app la
# siguen considerando visible y no reducen la calidad de render.
move_window_to_headless() {  # $1 = addr, $2 = ws headless, $3 = fullscreen previo, $4 = ws original
    local current_fs
    current_fs=$(client_info "$1" | cut -d'|' -f5)
    [ -n "$current_fs" ] || return 1
    # Marcar ANTES de mover: si el proceso muere a mitad, la restauración
    # (o la limpieza de huérfanos) sabrá cómo devolverla.
    printf 'win=%s\nws=%s\norigfs=%s\n' "$1" "$4" "$current_fs" > "$MOVED"
    move_window_to_ws "$1" "$2"
    if [ "$current_fs" = "0" ]; then
        hl_dispatch "hl.dsp.window.fullscreen({ window = \"address:$1\" })"
    fi
}

# Devuelve la ventana que se movió al monitor virtual y deshace el fullscreen
# que se le puso para que llenara ese monitor. Lee el marcador MOVED.
restore_moved_window() {
    [ -f "$MOVED" ] || return 0
    local mwin mws mfs curfs
    mwin=$(state_get win)
    mws=$(state_get ws)
    # El estado puede haber cambiado después de iniciar la grabación.
    mfs=$(grep -m1 '^origfs=' "$MOVED" 2>/dev/null | cut -d= -f2-)
    # El marcador puede vivir sin STATE (sesión interrumpida).
    [ -z "$mwin" ] && mwin=$(grep -m1 '^win=' "$MOVED" 2>/dev/null | cut -d= -f2-)
    [ -z "$mws" ] && mws=$(grep -m1 '^ws=' "$MOVED" 2>/dev/null | cut -d= -f2-)
    [ -z "$mfs" ] && mfs=$(grep -m1 '^origfs=' "$MOVED" 2>/dev/null | cut -d= -f2-)
    if [ -n "$mwin" ] && [ -n "$mws" ]; then
        echo "restaurando ventana $mwin → ws $mws"
        move_window_to_ws "$mwin" "$mws"
        # Si no estaba en fullscreen antes, quitarlo ahora que ya volvió:
        # Hyprland restaura así su geometría y estado originales.
        curfs=$(client_info "$mwin" | cut -d'|' -f5)
        if [ "$mfs" = "0" ] && [ -n "$curfs" ] && [ "$curfs" != "0" ]; then
            hl_dispatch "hl.dsp.window.fullscreen({ window = \"address:$mwin\" })"
        fi
    fi
    rm -f "$MOVED"
}

# Devuelve la sesión a como estaba: en el flujo nuevo (región de ventana)
# vuelve a tu workspace anterior; en el antiguo headless, devuelve la ventana
# y elimina el monitor virtual.
cleanup_state() {
    [ -f "$STATE" ] || return 0
    local mode
    mode=$(state_get mode)

    if [ "$mode" = "window" ]; then
        local hn
        hn=$(state_get headless)
        restore_moved_window
        [ -n "$hn" ] && remove_headless "$hn"
        rm -f "$STATE" "$READY"
        return 0
    fi

    if [ "$mode" = "regionwin" ]; then
        local cur ws prevws prevwin
        ws=$(state_get ws)
        prevws=$(state_get prevws)
        prevwin=$(state_get prevwin)
        cur=$(hyprctl -j activeworkspace 2>/dev/null | grep -m1 -oP '"name": *"\K[^"]*')
        # Solo si el usuario sigue en el workspace que abrimos para grabar
        if [ -n "$prevws" ] && [ "$prevws" != "$ws" ] && [ "$cur" = "$ws" ]; then
            hl_dispatch "hl.dsp.focus({ workspace = $(ws_spec "$prevws") })"
            if [ -n "$prevwin" ] && hyprctl -j clients 2>/dev/null | grep -q "\"address\": \"$prevwin\""; then
                hl_dispatch "hl.dsp.focus({ window = \"address:$prevwin\" })"
            fi
        fi
        rm -f "$STATE"
        return 0
    fi

    # Legado: sesiones del antiguo flujo headless
    local win ws hn
    win=$(state_get win)
    ws=$(state_get ws)
    hn=$(state_get headless)
    if [ -n "$win" ] && [ -n "$ws" ]; then
        move_window_to_ws "$win" "$ws"
    fi
    [ -n "$hn" ] && remove_headless "$hn"
    rm -f "$STATE"
}

# Recorta una región en coordenadas globales al área del monitor indicado.
# Imprime "x,y WxH" relativo al output; falla si no queda nada útil.
clamp_region() {  # $1 = x, $2 = y, $3 = w, $4 = h, $5 = monitor
    local ax=$1 ay=$2 w=$3 h=$4 mon=$5 mx my mw mh
    mx=$(monitor_json "$mon" | grep -m1 -oP '"x": *\K-?[0-9]+')
    my=$(monitor_json "$mon" | grep -m1 -oP '"y": *\K-?[0-9]+')
    mw=$(monitor_json "$mon" | grep -m1 -oP '"width": *\K[0-9]+')
    mh=$(monitor_json "$mon" | grep -m1 -oP '"height": *\K[0-9]+')
    : "${mx:=0}" "${my:=0}" "${mw:=1920}" "${mh:=1080}"
    local rx=$((ax - mx)) ry=$((ay - my))
    (( rx < 0 )) && { w=$((w + rx)); rx=0; }
    (( ry < 0 )) && { h=$((h + ry)); ry=0; }
    (( rx + w > mw )) && w=$((mw - rx))
    (( ry + h > mh )) && h=$((mh - ry))
    (( w < 16 || h < 16 )) && return 1
    printf '%s,%s %sx%s' "$rx" "$ry" "$w" "$h"
}

stop() {
    # Cortar primero el vigilante de visibilidad: si sigue vivo mientras se
    # restaura la ventana, podría volver a moverla a un monitor ya eliminado.
    if [ -f "$WATCH_PID" ]; then
        kill "$(cat "$WATCH_PID" 2>/dev/null)" 2>/dev/null
        rm -f "$WATCH_PID"
    fi
    # Leer el estado ANTES de limpiarlo
    local file=""
    if [ -f "$STATE" ]; then
        file=$(state_get file)
    fi
    # Detiene wf-recorder (pantalla/región/ventana) y gpu-screen-recorder (portal)
    pkill -INT -x wf-recorder 2>/dev/null
    pkill -INT -f 'gpu-screen-recorder' 2>/dev/null
    # Espera a que el grabador finalice el archivo (hasta 4s)
    for _ in $(seq 1 20); do
        { pgrep -x wf-recorder >/dev/null 2>&1 || pgrep -f 'gpu-screen-recorder' >/dev/null 2>&1; } || break
        sleep 0.2
    done
    # Si sigue vivo, cierre forzado
    pkill -KILL -x wf-recorder 2>/dev/null
    pkill -KILL -f 'gpu-screen-recorder' 2>/dev/null
    sleep 0.3
    # Volver al workspace anterior (modos antiguos) y limpiar restos
    cleanup_state
    cleanup_headless_orphans
    rm -f "$READY"
    local F=""
    if [ -n "$file" ] && [ -f "$file" ]; then
        F="$file"
    else
        F="$(ls -t "$DIR"/Rec_*.mp4 2>/dev/null | head -n1)"
    fi
    # Sin aviso de éxito: el punto rojo de la barra ya indica el fin de la
    # grabación. Solo se notifica si algo salió mal.
    if [ -n "$F" ] && [ ! -f "$F" ]; then
        notify-send "Grabación" "No se encontró el archivo de salida"
    fi
}

# Grabación de una región/ventana VISIBLE: geometría directa del monitor real
record_geom() {  # $1 = "x,y WxH"
    setup_record_format "$(active_monitor)"
    "$WFR" -g "$1" -r "$REC_FPS" "${REC_VENC_ARGS[@]}" \
        $AUDIO_ARGS --pixel-format yuv420p -f "$FILE" &
    wait "$!" 2>/dev/null
}

# Graba una ventana por dirección. Quickshell pinta la ventana (protocolo
# hyprland-toplevel-export) en un monitor virtual HEADLESS; wf-recorder graba
# ese monitor. Si la ventana queda oculta (otro workspace), se traslada al
# workspace del monitor virtual en fullscreen para que siga renderizándose a
# plena calidad; al terminar se devuelve a su workspace y geometría originales.
window_headless() {  # $1 = dirección de la ventana, $2 = token de sesión (opcional)
    local addr="$1" token="${2:-}"
    [ -z "$addr" ] && { notify-send "Grabar ventana" "Falta la dirección de la ventana"; return 1; }
    # Si se pulsó Detener para ESTA sesión antes de que arrancara el proceso,
    # no empezar. Un marcador de una sesión anterior (otro token) se ignora.
    if [ -f "$CANCEL" ]; then
        if [ -n "$token" ] && [ "$(cat "$CANCEL" 2>/dev/null)" = "$token" ]; then
            echo "cancelado antes de empezar"
            rm -f "$CANCEL"
            return 0
        fi
        rm -f "$CANCEL"
    fi
    cleanup_headless_orphans
    rm -f "$READY"

    local info ws wname at size origfs
    info=$(client_info "$addr") || { notify-send "Grabar ventana" "No se encontró la ventana (¿se cerró?)"; return 1; }
    ws="${info%%|*}"; info="${info#*|}"
    wname="${info%%|*}"; info="${info#*|}"
    at="${info%%|*}"; info="${info#*|}"
    size="${info%%|*}"; info="${info#*|}"
    origfs="${info%%|*}"
    [ -z "$origfs" ] && origfs=0
    local w h
    w=${size%%,*}; h=${size##*, }
    if [ -z "$w" ] || [ -z "$h" ] || [ "$w" -le 0 ] || [ "$h" -le 0 ]; then
        notify-send "Grabar ventana" "No se pudo medir la ventana (mira ~/.cache/qs-record.log)"
        return 1
    fi

    local hn
    hn=$(create_headless) || { notify-send "Grabar ventana" "No se pudo crear el monitor virtual"; return 1; }
    if ! configure_headless "$hn" "$w" "$h"; then
        remove_headless "$hn"
        notify-send "Grabar ventana" "No se pudo configurar el monitor virtual"
        return 1
    fi

    # Workspace que Hyprland creó en el monitor virtual. La ventana se moverá
    # allí si está oculta, para que siga renderizándose a plena calidad.
    local hws="" _
    for _ in $(seq 1 30); do
        hws=$(headless_ws_of "$hn")
        [ -n "$hws" ] && break
        sleep 0.1
    done

    # El estado se escribe ANTES de esperar al primer frame: Quickshell lo lee,
    # crea la superficie de captura en $hn y escribe $READY cuando ya pinta.
    # Escritura atómica: si FileView leyera el archivo a medio escribir, vería
    # un estado incompleto y no reaccionaría.
    local state_tmp="$STATE.tmp.$$"
    cat > "$state_tmp" <<EOF
mode=window
win=$addr
ws=$wname
headless=$hn
headless_ws=$hws
origfs=$origfs
size=${w}x${h}
file=$FILE
EOF
    mv -f "$state_tmp" "$STATE"

    # Si la ventana ya está oculta al empezar, no esperar al primer cambio:
    # moverla ya al monitor virtual evita grabar el primer tramo degradado.
    if [ -n "$hws" ] && ! window_visible "$addr"; then
        echo "ventana oculta: moviéndola al monitor virtual $hn ($hws)"
        move_window_to_headless "$addr" "$hws" "$origfs" "$wname"
    fi

    echo "grabando ventana $addr (ws $wname) en $hn ${w}x${h} (offscreen)"
    echo "audio: $AUDIO_ARGS"
    local ready=0
    for _ in $(seq 1 90); do
        if [ -f "$READY" ]; then ready=1; break; fi
        # El usuario pulsó Detener antes de que llegara el primer frame
        if { [ -n "$token" ] && [ -f "$CANCEL" ] && [ "$(cat "$CANCEL" 2>/dev/null)" = "$token" ]; } || [ ! -f "$STATE" ]; then
            echo "cancelado antes del primer frame"
            cleanup_state
            rm -f "$CANCEL"
            return 0
        fi
        sleep 0.2
    done
    if [ "$ready" != "1" ]; then
        echo "timeout esperando el primer frame de Quickshell"
        cleanup_state
        notify-send "Grabar ventana" "No se pudo iniciar la captura (mira ~/.cache/qs-record.log)"
        return 1
    fi
    [ -f "$STATE" ] || return 0

    # El monitor virtual HEADLESS se crea a 60 Hz: grabarlo a más fps solo
    # duplicaría frames, así que este modo se queda en 60.
    setup_record_format "" 60
    "$WFR" -o "$hn" -r "$REC_FPS" "${REC_VENC_ARGS[@]}" \
        $AUDIO_ARGS --pixel-format yuv420p -f "$FILE" &
    local pid=$!

    # Mientras el workspace original está oculto, mantener la ventana en el
    # monitor virtual. Al volver a ese workspace, devolverla inmediatamente
    # para que siga siendo visible e interactiva durante la grabación.
    (
        hidden_since=0
        while kill -0 "$pid" 2>/dev/null; do
            if [ -f "$MOVED" ] && visible_workspaces | grep -qxF "$wname"; then
                restore_moved_window
                hidden_since=0
            elif [ ! -f "$MOVED" ] && [ -n "$hws" ] && ! window_visible "$addr"; then
                # Evitar mover la ventana mientras se recorren workspaces
                # rápidamente o todavía termina la animación de cambio.
                hidden_since=$((hidden_since + 1))
                if [ "$hidden_since" -ge 4 ]; then
                    echo "ventana oculta durante la grabación: moviéndola a $hws"
                    move_window_to_headless "$addr" "$hws" "$origfs" "$wname"
                    hidden_since=0
                fi
            else
                hidden_since=0
            fi
            sleep 0.25
        done
    ) &
    local watcher=$!
    printf '%s' "$watcher" > "$WATCH_PID"

    sleep 1
    if ! kill -0 "$pid" 2>/dev/null; then
        cleanup_state
        notify-send "Grabar ventana" "wf-recorder no pudo iniciar (mira ~/.cache/qs-record.log)"
        return 1
    fi
    # Sin aviso de inicio: el punto rojo parpadeante de la barra ya lo indica.
    wait "$pid" 2>/dev/null
    kill "$watcher" 2>/dev/null
    wait "$watcher" 2>/dev/null
    rm -f "$WATCH_PID"
    # Si terminó por sí solo (no vía stop), limpiar y avisar solo si falló
    if [ -f "$STATE" ]; then
        local f; f=$(state_get file)
        cleanup_state
        [ -n "$f" ] && [ ! -f "$f" ] && notify-send "Grabación" "El archivo de salida no se creó"
    fi
    return 0
}

case "$MODE" in
    stop)
        stop
        ;;
    portal)
        # Selector flotante del portal: pantalla completa, ventana o pestaña.
        # Sin restauración de sesión para que el selector aparezca siempre.
        GSR="$(command -v gpu-screen-recorder)"
        if [ -z "$GSR" ]; then
            notify-send "Grabar" "gpu-screen-recorder no está instalado"
            exit 0
        fi
        setup_record_format "$(active_monitor)"
        "$GSR" -w portal -f "$REC_FPS" -k h264 -q very_high \
            -a default_output -o "$FILE" -restore-portal-session no &
        PID=$!
        wait "$PID"
        if [ -f "$FILE" ]; then
            : # el cierre normal o stop() ya limpiaron
        elif tail -n 15 "$LOG" | grep -q "canceled by the user"; then
            : # cancelado por el usuario: sin notificación, no aporta nada
        else
            notify-send "Grabar" "El portal no pudo capturar (mira ~/.cache/qs-record.log)"
        fi
        ;;
    screen)
        sleep 0.3
        OUT="$(active_monitor)"
        setup_record_format "$OUT"
        if [ -n "$OUT" ]; then
            "$WFR" -o "$OUT" -r "$REC_FPS" "${REC_VENC_ARGS[@]}" \
                $AUDIO_ARGS --pixel-format yuv420p -f "$FILE" &
        else
            "$WFR" -r "$REC_FPS" "${REC_VENC_ARGS[@]}" \
                $AUDIO_ARGS --pixel-format yuv420p -f "$FILE" &
        fi
        PID=$!
        # Sin aviso de inicio: el punto rojo parpadeante de la barra ya lo indica.
        wait "$PID"
        ;;
    region)
        GEOM="$(slurp)" || exit 0
        sleep 0.3
        record_geom "$GEOM"
        ;;
    window)
        # Ventana activa, en segundo plano (monitor virtual)
        ADDR=$(hyprctl -j activewindow 2>/dev/null | grep -m1 -oP '"address": "\K0x[0-9a-f]+')
        [ -z "$ADDR" ] && { notify-send "Grabar ventana" "No hay una ventana activa"; exit 0; }
        window_headless "$ADDR" "${2:-}"
        ;;
    winaddr)
        ADDR="${2:-}"
        [ -z "$ADDR" ] && { notify-send "Grabar" "Falta la dirección de la ventana"; exit 0; }
        window_headless "$ADDR" "${3:-}"
        ;;
    cleanup)
        # Restos de una sesión anterior (p. ej. Quickshell reiniciado)
        if [ -f "$STATE" ] && [ "$(state_get mode)" = "window" ]; then
            stop
        else
            cleanup_state
            cleanup_headless_orphans
            rm -f "$READY"
        fi
        rm -f "$CANCEL"
        ;;
    *)
        echo "uso: record.sh [portal|screen|region|window|winaddr ADDR|stop|cleanup]" >&2
        exit 1
        ;;
esac
