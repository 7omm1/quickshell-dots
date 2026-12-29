# Quickshell Dots

A complete [Hyprland](https://hyprland.org) desktop built with
[Quickshell](https://quickshell.outfoxxed.me) (Qt6/QML), currently preparing for beta testing. See the [release checklist](pruebas-release.md).

Workspaces, taskbar, system tray, notifications, media player, weather,
launcher, screen recording, wallpaper manager, a built-in lock screen and a
matching SDDM login theme — all in one animated shell. The repo also ships the
Hyprland configuration (keybinds, layer rules, animations) so a fresh machine
gets the whole setup in one command.

![Demo](../assets/demo.gif)

*Bar, left sidebar, right sidebar and launcher. Recorded at 165 fps with NVENC;
the inline GIF preview runs at 50 fps. Full clip: [assets/demo.mp4](../assets/demo.mp4).*

## Screenshots

| Desktop | Launcher |
|:---:|:---:|
| ![Desktop](../assets/screenshots/desktop.png) | ![Launcher](../assets/screenshots/launcher.png) |
| **Left sidebar** | **Right sidebar** |
| ![Left sidebar](../assets/screenshots/left-sidebar.png) | ![Right sidebar](../assets/screenshots/right-sidebar.png) |

## Features

- Top bar: workspace pills, clock, tray with menus, taskbar, battery,
  Wi-Fi and Bluetooth flyouts. Applications that publish Unity LauncherEntry
  progress over D-Bus show an animated progress indicator under their icon.
- Left sidebar: live weather, MPRIS media player with album art, theme switcher,
  and a `translate-shell` translator with auto language detection plus
  natural-English tips (collocations, phrasal verbs, compounds, conciseness)
- Right sidebar: system info, CPU/GPU/RAM rings, per-device audio, quick
  controls, screen recorder, capture tools, printers, accessibility,
  projection modes, Wi-Fi casting and a session menu
- Built-in lock screen with PAM authentication (no hyprlock/swaylock needed)
- Screen recorder targeting the selected monitor's active refresh rate (165 fps
  on a 165 Hz panel); falls back to a 60 fps target if the refresh rate cannot
  be detected
- Full-screen launcher, notification history with severity colors, OSD
- Clipboard history (`cliphist` + `wl-clipboard`): search, image previews and
  persistent pinned entries (`SUPER + V`)
- Per-application volume mixer in the audio panel (`pactl` sink-inputs)
- Yazi ZIP extraction shows progress beneath the terminal icon when Python 3,
  PyGObject and a supported terminal are available; encrypted ZIPs use Yazi’s
  built-in extractor instead.
- Wallpaper selector in the left sidebar for `~/Pictures/Wallpapers`
- 3 color themes plus pywal integration, shared with Kitty and Yazi (live
  recolouring, no restart)
- Hyprland config: keybinds, gradients, blur/shadows, per-app window rules and
  the layer rules the shell needs
- Matching SDDM greeter in `sddm-theme-quickshell/`

## Requirements

| Dependency | Purpose |
|---|---|
| [Quickshell](https://quickshell.outfoxxed.me) | Shell framework (Qt6/QML) |
| Bash, GNU coreutils, Python 3 and Git | Installation and version selection |
| `dbus-monitor` | Application progress indicators (optional) |
| [Hyprland](https://hyprland.org) 0.56+ with Lua config | Wayland compositor (required) |
| Qt 6 with 5Compat | Runtime |
| [JetBrainsMono Nerd Font](https://www.nerdfonts.com/) | UI font |
| PipeWire (`pactl`, `parec`) | Audio, per-app mixer and audio-reactive cover glow |
| cliphist + wl-clipboard | Clipboard history panel |
| brightnessctl | Brightness |
| NetworkManager (`nmcli`) | Wi-Fi |
| bluez (`bluetoothctl`) | Bluetooth |
| gpu-screen-recorder, slurp | Screen, region and window recording |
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
| translate-shell (`trans`) | Sidebar translator (optional) |
| pywal | Dynamic colors (optional) |
| kitty | Terminal used by the keybinds |
| wofi | Launcher (`wofi-hover` plugin included) |
| zsh | Shell config (`~/.zshrc`) |
| Neovim + LazyVim | `dotfiles/config/nvim` (LazyVim bootstraps itself) |
| ripgrep, fd, unzip, gcc, make, git, nodejs, npm | Neovim/LazyVim toolchain (Telescope, Mason, treesitter) |
| lazygit | Optional git UI inside Neovim |
| yazi, cava, btop | File manager, visualizer, monitor (optional) |
| imv, zathura, mpv | Openers configured in yazi (optional) |
| papirus-icon-theme | Icons used by the Qt/Wofi configs (optional) |

Hyprland is required, not optional: workspaces, IPC and window recording all
use Hyprland's API. Other compositors (niri, sway, etc.) are not supported
yet.

## Installation

```bash
git clone https://github.com/7omm1/quickshell-dots
cd quickshell-dots
./install.sh
```

The commands above install the current checkout. For a published release, use the version options below. The installer performs these steps when enabled.

1. Detects your distro and offers to install the required packages with its
   package manager (pacman, apt, dnf, zypper).
2. Installs the JetBrainsMono Nerd Font.
3. Symlinks `~/.config/quickshell` to this repo (use `--copy` for a copy).
4. Links the app configs from `dotfiles/` (wofi, kitty, nvim, zsh, yazi, cava,
   btop, swappy, GTK/Qt), building the `wofi-hover` plugin and the mono icon theme, and
   generates the initial Kitty/Yazi theme files from the default palette.
5. Links `~/.config/hypr/hyprland.lua` to `hypr/hyprland.lua` (after backing
   up yours) and creates `~/.config/hypr/quickshell-host.lua` for
   machine-specific settings (monitors, GPU, keyboard).
6. Optionally installs the SDDM theme.
7. Restarts a running quickshell.

Prefer to do it by hand? Put this repo in `~/.config/quickshell`, install the
requirements above, and start `quickshell` (or add `exec-once = qs` to your
Hyprland config). The Hyprland keybinds live in `hypr/hyprland.lua`.

The installer speaks **English and Spanish**. It picks the language from
`LANG` automatically; override it with `--lang en` or `--lang es`.

### Options

```
./install.sh --help
  -u, --update     update an existing installation to the latest stable release
      --stable     install the latest stable release
      --version TAG install an exact release or beta
  -y, --yes        yes to everything
      --deps       install distro packages
      --no-deps    do not touch packages
      --hypr       install/update the Hyprland config (with backup)
      --no-hypr    leave ~/.config/hypr untouched
      --sddm       install/update the SDDM theme (installs sddm if missing)
      --no-sddm    skip SDDM
      --dotfiles   install/update the app configs (wofi, kitty, nvim, zsh...)
      --no-dotfiles leave ~/.config app folders untouched
      --no-font    skip the Nerd Font
      --copy       copy files instead of symlinking
      --no-restart do not restart quickshell
      --lang en|es choose the language (default: from LANG)
      --uninstall  remove the installed links/config
```

## Updating

Run `./install.sh --stable` for the highest numeric `vX.Y.Z` on `origin`.
Use `./update.sh` or `./install.sh --update` to follow stable releases.
Both commands stop if no stable tag exists. Use `--version TAG` with either
script for an exact stable or `vX.Y.Z-beta.N` tag. Tags are checked against
the advertised object and checked out in detached HEAD mode. Only use a
trusted remote. The scripts do not authenticate signatures.

The updater requires a clean clone, a registered installation and a
fast-forward path for release updates. To register an older installation,
run `./install.sh` once with your original options. The shell's copy mode
is remembered. Existing links follow the checkout immediately. Hyprland is
installed or updated by default, preserving its recorded copy or link mode;
use `--no-hypr` to skip it. Packages, font and SDDM are skipped by default. Use `--no-restart` to
skip explicit restarts. For development, switch to a tracking branch and
use `./update.sh --dev` for a fast-forward-only pull.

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

## App configs (dotfiles)

The `dotfiles/` tree is symlinked into `~/.config` (and `~/.zshrc`), so
editing them is editing this repo:

```
dotfiles/config/wofi/       config, style, wofi-hover (mouse-follow plugin)
dotfiles/config/wofi-gtk/   monochrome icon settings used by wofi-mono
dotfiles/config/kitty/      kitty.conf (colours included from the cache)
dotfiles/config/nvim/       LazyVim (init.lua, lua/config, lua/plugins, lazy-lock)
dotfiles/config/yazi/       yazi.toml, keymap.toml, init.lua and plugins/
dotfiles/config/cava/       cava config
dotfiles/config/btop/       caelestia theme
dotfiles/config/swappy/     screenshot editor and save location
dotfiles/config/gtk-3.0/    gtk.css + thunar.css
dotfiles/config/gtk-4.0/    gtk.css + thunar.css
dotfiles/config/qtengine/   Qt colors + config
dotfiles/home/.zshrc        zsh config
```

`install.sh` compiles `libwofi-hover.so` locally with `gcc` (it is not
committed, it is ABI-independent thanks to `LD_PRELOAD`) and regenerates the
`wofi-mono` icon theme. Use `--no-dotfiles` to skip all of this. zsh is not
forced as login shell; the installer prints the `chsh` command.

Swappy automatically saves screenshots to `~/Pictures/Screenshots` when it
closes, creating the directory if needed. Change `save_dir` in its config to
use another location; the save button and Ctrl+S also save there.

### Yazi

`dotfiles/config/yazi/` ships more than the openers:

- `yazi.toml` — general behaviour, openers (imv, zathura, mpv), preview rules
  and the git fetcher limit.
- `keymap.toml` — extra bindings on top of the defaults (adds, never replaces).
- `init.lua` — wires the bundled plugins.
- `plugins/` — versioned copies of `full-border`, `smart-enter`, `git`, `chmod`,
  `mount`, `smart-paste`, `smart-filter`, `toggle-pane`, `jump-to-char` and
  `mime-ext`, so `ya pkg install` is not needed.
- `package.toml` — the upstream sources, kept for `ya pkg` users.

`theme.toml` is not in the repo: the installer links it to the generated theme
in `~/.cache` (see [Apps that follow the theme](#apps-that-follow-the-theme)).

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
writes to `/usr`. The easiest path is the bundled all-in-one module:

```nix
# configuration.nix
imports = [
  /path/to/quickshell-dots/nixos/quickshell-desktop.nix   # Hyprland, Quickshell, apps + Neovim toolchain
  /path/to/quickshell-dots/nixos/quickshell-services.nix  # CUPS, Avahi, Miracast ports (optional)
];
```

Then `sudo nixos-rebuild switch` and run `./install.sh` (it skips package
installation and creates the same user-level symlinks).

Prefer to declare things yourself? Import the modules individually and add the
packages you want:

```nix
# configuration.nix
imports = [
  ./quickshell-services.nix   # CUPS, Avahi, Miracast ports (optional)
  ./quickshell-sddm.nix       # after copying sddm-theme-quickshell/nixos.nix
];

environment.systemPackages = with pkgs; [
  quickshell hyprland brightnessctl swww mpvpaper
  power-profiles-daemon wf-recorder slurp grim swappy hyprsunset
  kitty wofi zsh neovim
  ripgrep fd unzip gcc gnumake git nodejs npm lazygit
];
programs.hyprland.enable = true;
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

Close the shell first. Only matching registered links are removed. Copies
are archived, including local modifications. You can restore the originals
recorded in `$XDG_STATE_HOME/quickshell-dots/install.json` (default state
directory `~/.local/state`). Legacy backups require manual recovery.
User data, host settings, fonts, packages, wallpapers and SDDM are retained.
See the [beta notes](beta.md) for manual recovery and system files.

## IPC

Control the shell with `qs ipc call shell <function>`:

```
toggleLauncher   toggleLeft     toggleRight    toggleCalendar
toggleClipboard  openWallpapers openTranslator toggleDnd      volUp/volDown
volMute          brightUp/brightDown           reloadTheme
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
hl.bind("SUPER + W",     hl.dsp.exec_cmd("qs ipc call shell openWallpapers"))
hl.bind("SUPER + V",     hl.dsp.exec_cmd("qs ipc call shell toggleClipboard"))
```

## Themes

Change the theme from the UI (colored dots in the left sidebar) or from the
terminal:

```bash
echo "forest-vermilion" > ~/.cache/quickshell_theme
```

Theme IDs: `forest-vermilion`, `aubergine-amber`, `midnight-lime`, `ocean-coral`, `sand-teal`, `pywal`.

Every theme is built from exactly three colors and follows a strict visual
proportion: **60 % primario** (fondos y superficies grandes), **30 %
secundario** (texto, cards y controles) and **10 % acento** (iconos activos,
indicadores, selección y focos). All borders, tints, shadows and text
hierarchy are derived from those three colors, so no module introduces
off-palette colors.

### Apps that follow the theme

The same three colours are pushed to the terminal and the file manager by
`scripts/sync-theme-external.sh`, which Quickshell runs on startup and on every
theme change:

| App | Generated file | Applied |
|---|---|---|
| Kitty | `~/.cache/quickshell_kitty.conf` | Included from `kitty.conf`; reloads with `SIGUSR1` (no restart) |
| Yazi | `~/.cache/quickshell_yazi_theme.toml` | Linked as `~/.config/yazi/theme.toml` |
| Wofi | `~/.cache/quickshell_wofi.css` | Reloaded on next launch |
| Hyprland | runtime | Active/inactive borders via `hyprctl` |

The generated files are overwritten on every change: do not edit them by hand.
To regenerate them (for example after an update or before starting
Quickshell for the first time) run:

```bash
./scripts/sync-theme-external.sh
```

`install.sh` already runs that once after linking the dotfiles, so Kitty and
Yazi use the theme from their first launch.

## SDDM

The installer copies `sddm-theme-quickshell/` to
`/usr/share/sddm/themes/quickshell` and enables it through
`/etc/sddm.conf.d/quickshell.conf`. If `sddm` is missing, `./install.sh --sddm`
offers to install it first. On NixOS, import `sddm-theme-quickshell/nixos.nix`
instead (see above).

The greeter uses a dark purple palette. To update an existing installation,
run `./scripts/sync-sddm-theme.sh`. It also enables the service that publishes
hardware and connection status for the greeter.

Open the profile card in the right sidebar, then the wallpaper section in
Settings. **Elegir fondo de inicio de sesión** accepts still images and video.
FFmpeg converts video to a silent loop of up to 12 seconds at 12 fps and at most
960×540. **Usar logo de perfil** copies the current sidebar profile image to
the greeter. Both actions require administrator authorization because SDDM
runs before your desktop session.

Preview the theme without logging out:

```bash
QT_QPA_PLATFORM=xcb sddm-greeter-qt6 --test-mode \
  --theme /usr/share/sddm/themes/quickshell
```

Use `sddm-greeter-qt6` (the theme metadata declares `QtVersion=6`). The plain
`sddm-greeter` binary is the Qt5 build and will fail on a Qt6-only system.
To make SDDM your login manager:

```bash
sudo systemctl disable greetd   # only if you are replacing greetd
sudo systemctl enable sddm
```

## Repo layout

```
.
├── install.sh / update.sh / uninstall.sh
├── assets/                          # demo.gif, demo.mp4 and README screenshots
├── shell.qml, bar/, sidebar/, services/, ...   # the Quickshell shell
├── hypr/
│   ├── hyprland.lua                 # generic Hyprland config
│   ├── quickshell-host.example.lua  # template for per-machine settings
│   └── ...
├── dotfiles/
│   ├── config/                      # wofi, kitty, nvim, cava, yazi, btop, GTK/Qt
│   └── home/.zshrc
├── scripts/                         # recording, casting, printers, voice
├── sddm-theme-quickshell/           # SDDM greeter (+ nixos.nix)
└── nixos/
    ├── quickshell-desktop.nix       # módulo NixOS todo-en-uno (opcional)
    └── quickshell-services.nix      # CUPS/Avahi module
```

## License

Released under the [MIT License](../LICENSE).
