# Quickshell Dots

A Hyprland desktop built with [Quickshell](https://quickshell.outfoxxed.me): bar, sidebars, launcher, notifications, media controls, lock screen and a matching SDDM theme.

![Desktop demo](assets/demo.gif)

[Watch the shell tour at 165 fps](assets/shell-tour-165fps.mp4) · [Screenshots and complete guide](docs/guide.md)

## Installation

Requires Hyprland 0.56+ with Lua configuration and Quickshell. The installer can install dependencies on supported distributions and offers English and Spanish prompts.

```bash
git clone https://github.com/7omm1/quickshell-dots
cd quickshell-dots
./install.sh
```

The installer links the shell, Hyprland configuration and included app configs, backing up existing configuration where needed. Use `./install.sh --help` for options. On NixOS, see the [installation guide](docs/guide.md#nixos).

## Getting started

- `Super + Space`: launcher
- `Super + A` / `Super + D`: left / right sidebar
- `Super + V`: clipboard history
- `Super + W`: wallpapers
- `Super + X`: calendar

Configure your monitor and keyboard in `~/.config/hypr/quickshell-host.lua`; see the [example](hypr/quickshell-host.example.lua). Themes can be changed from the left sidebar.

## Update and uninstall

```bash
./update.sh
./uninstall.sh
```

See the [complete guide](docs/guide.md) for dependencies, configuration, IPC and SDDM setup.

[MIT License](LICENSE)
