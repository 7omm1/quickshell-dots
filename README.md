# Quickshell Dots

A complete [Hyprland](https://hyprland.org) desktop built with
[Quickshell](https://quickshell.outfoxxed.me) (Qt6/QML), installable on any
distro that can run Hyprland.

Workspaces, taskbar, system tray, notifications, media player, weather,
launcher, screen recording, wallpaper manager, a built-in lock screen and a
matching SDDM login theme — all in one animated shell. The repo also ships the
Hyprland configuration (keybinds, layer rules, animations) so a fresh machine
gets the whole setup in one command.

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
- Wallpaper selector for `~/Pictures/Wallpapers` (images via `awww`/`swww`,
  videos via `mpvpaper`)
- 5 color themes plus pywal integration
- Hyprland config: keybinds, gradients, blur/shadows, per-app window rules and
  the layer rules the shell needs
- Matching SDDM greeter in `sddm-theme-quickshell/`

## Requirements

| Dependency | Purpose |
|---|---|
| [Quickshell](https://quickshell.outfoxxed.me) | Shell framework (Qt6/QML) |
| [Hyprland](https://hyprland.org) 0.56+ with Lua config | Wayland compositor (required) |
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
| awww or swww / mpvpaper | Wallpapers (optional) |
| power-profiles-daemon | Power profiles (optional) |
| pywal | Dynamic colors (optional) |

Hyprland is required, not optional: workspaces, IPC and window recording all
use Hyprland's API. Other compositors (niri, sway, etc.) are not supported
yet.

## Installation

```bash
git clone https://github.com/7omm1/quickshell-dots
cd quickshell-dots
./install.sh
```

The installer:

1. Detects your distro and offers to install the required packages with its
   package manager (pacman, apt, dnf, zypper).
2. Installs the JetBrainsMono Nerd Font.
3. Symlinks `~/.config/quickshell` to this repo (so updates are just
   `git pull`; use `--copy` to copy instead).
4. Links `~/.config/hypr/hyprland.lua` to `hypr/hyprland.lua` (after backing
   up yours) and creates `~/.config/hypr/quickshell-host.lua` for
   machine-specific settings (monitors, GPU, keyboard).
5. Optionally installs the SDDM theme.
6. Restarts a running quickshell.

Prefer to do it by hand? Put this repo in `~/.config/quickshell`, install the
requirements above, and start `quickshell` (or add `exec-once = qs` to your
Hyprland config). The Hyprland keybinds live in `hypr/hyprland.lua`.

### Options

```
./install.sh --help
  -u, --update     update (git pull + restart, no prompts)
  -y, --yes        yes to everything
      --deps       install distro packages
      --no-deps    do not touch packages
      --hypr       install/update the Hyprland config (with backup)
      --no-hypr    leave ~/.config/hypr untouched
      --sddm       install/update the SDDM theme
      --no-sddm    skip SDDM
      --no-font    skip the Nerd Font
      --copy       copy files instead of symlinking
      --no-restart do not restart quickshell
      --uninstall  remove the installed links/config
```

## Updating

Because the configs are symlinked to the repo, an update is:

```bash
cd ~/quickshell-dots     # wherever you cloned it
./install.sh --update
```

`--update` first pulls the latest installer, then `git pull --ff-only` on the
repo, and restarts quickshell. If the config folder is an older plain copy
instead of a symlink, it is backed up and refreshed.

## Per-machine settings (`quickshell-host.lua`)

`hypr/hyprland.lua` is generic. Machine-specific values go in
`~/.config/hypr/quickshell-host.lua`, which is never overwritten by the
installer:

```lua
hl.monitor({ output = "eDP-1", mode = "1920x1200@165", position = "0x0", scale = 1 })
hl.config({ input = { kb_layout = "latam" } })
hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
-- Multi-GPU / NVIDIA examples in hypr/quickshell-host.example.lua
```

Apply changes with `hyprctl reload`. Keybinds and programs (terminal, file
manager) are at the top of `hypr/hyprland.lua`.

## Distro notes

| Distro | Notes |
|---|---|
| Arch / CachyOS / Manjaro | Everything is in the repos or AUR (`quickshell-git`, `swww`, `mpvpaper`, `gpu-screen-recorder`). |
| Debian / Ubuntu / Mint | Hyprland and Quickshell need recent repos or building from source; the installer warns if a package is missing. |
| Fedora | Hyprland via COPR; some extras may need building. |
| openSUSE | Hyprland and Quickshell availability varies by release. |
| NixOS | Fully supported: no `/usr/lib` is touched. See below. |

### NixOS

NixOS has no `/usr/lib` and packages are declarative, so the installer never
writes to `/usr`. Use the modules in `nixos/`:

```nix
# configuration.nix
imports = [
  ./quickshell-services.nix   # CUPS, Avahi, Miracast ports (optional)
  ./quickshell-sddm.nix       # after copying sddm-theme-quickshell/nixos.nix
];

environment.systemPackages = with pkgs; [
  quickshell hyprland brightnessctl swww mpvpaper
  power-profiles-daemon wf-recorder slurp grim swappy hyprsunset
];
services.pipewire.enable = true;
networking.networkmanager.enable = true;
hardware.bluetooth.enable = true;
```

Then `sudo nixos-rebuild switch` and run `./install.sh` (it skips package
installation and creates the same user-level symlinks). For a quick
user-only Quickshell install: `nix profile add nixpkgs#quickshell`.

## Uninstall

```bash
./uninstall.sh
```

It removes the symlinks, restores the latest Hyprland backup and optionally
removes the SDDM theme. The repo and your wallpapers are left untouched.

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

Example keybinds for `hyprland.lua`:

```lua
hl.bind("SUPER + SPACE", hl.dsp.exec_cmd("qs ipc call shell toggleLauncher"))
hl.bind("SUPER + A",     hl.dsp.exec_cmd("qs ipc call shell toggleLeft"))
hl.bind("SUPER + D",     hl.dsp.exec_cmd("qs ipc call shell toggleRight"))
hl.bind("SUPER + X",     hl.dsp.exec_cmd("qs ipc call shell toggleCalendar"))
hl.bind("SUPER + W",     hl.dsp.exec_cmd("qs ipc call shell toggleWallpapers"))
```

## Themes

Change the theme from the UI (colored dots in the left sidebar) or from the
terminal:

```bash
echo "catppuccin" > ~/.cache/quickshell_theme
```

Theme IDs: `rose-pine`, `oled`, `catppuccin`, `papel`, `pywal`.

## SDDM

The installer copies `sddm-theme-quickshell/` to
`/usr/share/sddm/themes/quickshell` and enables it through
`/etc/sddm.conf.d/quickshell.conf`. On NixOS, import
`sddm-theme-quickshell/nixos.nix` instead (see above).

## Repo layout

```
.
├── install.sh / uninstall.sh
├── shell.qml, bar/, sidebar/, services/, ...   # the Quickshell shell
├── hypr/
│   ├── hyprland.lua                 # generic Hyprland config
│   ├── quickshell-host.example.lua  # template for per-machine settings
│   └── ...
├── scripts/                         # recording, casting, printers, voice
├── sddm-theme-quickshell/           # SDDM greeter (+ nixos.nix)
└── nixos/quickshell-services.nix    # CUPS/Avahi module
```

## License

Released under the [MIT License](LICENSE).
