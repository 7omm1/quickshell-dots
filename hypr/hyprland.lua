-- ==========================================================
-- Quickshell Dots - configuración de Hyprland
-- Requiere Hyprland 0.53+ con configuración en Lua (API `hl`).
-- Lo específico de cada máquina (monitores, GPU, layout de teclado,
-- cursor...) vive en ~/.config/hypr/quickshell-host.lua, que se crea
-- desde hypr/quickshell-host.example.lua pero no se versiona.
-- ==========================================================

-- ==========================================================
-- Variables Locales
-- ==========================================================
local terminal = [[sh -c 'helper="$HOME/.config/quickshell/scripts/settings-desktop.py"; if [ -f "$helper" ]; then exec python3 "$helper" terminal "$@"; elif [ "$#" -gt 0 ]; then exec kitty -e "$@"; else exec kitty; fi' terminal]]
local fileManager = [[sh -c 'if command -v yazi >/dev/null; then exec kitty -e yazi; else exec xdg-open "$HOME"; fi']]
-- Wofi con el plugin de selección por ratón; si no está instalado,
-- cae al lanzador propio del shell. La hoja de estilos la genera
-- scripts/sync-theme-external.sh con la paleta activa del shell; si aún
-- no existe, se usa la de reserva incluida en el repo.
local menu = [[sh -c 'style="$HOME/.cache/quickshell_wofi.css"; [ -f "$style" ] || style="$HOME/.config/wofi/style.css"; if [ -x "$HOME/.config/wofi/wofi-hover" ]; then exec "$HOME/.config/wofi/wofi-hover" --show drun --conf "$HOME/.config/wofi/config" --style "$style"; else exec qs ipc call shell toggleLauncher; fi']]

-- ==========================================================
-- Monitores
-- ==========================================================
-- Hyprland auto-detecta las pantallas y usa su modo preferido.
-- Para fijar resolución/posición/escala o añadir monitores, usa
-- `hl.monitor` en ~/.config/hypr/quickshell-host.lua.

-- ==========================================================
-- Entorno
-- ==========================================================
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("QT_QPA_PLATFORMTHEME", "qt5ct")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("GDK_FONT", "JetBrainsMono Nerd Font")
hl.env("QT_FONT", "JetBrainsMono Nerd Font")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

-- ==========================================================
-- Apariencia, input, animaciones y layout
-- ==========================================================
hl.config({
	general = {
		gaps_in = 6,
		gaps_out = 12,
		border_size = 2,

		-- Gradientes en formato Lua. Se sobreescriben en caliente desde
		-- services/Theme.qml (scripts/sync-theme-external.sh) con los
		-- colores del selector de temas del shell. Estos son los valores
		-- de la paleta por defecto (forest-vermilion) al arrancar.
		["col.active_border"] = { colors = { "rgba(ee4129ff)", "rgba(ee8971ff)" }, angle = 45 },
		["col.inactive_border"] = { colors = { "rgba(496753aa)" } },

		resize_on_border = true,
		allow_tearing = false,
		layout = "dwindle",
	},

	decoration = {
		rounding = 14,
		active_opacity = 1.0,
		inactive_opacity = 0.90,
		fullscreen_opacity = 1.0,

		blur = {
			enabled = true,
			size = 8,
			passes = 2,
			new_optimizations = true,
			ignore_opacity = true,
			xray = false,
			special = true,
			popups = true,
			popups_ignorealpha = 0.2,
		},

		shadow = {
			enabled = true,
			range = 24,
			render_power = 3,
			color = "rgba(00000066)",
			color_inactive = "rgba(00000033)",
		},
	},

	-- Mantener el puntero en su lugar al enfocar una ventana desde la barra.
	cursor = {
		no_warps = true,
	},

	input = {
		follow_mouse = 1,
		mouse_refocus = false,

		touchpad = {
			natural_scroll = true,
			tap_to_click = true,
			drag_lock = true,
		},

		sensitivity = 0,
		accel_profile = "flat",
	},

	animations = {
		enabled = true,

		bezier = {
			"easeOutExpo,    0.16,  1,     0.3,   1",
			"easeOutQuart,   0.25,  1,     0.5,   1",
			"easeInOutCubic, 0.65,  0,     0.35,  1",
			"spring,         0.155, 1.105, 0.295, 1.12",
			"linear,         0,     0,     1,     1",
		},

		animation = {
			"windows,          1, 4,  spring,         popin 75%",
			"windowsIn,        1, 4,  easeOutExpo,    popin 75%",
			"windowsOut,       1, 3,  easeInOutCubic, popin 85%",
			"windowsMove,      1, 3,  easeOutQuart,   slide",
			"border,           1, 8,  linear",
			"borderangle,      1, 60, linear,         loop",
			"fade,             1, 4,  easeOutExpo",
			"fadeIn,           1, 4,  easeOutExpo",
			"fadeOut,          1, 3,  easeInOutCubic",
			"workspaces,       1, 4,  easeOutQuart,   slidefade 25%",
			"specialWorkspace, 1, 4,  easeOutExpo,    slidevert",
			"layers,           1, 3,  easeOutExpo,    slide",
			"layersIn,         1, 2.2, spring,        slide",
			"layersOut,        1, 1.6, easeOutQuart,  slide",
		},
	},

	dwindle = {
		preserve_split = true,
		force_split = 1,
		smart_split = false,
		smart_resizing = true,
	},

	misc = {
		-- Compone el escritorio desenfocado detrás de la superficie de bloqueo.
		session_lock_xray = true,
		session_lock_blur = true,
		force_default_wallpaper = 0,
		disable_hyprland_logo = true,
		focus_on_activate = true,
		vrr = 1,
		mouse_move_enables_dpms = true,
		key_press_enables_dpms = true,
	},
})

-- ==========================================================
-- Autostart
-- ==========================================================
hl.on("hyprland.start", function()
	-- El shell (barra, paneles, bloqueo, notificaciones...)
	hl.exec_cmd("qs")
	-- Lanza las entradas XDG también en sesiones Hyprland sin UWSM.
	hl.exec_cmd([[sh -c 'systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_TYPE && systemctl --user start xdg-desktop-autostart.target']])

	-- Aplica los bordes del último tema guardado y genera el CSS de Wofi
	-- (el shell volverá a sincronizarlo cuando cargue su paleta).
	hl.exec_cmd([[sh -c '"$HOME/.config/quickshell/scripts/sync-theme-external.sh" >/dev/null 2>&1 || true']])
	-- Daemon de wallpapers: awww (fork de swww) o swww.
	hl.exec_cmd([[sh -c 'command -v awww-daemon >/dev/null && exec awww-daemon; command -v swww-daemon >/dev/null && exec swww-daemon']])
	-- XEmbed para iconos de bandeja de apps X11 (opcional)
	hl.exec_cmd([[sh -c 'command -v snixembed >/dev/null && exec snixembed --fork']])
	-- Bloqueo por inactividad (opcional; el shell también trae su lock)
	hl.exec_cmd([[sh -c 'command -v hypridle >/dev/null && exec hypridle']])
	hl.exec_cmd("pactl set-sink-mute @DEFAULT_SINK@ 0")
end)

-- ==========================================================
-- Atajos de teclado
-- ==========================================================
-- Básicos
hl.bind("SUPER + RETURN", hl.dsp.exec_cmd("kitty --single-instance"))
hl.bind("SUPER + C", hl.dsp.window.close())
hl.bind("SUPER + E", hl.dsp.exec_cmd(fileManager))
-- Quickshell solicita el bloqueo de sesión Wayland al compositor.
-- SUPER + ALT + L y `qs ipc call shell lock` también lo activan.
hl.bind("SUPER + M", hl.dsp.exec_cmd("qs ipc call shell lock"))
hl.bind("SUPER + ALT + L", hl.dsp.exec_cmd("qs ipc call shell lock"))
hl.bind("SUPER + N", hl.dsp.exec_cmd(terminal .. " nvim"))
hl.bind("SUPER + SHIFT + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind("SUPER + SPACE", hl.dsp.exec_cmd(menu))
hl.bind("SUPER + F", hl.dsp.window.fullscreen())
hl.bind("SUPER + P", hl.dsp.window.pin())

-- Paneles del shell
hl.bind("SUPER + A", hl.dsp.exec_cmd("qs ipc call shell toggleLeft"))
hl.bind("SUPER + D", hl.dsp.exec_cmd("qs ipc call shell toggleRight"))
hl.bind("SUPER + W", hl.dsp.exec_cmd("qs ipc call shell openWallpapers"))
hl.bind("SUPER + X", hl.dsp.exec_cmd("qs ipc call shell toggleCalendar"))
hl.bind("SUPER + V", hl.dsp.window.float({ action = "toggle" }))

-- Capturas
hl.bind("SUPER + S", hl.dsp.exec_cmd([[sh -c 'grim -g "$(slurp)" - | swappy -f -']]))
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd([[sh -c 'grim - | swappy -f -']]))

-- Foco
hl.bind("SUPER + H", hl.dsp.focus({ direction = "l" }))
hl.bind("SUPER + L", hl.dsp.focus({ direction = "r" }))
hl.bind("SUPER + K", hl.dsp.focus({ direction = "u" }))
hl.bind("SUPER + J", hl.dsp.focus({ direction = "d" }))

-- Intercambiar ventanas
hl.bind("SUPER + CTRL + H", hl.dsp.window.swap({ direction = "l" }))
hl.bind("SUPER + CTRL + L", hl.dsp.window.swap({ direction = "r" }))
hl.bind("SUPER + CTRL + K", hl.dsp.window.swap({ direction = "u" }))
hl.bind("SUPER + CTRL + J", hl.dsp.window.swap({ direction = "d" }))

-- Workspaces
hl.bind("SUPER + 1", hl.dsp.focus({ workspace = "1" }))
hl.bind("SUPER + 2", hl.dsp.focus({ workspace = "2" }))
hl.bind("SUPER + 3", hl.dsp.focus({ workspace = "3" }))
hl.bind("SUPER + 4", hl.dsp.focus({ workspace = "4" }))
hl.bind("SUPER + 5", hl.dsp.focus({ workspace = "5" }))

hl.bind("SUPER + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind("SUPER + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Mover ventana a workspace
hl.bind("SUPER + SHIFT + 1", hl.dsp.window.move({ workspace = "1" }))
hl.bind("SUPER + SHIFT + 2", hl.dsp.window.move({ workspace = "2" }))
hl.bind("SUPER + SHIFT + 3", hl.dsp.window.move({ workspace = "3" }))
hl.bind("SUPER + SHIFT + 4", hl.dsp.window.move({ workspace = "4" }))
hl.bind("SUPER + SHIFT + 5", hl.dsp.window.move({ workspace = "5" }))

-- Luz nocturna (hyprsunset)
hl.bind("SUPER + F9", hl.dsp.exec_cmd("pkill hyprsunset || hyprsunset -t 4500"))

-- Redimensionar con teclado (repeating = repetir al mantener)
hl.bind("SUPER + SHIFT + H", hl.dsp.window.resize({ x = -20, y = 0, relative = true }), { repeating = true })
hl.bind("SUPER + SHIFT + L", hl.dsp.window.resize({ x = 20, y = 0, relative = true }), { repeating = true })
hl.bind("SUPER + SHIFT + K", hl.dsp.window.resize({ x = 0, y = -20, relative = true }), { repeating = true })
hl.bind("SUPER + SHIFT + J", hl.dsp.window.resize({ x = 0, y = 20, relative = true }), { repeating = true })

-- Ratón: arrastrar y redimensionar
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- ==========================================================
-- Reglas de ventanas
-- ==========================================================
hl.window_rule({ match = { class = "^(ags)$" }, opacity = "0.7" })
hl.window_rule({ match = { class = "^(zathura)$" }, opacity = "0.7" })
hl.window_rule({ match = { class = "^(mpvpaper)$" }, no_blur = true, no_shadow = true, pin = true })
hl.window_rule({ match = { class = "^(Spotify)$" }, workspace = "2" })
hl.window_rule({ match = { class = "^(steam)$" }, workspace = "3" })

hl.window_rule({ match = { class = "^(pavucontrol)$" }, float = true, size = { 700, 450 }, center = true })
hl.window_rule({ match = { class = "^(nm-connection-editor)$" }, float = true, center = true })

hl.window_rule({
	name = "suppress-maximize-events",
	match = { class = ".*" },
	suppress_event = "maximize",
})

hl.window_rule({
	name = "fix-xwayland-drags",
	match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
	no_focus = true,
})

-- ==========================================================
-- Reglas de capas (namespaces usados por el shell)
-- Deben coincidir con WlrLayershell.namespace en el QML.
-- xray: el blur toma solo el wallpaper, evitando bandas entre
-- barra y desplegables.
-- ignore_alpha = 0.8: los fondos de Quickshell usan alpha 0.86.
-- Con un umbral bajo, los píxeles antialiasados de las esquinas
-- redondeadas (alpha parcial) dejaban ver el blur como un halo
-- claro. Al subir el umbral, solo se difumina el interior opaco
-- y el borde queda limpio sin perder el efecto cristal.
-- ==========================================================
-- Estos paneles ya animan su contenido en QML. Evitar una segunda animación
-- del compositor, también en las superficies transparentes de clic exterior.
for _, namespace in ipairs({
	"qs-panel-catcher", "qs-tray-catcher", "qs-leftsidebar", "qs-rightsidebar",
	"qs-calendar", "qs-battery-panel", "qs-alert-panel", "qs-wifi-panel",
	"qs-bluetooth-panel", "qs-volume-panel", "qs-clipboard", "qs-launcher",
}) do
	hl.layer_rule({ match = { namespace = "^" .. namespace .. "$" }, no_anim = true })
end

hl.layer_rule({ match = { namespace = "qs-bar" }, blur = true, ignore_alpha = 0.8, xray = true })
hl.layer_rule({ match = { namespace = "qs-leftsidebar" }, blur = true, ignore_alpha = 0.8, xray = true })
hl.layer_rule({ match = { namespace = "qs-rightsidebar" }, blur = true, ignore_alpha = 0.8, xray = true })
hl.layer_rule({ match = { namespace = "qs-calendar" }, blur = true, ignore_alpha = 0.8, xray = true })
hl.layer_rule({ match = { namespace = "qs-battery-panel" }, blur = true, ignore_alpha = 0.8, xray = true })
hl.layer_rule({ match = { namespace = "qs-alert-panel" }, blur = true, ignore_alpha = 0.8, xray = true })
hl.layer_rule({ match = { namespace = "qs-wifi-panel" }, blur = true, ignore_alpha = 0.8, xray = true })
hl.layer_rule({ match = { namespace = "qs-bluetooth-panel" }, blur = true, ignore_alpha = 0.8, xray = true })
hl.layer_rule({ match = { namespace = "qs-volume-panel" }, blur = true, ignore_alpha = 0.8, xray = true })
hl.layer_rule({ match = { namespace = "qs-clipboard" }, blur = true, ignore_alpha = 0.8, xray = true })
hl.layer_rule({ match = { namespace = "qs-wallpapers" }, blur = true, ignore_alpha = 0.8 })
hl.layer_rule({ match = { namespace = "qs-osd" }, blur = true, ignore_alpha = 0.8 })
hl.layer_rule({ match = { namespace = "qs-launcher" }, blur = true, ignore_alpha = 0.8 })
hl.layer_rule({ match = { namespace = "qs-notifications" }, blur = true, ignore_alpha = 0.8 })

-- Wofi (lanzador). El fondo de la ventana es transparente y el panel usa
-- alpha ~0.38, así que el blur deja ver lo que hay detrás (ventanas incluidas).
-- xray = false difumina todo lo que queda debajo, no solo el wallpaper;
-- ignore_alpha bajo evita difuminar el hueco transparente de las esquinas.
hl.layer_rule({ match = { namespace = "wofi" }, blur = true, ignore_alpha = 0.25, xray = false })

-- ==========================================================
-- Overrides por equipo (se cargan al final para que puedan
-- pisar cualquier valor de arriba). Si el archivo no existe,
-- se ignora silenciosamente.
-- ==========================================================
local host_loaded = pcall(require, "quickshell-host")
if not host_loaded then
	pcall(dofile, (os.getenv("HOME") or "") .. "/.config/hypr/quickshell-host.lua")
end


-- Las reglas confirmadas en Ajustes se aplican después de las reglas del equipo.
local config_dir = os.getenv("XDG_CONFIG_HOME") or ((os.getenv("HOME") or "") .. "/.config")
pcall(dofile, config_dir .. "/hypr/quickshell-monitors.lua")
