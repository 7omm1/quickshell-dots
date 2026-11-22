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

If Quickshell Dots is already installed, running `./install.sh` again
**updates it in place** instead of overwriting it:

- Installed folder is a git clone of this repo: it runs `git pull --ff-only`.
- Installed folder is a plain copy: it creates a timestamped backup next to
  it (`quickshell.backup.<date>`) and copies the new files over, keeping any
  extra files you added.
- A running quickshell is restarted so the new code is loaded.

For non-interactive updates use the `--update` flag:

```bash
./install.sh --update        # skip font/SDDM prompts
./install.sh --update --yes  # fully automatic
```

Other options: `--no-restart` (do not restart the shell) and `--sddm` (also
refresh the SDDM theme). See `./install.sh --help`.

Manual install: put this repo in `~/.config/quickshell`, make sure the
requirements above are met, and start `quickshell` (or add
`exec-once = quickshell` to your Hyprland config).

## Updating

Run the installer again from a fresh checkout, and it detects the existing
installation and updates it:

```bash
git clone https://github.com/7omm1/quickshell-dots /tmp/quickshell-dots
/tmp/quickshell-dots/install.sh --update
```

If `~/.config/quickshell` is a git clone of this repo (recommended) it simply
runs `git pull --ff-only` there, so local changes and git history are kept.
If it is a plain copy, the installer backs it up to
`quickshell.backup.<date>` and copies the new files over it — files you added
yourself stay in place. A running quickshell is restarted automatically.

You can still update a git clone by hand; quickshell hot-reloads the changes:

```bash
cd ~/.config/quickshell
git pull
```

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
