# quickshell-dotfiles guide

A Hyprland desktop built with [Quickshell](https://quickshell.outfoxxed.me) and Qt 6. The repository includes the shell, a Hyprland configuration and application dotfiles.

[Español](guide.es.md) · [Back to README](../README.md) · [Testing plan](pruebas-release.md) (Spanish) · [Beta notes](beta.md) (Spanish)

## Contents

- [The desktop](#the-desktop)
- [Requirements](#requirements)
- [Installation](#installation)
- [NixOS](#nixos)
- [Machine configuration](#machine-configuration)
- [Themes and wallpapers](#themes-and-wallpapers)
- [Keybindings and commands](#keybindings-and-commands)
- [Updating](#updating)
- [Uninstalling and recovery](#uninstalling-and-recovery)

## The desktop

- **Bar:** workspaces, apps, system tray, clock, notifications, network, audio and battery controls.
- **Left panel:** system, music, weather, wallpapers and translator.
- **Right panel:** quick controls, printers, accessibility, projection, capture, recording and session controls.
- **Tools:** launcher, clipboard, calendar, lock screen and settings.
- **Dotfiles:** Hyprland, Kitty, Neovim, Zsh, Yazi, Cava, Btop and other applications.

## Requirements

You need Hyprland **0.56 or newer with Lua configuration**, Quickshell, Qt 6 with 5Compat and JetBrainsMono Nerd Font. Installation and updates also need Bash, Python 3, Git and GNU utilities.

| Feature | Dependencies |
|---|---|
| Audio | PipeWire, `pactl`, `parec` |
| Network and Bluetooth | NetworkManager (`nmcli`, PyGObject + libnm), BlueZ (`bluetoothctl`) |
| Clipboard | `cliphist`, `wl-clipboard` |
| Brightness and power profile | `brightnessctl`, `power-profiles-daemon` |
| Screenshots | `grim`, `slurp`, `swappy` |
| Recording | `gpu-screen-recorder`, `slurp` |
| Wallpapers | `awww` or `swww`; `mpvpaper` for video |
| Translator and colors | `translate-shell`, `pywal` |
| Night light | `hyprsunset` |
| Printers | CUPS; `system-config-printer` for setup |
| Casting | `gnome-network-displays` |
| Lock screen | Linux-PAM |

The installer offers to install packages and the font; availability depends on your distribution. Optional components are only needed for their respective features.

## Installation

Clone the repository outside `~/.config` and run:

```bash
git clone https://github.com/7omm1/quickshell-dots.git
cd quickshell-dots
./install.sh --lang en
```

The installer configures the shell and Hyprland. It also offers to install dependencies, the font, application configurations and the SDDM theme. Replaced configurations are backed up next to the original in `*.backup.*/original` directories.

By default, the shell and Hyprland are linked to the repository: keep the clone in place. `--copy` copies them instead; application configurations still use links.

| Option | Action |
|---|---|
| `--deps` / `--no-deps` | Install or skip packages |
| `--dotfiles` / `--no-dotfiles` | Install or skip application configurations |
| `--sddm` / `--no-sddm` | Install or skip the login theme |
| `--no-hypr` | Leave the Hyprland configuration untouched |
| `--no-font` | Skip the font |
| `--copy` | Copy the shell and Hyprland |
| `--no-restart` | Do not explicitly restart Quickshell |
| `--lang en` / `--lang es` | Select language |

For all options, run `./install.sh --help`.

After installation, configure your machine, log in to Hyprland and run `qs` if the shell is not already running. To use SDDM as your display manager, enable it separately.

### NixOS

The optional module installs packages and enables services; it does not link user files:

```nix
imports = [
  /path/to/quickshell-dots/nixos/quickshell-desktop.nix
  # /path/to/quickshell-dots/nixos/quickshell-services.nix
];
```

Apply the configuration with `sudo nixos-rebuild switch`, then run `./install.sh --lang en` to configure the user account. The second module adds printing and casting services. The installer also shows a list for configuring packages manually.

## Machine configuration

Edit `~/.config/hypr/quickshell-host.lua` for monitors, keyboard, cursor or GPU settings. The installer preserves this file during updates; examples are available in [quickshell-host.example.lua](../hypr/quickshell-host.example.lua).

```lua
hl.monitor({ output = "eDP-1", mode = "1920x1200@165", position = "0x0", scale = 1 })
hl.config({ input = { kb_layout = "us" } })
```

Apply changes with `hyprctl reload`. Keybindings and default applications are in [hyprland.lua](../hypr/hyprland.lua).

Application configurations are in [`dotfiles/`](../dotfiles/). When linked, editing them changes the repository. Use `--no-dotfiles` to skip them.

## Themes and wallpapers

Change the theme and wallpaper from the left panel. Wallpapers are loaded from `~/Pictures/Wallpapers` by default.

Available themes are `forest-vermilion`, `aubergine-amber`, `midnight-lime`, `ocean-coral`, `sand-teal` and `pywal`. Kitty and Yazi colors are generated in `~/.cache`; do not edit those generated files directly.

To regenerate them:

```bash
./scripts/sync-theme-external.sh
```

### SDDM login screen

The theme can be installed with `./install.sh --sddm`. On NixOS, use the [`sddm-theme-quickshell/nixos.nix`](../sddm-theme-quickshell/nixos.nix) module. The installer does not automatically switch display managers.

Wallpaper settings let you choose a login image or video and use your profile picture. These actions require administrator authorization.

## Keybindings and commands

| Shortcut | Action |
|---|---|
| `Super + Space` | Launcher |
| `Super + A` / `Super + D` | Left / right panel |
| `Super + W` | Wallpapers |
| `Super + X` | Calendar |
| `Super + V` | Toggle floating window |
| `Super + M` | Lock screen |
| `Super + S` | Capture a region |
| `Super + Shift + S` | Capture the full screen |
| `Super + Enter` | Terminal |

You can also control the shell through IPC:

```bash
qs ipc call shell toggleLauncher
qs ipc call shell toggleClipboard
qs ipc call shell toggleWifiPanel
qs ipc call shell toggleCapture
qs ipc call shell toggleRecord
qs ipc call shell restartShell
```

### Screenshots and recording

The right panel offers screen, region or window recording. Recordings are saved in the system's configured videos directory, or `~/Videos` if no path is configured. Screenshots open in Swappy.

### Wi-Fi demo

Start the shell with `QS_WIFI_DEMO=1` to show fictional networks while recording. Wi-Fi controls are simulated in this mode. Restart without the variable to restore real network data.

## Updating

| Goal | Command |
|---|---|
| Latest stable release | `./update.sh` |
| Specific version | `./update.sh --version TAG` |
| Development branch | `./update.sh --dev` |

Save local changes before updating. The updater requires a clean clone and a registered installation; stable updates stop if no stable tag has been published. Releases are fetched from `origin` without signature verification, so use a trusted remote. See the [beta notes](beta.md) (Spanish) for details.

## Uninstalling and recovery

Close the shell and run:

```bash
./uninstall.sh --lang en
```

The uninstaller removes registered links that still match, archives copies and offers to restore the originals. It keeps user data, wallpapers, packages and machine-specific configuration. See the [beta notes](beta.md) (Spanish) for recovery of older backups or system files.

## Repository layout

```text
bar/                  Bar and popout panels
sidebar/              Side panels and settings
launcher/             Application launcher
services/             Shell state and services
hypr/                 Hyprland configuration
dotfiles/             Application configurations
scripts/              Installation and desktop utilities
sddm-theme-quickshell/ Login theme
nixos/                Optional NixOS modules
docs/                 Guides and testing
```

## License

[MIT](../LICENSE)
