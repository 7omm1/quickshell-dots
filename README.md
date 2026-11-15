# Quickshell Dots

A desktop shell for [Hyprland](https://hyprland.org) built with
[Quickshell](https://quickshell.outfoxxed.me) (Qt6/QML).

Workspaces, taskbar, system tray, notifications, media player, weather,
launcher, screen recording, wallpaper manager and an SDDM login theme, all in
one animated shell.

> Most of this reads better in motion than in a feature list. A short demo
> video or a couple of screenshots belong right here.

## Features

- Top bar: workspace pills, clock, tray with menus, taskbar, battery,
  Wi-Fi and Bluetooth flyouts
- Left sidebar: live weather, MPRIS media player with album art, theme switcher
- Right sidebar: system info, CPU/GPU/RAM rings, per-device audio, quick
  controls, screen recorder, capture tools, printers, accessibility,
  projection modes, Wi-Fi casting and a session menu
- Built-in lock screen with PAM authentication (no hyprlock/swaylock needed)
- Full-screen launcher, notification history with severity colors, OSD
- Wallpaper selector for `~/Pictures/Wallpapers` (images via `swww`, videos
  via `mpvpaper`)
- 5 color themes plus pywal integration
- Matching SDDM greeter in `sddm-theme-quickshell/`

## Requirements

| Dependency | Purpose |
|---|---|
| [Quickshell](https://quickshell.outfoxxed.me) | Shell framework (Qt6/QML) |
| [Hyprland](https://hyprland.org) | Wayland compositor (required) |
| Qt 6 with 5Compat | Runtime |
| [JetBrainsMono Nerd Font](https://www.nerdfonts.com/) | UI font |
| PipeWire (`pactl`) | Audio |
| brightnessctl | Brightness |
| NetworkManager (`nmcli`) | Wi-Fi |
| bluez (`bluetoothctl`) | Bluetooth |
| wf-recorder, slurp | Screen recording (required for the recorder) |
| gpu-screen-recorder | Browser-tab recording via portal (optional) |
| grim + swappy | Screenshots (optional) |
| hyprsunset | Night light (optional) |
| CUPS (`lpstat`/`lp`/`cancel`) | Printers panel (optional) |
| system-config-printer | Printer setup button (optional) |
| nerd-dictation | Voice interaction (optional) |
| wvkbd / squeekboard / onboard | Virtual keyboard (optional) |
| gnome-network-displays | Miracast / Wi-Fi casting (optional) |
| Linux-PAM | Lock screen authentication |
| swww / mpvpaper | Wallpapers (optional) |
| power-profiles-daemon | Power profiles (optional) |
| pywal | Dynamic colors (optional) |

Hyprland is required, not optional: workspaces, IPC and window recording all
use Hyprland's API. Other compositors (niri, sway, etc.) are not supported
yet — porting them needs more work than the shell itself.

## Installation

Automated (installs the font, the config and optionally the SDDM theme):

```bash
git clone https://github.com/7omm1/quickshell-dots
cd quickshell-dots
./install.sh
```

The script detects your distro (Arch-based, Fedora, Debian/Ubuntu, openSUSE,
NixOS) and tells you exactly which packages to install if something is
missing. It does not install packages by itself.

Manual install: put this repo in `~/.config/quickshell`, make sure the
requirements above are met, and start `quickshell` (or add
`exec-once = quickshell` to your Hyprland config).

## Updating

If `~/.config/quickshell` is a git clone of this repo (recommended), update
in place; quickshell hot-reloads the changes:

```bash
cd ~/.config/quickshell
git pull
```

Switching from a different existing config: run `./install.sh` again. It
backs up the old folder to `quickshell.backup.<date>` before copying, and
offers to stop and restart quickshell so it never breaks mid-copy.

## IPC

Control the shell with `qs ipc call shell <function>`:

```
toggleLauncher   toggleLeft     toggleRight    toggleCalendar
toggleWallpapers toggleDnd      volUp/volDown  volMute
brightUp/brightDown             reloadTheme
lock             unlock         logout         restartShell
toggleCapture    captureFullScreen             captureRegion
captureFreehand  captureCancel  toggleTool <printers|accessibility|projection|cast>
```

Example keybinds for `hyprland.conf`:

```ini
bind = SUPER, Space, exec, qs ipc call shell toggleLauncher
bind = SUPER, A,     exec, qs ipc call shell toggleLeft
bind = SUPER, D,     exec, qs ipc call shell toggleRight
bind = SUPER, C,     exec, qs ipc call shell toggleCalendar
bind = SUPER, W,     exec, qs ipc call shell toggleWallpapers
```

## Themes

Change the theme from the UI (colored dots in the left sidebar) or from the
terminal:

```bash
echo "catppuccin" > ~/.cache/quickshell_theme
```

Theme IDs: `rose-pine`, `oled`, `catppuccin`, `papel`, `pywal`.

## SDDM

```bash
sudo cp -r sddm-theme-quickshell /usr/share/sddm/themes/quickshell
```

Then set `Current=quickshell` in the `[Theme]` section of `/etc/sddm.conf`.
On NixOS, import `sddm-theme-quickshell/nixos.nix` instead.

Weather auto-detects your city by IP via wttr.in; set `QS_LOCATION` to pin a
fixed location.

## License

Released under the [MIT License](LICENSE).
