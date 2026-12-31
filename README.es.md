<h1 align="center">quickshell-dotfiles</h1>

<p align="center">Un escritorio para Hyprland, hecho a tu manera.</p>

<p align="center"><a href="README.md">English</a> · Español</p>

https://github.com/user-attachments/assets/2d8a7d0f-96b4-4bf5-a03e-4edaaf9fd096

## El escritorio

- **Barra:** espacios de trabajo, aplicaciones, bandeja y controles rápidos.
- **Paneles:** sistema, música, clima, fondos, traductor y ajustes rápidos.
- **Herramientas:** lanzador, notificaciones, portapapeles, capturas y grabación.
- **Personalización:** temas, colores con pywal y pantalla de bloqueo.
- **Configuración incluida:** Hyprland, Kitty, Neovim, Zsh, Yazi, Cava y Btop.

> [!NOTE]
> En preparación para la primera beta. Consulta el [plan de pruebas](docs/pruebas-release.md).

## Karaoke

En el panel de música, pulsa el micrófono. El icono junto al micrófono abre la pantalla completa y Escape vuelve al panel. En pantalla completa, `Ctrl+M` alterna entre **Económico** (sin análisis automático), **Inteligente** (predeterminado, comprueba letras estimadas o de fuentes menos precisas) y **Precisión** (intenta analizar también letras sincronizadas y transcribir pistas sin letra). El análisis necesita un archivo local o una URL compatible con yt-dlp. La primera vez puede descargar modelos y tardar varios minutos.

- Pulsa un verso para saltar a él. Haz clic derecho cuando empieces a oírlo para calibrar la letra. En pantalla completa, `Ctrl+0` restablece el ajuste.
- En pantalla completa, `Ctrl+Shift+C` captura 18 segundos y calibra una letra existente durante una estrofa a velocidad normal. Usa `pactl` y `parec` con PipeWire-Pulse y requiere una única salida identificable de la aplicación. Procesa la muestra localmente en un archivo temporal. Una pausa o un salto durante la captura cancela el ajuste.
- En pantalla completa, `Ctrl+L` inicia o cancela la alineación.
- En pantalla completa, `Ctrl+Shift+T` envía los versos al servicio de traducción de `translate-shell` para mostrarlos en español. `Ctrl+Shift+I` exporta una copia WAV de un archivo local a `~/Music/Karaoke` mediante Demucs.
- La caché local conserva hasta 250 versiones con sus ajustes. En pantalla completa, `Ctrl+R` repite la consulta de letras.

Para activar la alineación, ejecuta `bash scripts/setup-lyrics-align.sh` con Nix o con `uv`, `ffmpeg` y `ffprobe`. Para instalar el separador de voces opcional usa `uv tool install --python 3.11 --torch-backend cpu demucs --with numpy --with 'torch<2.9' --with 'torchaudio<2.9'`.

## Requisitos

- [Hyprland 0.56+](https://hyprland.org) (configuración Lua)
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
- `swww` o `awww`
- `mpvpaper`
- `translate-shell`

## Instalación

Clona el repositorio fuera de `~/.config` y ejecuta el instalador:

```bash
git clone https://github.com/7omm1/quickshell-dots.git
cd quickshell-dots
./install.sh --lang es
```

El asistente configura la shell y Hyprland, y ofrece instalar dependencias, fuente, configuraciones de aplicaciones y tema SDDM. Conserva el clon: por defecto se usan enlaces simbólicos. Se respaldan las configuraciones reemplazadas.

### NixOS

Declara Hyprland y las dependencias en tu configuración de NixOS. El instalador muestra una lista de paquetes y ofrece instalar Quickshell en tu perfil. Consulta la [guía de NixOS](docs/guide.es.md#nixos).

Tras instalar, ajusta monitores, teclado y GPU en `~/.config/hypr/quickshell-host.lua`, inicia sesión en Hyprland y ejecuta `qs` si es necesario.

```bash
./install.sh --help  # Opciones de instalación
```

## Atajos

| Atajo | Acción |
|---|---|
| `Super + Espacio` | Lanzador |
| `Super + A` / `Super + D` | Panel izquierdo / derecho |
| `Super + W` | Fondos de pantalla |
| `Super + X` | Calendario |
| `Super + V` | Alternar ventana flotante |
| `Super + M` | Bloquear pantalla |
| `Super + S` | Capturar una región |

Los fondos se buscan en `~/Pictures/Wallpapers` por defecto.

## Actualización

| Objetivo | Comando |
|---|---|
| Última versión estable | `./update.sh` |
| Versión concreta | `./update.sh --version TAG` |
| Desarrollo | `./update.sh --dev` |

Guarda tus cambios locales antes de actualizar. El canal estable requiere una etiqueta estable publicada. Consulta las [notas de la beta](docs/beta.md) para más detalles.

## Desinstalación

```bash
./uninstall.sh --lang es
```

El asistente ofrece restaurar las configuraciones respaldadas. Consulta la [guía completa](docs/guide.es.md) para configuración y recuperación.

## Licencia

Este proyecto se distribuye bajo la [licencia MIT](LICENSE).
