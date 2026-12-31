# Guía de quickshell-dotfiles

Un escritorio para Hyprland construido con [Quickshell](https://quickshell.outfoxxed.me) y Qt 6. Incluye la shell, la configuración de Hyprland y ajustes para aplicaciones de terminal.

[English](guide.md) · [Volver al README en español](../README.es.md) · [Plan de pruebas](pruebas-release.md) · [Notas de la beta](beta.md)

## Contenido

- [El escritorio](#el-escritorio)
- [Requisitos](#requisitos)
- [Instalación](#instalación)
- [NixOS](#nixos)
- [Configuración del equipo](#configuración-del-equipo)
- [Temas y fondos](#temas-y-fondos)
- [Atajos y comandos](#atajos-y-comandos)
- [Actualización](#actualización)
- [Desinstalación y recuperación](#desinstalación-y-recuperación)

## El escritorio

- **Barra:** espacios de trabajo, aplicaciones, bandeja, reloj, notificaciones y controles de red, audio y batería.
- **Panel izquierdo:** sistema, música, clima, fondos y traductor.
- **Panel derecho:** controles rápidos, impresoras, accesibilidad, proyección, captura, grabación y sesión.
- **Herramientas:** lanzador, portapapeles, calendario, pantalla de bloqueo y ajustes.
- **Dotfiles:** Hyprland, Kitty, Neovim, Zsh, Yazi, Cava, Btop y otras aplicaciones.

## Requisitos

Necesitas Hyprland **0.56 o posterior con configuración Lua**, Quickshell, Qt 6 con 5Compat y JetBrainsMono Nerd Font. Para instalar y actualizar también se necesitan Bash, Python 3, Git y utilidades GNU.

| Función | Dependencias |
|---|---|
| Audio | PipeWire, `pactl`, `parec` |
| Red y Bluetooth | NetworkManager (`nmcli`, PyGObject + libnm), BlueZ (`bluetoothctl`) |
| Portapapeles | `cliphist`, `wl-clipboard` |
| Brillo y perfil de energía | `brightnessctl`, `power-profiles-daemon` |
| Capturas | `grim`, `slurp`, `swappy` |
| Grabación | `gpu-screen-recorder`, `slurp` |
| Fondos | `awww` o `swww`; `mpvpaper` para videos |
| Traductor y colores | `translate-shell`, `pywal` |
| Luz nocturna | `hyprsunset` |
| Impresoras | CUPS; `system-config-printer` para configuración |
| Transmisión | `gnome-network-displays` |
| Bloqueo | Linux-PAM |

El instalador ofrece instalar paquetes y la fuente; la disponibilidad depende de la distribución. Los componentes opcionales solo son necesarios para sus funciones.

## Instalación

Clona el repositorio fuera de `~/.config` y ejecuta:

```bash
git clone https://github.com/7omm1/quickshell-dots.git
cd quickshell-dots
./install.sh --lang es
```

El instalador configura la shell y Hyprland. También ofrece instalar dependencias, la fuente, configuraciones de aplicaciones y el tema SDDM. Las configuraciones sustituidas se respaldan junto al archivo original en directorios `*.backup.*/original`.

Por defecto, la shell y Hyprland se enlazan al repositorio: conserva el clon en su ubicación. Con `--copy` se copian; las configuraciones de aplicaciones siguen usando enlaces.

| Opción | Acción |
|---|---|
| `--deps` / `--no-deps` | Instalar u omitir paquetes |
| `--dotfiles` / `--no-dotfiles` | Instalar u omitir ajustes de aplicaciones |
| `--sddm` / `--no-sddm` | Instalar u omitir el tema de inicio de sesión |
| `--no-hypr` | No modificar la configuración de Hyprland |
| `--no-font` | Omitir la fuente |
| `--copy` | Copiar la shell y Hyprland |
| `--no-restart` | No reiniciar Quickshell explícitamente |
| `--lang es` / `--lang en` | Elegir idioma |

Para ver todas las opciones: `./install.sh --help`.

Después, configura tu equipo, inicia sesión en Hyprland y ejecuta `qs` si la shell aún no está activa. Para cambiar el gestor de inicio de sesión a SDDM hay que habilitarlo por separado.

### NixOS

El módulo opcional instala los paquetes y activa servicios; no enlaza los archivos de usuario:

```nix
imports = [
  /ruta/a/quickshell-dots/nixos/quickshell-desktop.nix
  # /ruta/a/quickshell-dots/nixos/quickshell-services.nix
];
```

Aplica la configuración con `sudo nixos-rebuild switch` y ejecuta `./install.sh --lang es` para configurar el usuario. El segundo módulo añade servicios de impresión y transmisión. El instalador también muestra una lista para configurar los paquetes manualmente.

## Configuración del equipo

Edita `~/.config/hypr/quickshell-host.lua` para monitores, teclado, cursor o GPU. El instalador conserva este archivo al actualizar; hay ejemplos en [quickshell-host.example.lua](../hypr/quickshell-host.example.lua).

```lua
hl.monitor({ output = "eDP-1", mode = "1920x1200@165", position = "0x0", scale = 1 })
hl.config({ input = { kb_layout = "latam" } })
```

Aplica los cambios con `hyprctl reload`. Los atajos y aplicaciones predeterminadas están en [hyprland.lua](../hypr/hyprland.lua).

Las configuraciones de aplicaciones están en [`dotfiles/`](../dotfiles/). Al usar enlaces, editarlas modifica el repositorio. Usa `--no-dotfiles` para omitirlas.

## Temas y fondos

Cambia el tema y el fondo desde el panel izquierdo. Los fondos se buscan en `~/Pictures/Wallpapers` por defecto.

Los temas incluidos son `forest-vermilion`, `aubergine-amber`, `midnight-lime`, `ocean-coral`, `sand-teal` y `pywal`. Los colores de Kitty y Yazi se generan en `~/.cache`; no edites esos archivos generados directamente.

Para regenerarlos:

```bash
./scripts/sync-theme-external.sh
```

### Pantalla de inicio SDDM

El tema se instala opcionalmente con `./install.sh --sddm`. En NixOS se usa el módulo de [`sddm-theme-quickshell/nixos.nix`](../sddm-theme-quickshell/nixos.nix). El instalador no cambia automáticamente el gestor de inicio de sesión.

Desde los ajustes de fondo puedes elegir una imagen o video para el inicio de sesión y usar la imagen de perfil. Esas acciones solicitan permisos de administrador.

## Atajos y comandos

| Atajo | Acción |
|---|---|
| `Super + Espacio` | Lanzador |
| `Super + A` / `Super + D` | Panel izquierdo / derecho |
| `Super + W` | Fondos de pantalla |
| `Super + X` | Calendario |
| `Super + V` | Alternar ventana flotante |
| `Super + M` | Bloquear pantalla |
| `Super + S` | Capturar una región |
| `Super + Shift + S` | Capturar pantalla completa |
| `Super + Enter` | Terminal |

También puedes controlar la shell mediante IPC:

```bash
qs ipc call shell toggleLauncher
qs ipc call shell toggleClipboard
qs ipc call shell toggleWifiPanel
qs ipc call shell toggleCapture
qs ipc call shell toggleRecord
qs ipc call shell restartShell
```

### Capturas y grabación

El panel derecho permite elegir pantalla, región o ventana para grabar. Las grabaciones se guardan en el directorio de videos configurado en el sistema; si no existe una ruta configurada, se usa `~/Videos`. Las capturas se abren en Swappy.

### Wi-Fi de demostración

Para mostrar redes ficticias durante una grabación, inicia la shell con `QS_WIFI_DEMO=1`. En ese modo los controles Wi-Fi son simulados. Vuelve a iniciarla sin la variable para recuperar los datos reales.

## Actualización

| Objetivo | Comando |
|---|---|
| Última versión estable | `./update.sh` |
| Versión concreta | `./update.sh --version TAG` |
| Rama de desarrollo | `./update.sh --dev` |

Guarda los cambios locales antes de actualizar. El actualizador requiere un clon limpio y una instalación registrada; la actualización estable se detiene si no hay una etiqueta estable publicada. Las versiones se descargan de `origin` sin verificar firmas, así que usa un remoto de confianza. Consulta los detalles en las [notas de la beta](beta.md).

## Desinstalación y recuperación

Cierra la shell y ejecuta:

```bash
./uninstall.sh --lang es
```

El asistente retira los enlaces registrados que todavía coincidan, archiva las copias y ofrece restaurar los originales. Conserva los datos, fondos, paquetes y el archivo de configuración del equipo. Para recuperar respaldos anteriores o archivos del sistema, consulta las [notas de la beta](beta.md).

## Estructura del repositorio

```text
bar/                  Barra y paneles desplegables
sidebar/              Paneles laterales y ajustes
launcher/             Lanzador de aplicaciones
services/             Estado y servicios de la shell
hypr/                 Configuración de Hyprland
dotfiles/             Configuración de aplicaciones
scripts/              Utilidades de instalación y escritorio
sddm-theme-quickshell/ Tema de inicio de sesión
nixos/                Módulos opcionales para NixOS
docs/                 Guías y pruebas
```

## Licencia

[MIT](../LICENSE)
