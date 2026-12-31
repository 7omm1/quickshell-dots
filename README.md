<h1 align="center">quickshell-dotfiles</h1>

<p align="center">A Hyprland desktop, made your way.</p>

<p align="center">English · <a href="README.es.md">Español</a></p>

https://github.com/user-attachments/assets/2d8a7d0f-96b4-4bf5-a03e-4edaaf9fd096

## The desktop

- **Bar:** workspaces, apps, system tray and quick controls.
- **Panels:** system, music, weather, wallpapers, translator and quick settings.
- **Tools:** launcher, notifications, clipboard, screenshots and recording.
- **Personalization:** themes, pywal colors and a lock screen.
- **Included configuration:** Hyprland, Kitty, Neovim, Zsh, Yazi, Cava and Btop.

> [!NOTE]
> Preparing for the first beta. See the [testing plan](docs/pruebas-release.md) (Spanish).

## Requirements

- [Hyprland 0.56+](https://hyprland.org) (Lua configuration)
- [Quickshell](https://quickshell.outfoxxed.me)
- `qt6-base`
- `qt6-declarative`
- `qt6-5compat`
- `qt6-svg`
- `ttf-jetbrains-mono-nerd`
- `bash`
- `python`
- `git`
- `coreutils`
- `pipewire`
- `libpulse`
- `networkmanager`
- `python-gobject` (PyGObject + libnm)
- `bluez`
- `bluez-utils`
- `cliphist`
- `wl-clipboard`
- `brightnessctl`
- `grim`
- `slurp`
- `swappy`
- `gpu-screen-recorder`
- `swww` or `awww`
- `mpvpaper`
- `translate-shell`

## Installation

Clone the repository outside `~/.config` and run the installer:

```bash
git clone https://github.com/7omm1/quickshell-dots.git
cd quickshell-dots
./install.sh --lang en
```

The installer sets up the shell and Hyprland, and offers to install dependencies, the font, application configurations and the SDDM theme. Keep the clone in place: symbolic links are used by default. Existing configurations are backed up before replacement.

### NixOS

Declare Hyprland and the dependencies in your NixOS configuration. The installer shows a package list and offers to install Quickshell in your profile. See the [NixOS guide](docs/guide.md#nixos).

After installation, configure your monitors, keyboard and GPU in `~/.config/hypr/quickshell-host.lua`, log in to Hyprland and run `qs` if needed.

```bash
./install.sh --help  # Installation options
```

## Keybindings

| Shortcut | Action |
|---|---|
| `Super + Space` | Launcher |
| `Super + A` / `Super + D` | Left / right panel |
| `Super + W` | Wallpapers |
| `Super + X` | Calendar |
| `Super + V` | Toggle floating window |
| `Super + M` | Lock screen |
| `Super + S` | Capture a region |

Wallpapers are loaded from `~/Pictures/Wallpapers` by default.

## Updating

| Goal | Command |
|---|---|
| Latest stable release | `./update.sh` |
| Specific version | `./update.sh --version TAG` |
| Development | `./update.sh --dev` |

Save local changes before updating. The stable channel requires a published stable tag. See the [beta notes](docs/beta.md) (Spanish) for details.

## Uninstalling

```bash
./uninstall.sh --lang en
```

The uninstaller offers to restore backed-up configurations. See the [full guide](docs/guide.md) for configuration and recovery.

## License

This project is distributed under the [MIT License](LICENSE).
