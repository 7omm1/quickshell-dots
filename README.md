# Quickshell Dots

### Un escritorio Hyprland completo, personalizable y coherente.

Barra, paneles, lanzador, controles multimedia, portapapeles y pantalla de bloqueo reunidos en una interfaz construida con [Quickshell](https://quickshell.outfoxxed.me) y Qt 6.

![Vista del escritorio](assets/demo.gif)

[Ver el recorrido en vídeo](assets/shell-tour-165fps.mp4) · [Capturas y guía completa](docs/guide.md) · [Licencia MIT](LICENSE)

## Descubre el escritorio

- **Barra y paneles:** espacios de trabajo, bandeja, reloj, red, Bluetooth, batería, clima y recursos del sistema.
- **Todo a mano:** lanzador, historial de notificaciones, portapapeles con elementos fijados y controles de audio por aplicación.
- **Personalización:** temas, integración con pywal y colores compartidos con Kitty y Yazi; selector de fondos y tema SDDM a juego.
- **Herramientas integradas:** capturas, grabación de pantalla, impresoras, accesibilidad, proyección y controles de sesión.
- **Configuración incluida:** Hyprland y ajustes para aplicaciones como Kitty, Wofi, Neovim, Zsh, Yazi, Cava y Btop.

| Escritorio | Lanzador |
|:---:|:---:|
| ![Escritorio](assets/screenshots/desktop.png) | ![Lanzador](assets/screenshots/launcher.png) |

## Requisitos

Necesitas Linux con **Hyprland 0.56 o posterior compatible con configuración Lua**, Quickshell, Qt 6 con 5Compat y JetBrainsMono Nerd Font. Git es necesario para clonar y actualizar. El instalador detecta familias Arch, Debian/Ubuntu, Fedora, openSUSE y NixOS; la disponibilidad de paquetes depende de la versión y los repositorios de cada distribución. Puede ser necesario instalar Hyprland o Quickshell manualmente.

Para aprovechar todas las funciones se necesitan herramientas adicionales: PipeWire y `pactl` para audio, NetworkManager para Wi-Fi, BlueZ para Bluetooth, `cliphist` y `wl-clipboard` para el portapapeles, y herramientas de captura o grabación según la función. Consulta la [lista completa de dependencias](docs/guide.md#requirements).

## Instalación

```bash
git clone https://github.com/7omm1/quickshell-dots.git
cd quickshell-dots
./install.sh --lang es
```

El asistente ofrece instalar dependencias, la fuente, la configuración de Hyprland, los archivos de aplicaciones y el tema SDDM. Las operaciones del sistema pueden solicitar `sudo` o `pkexec`. Los archivos existentes que se sustituyen se respaldan con un sufijo de fecha. Por defecto la configuración se enlaza al repositorio: conserva el clon en su ubicación.

Edita `~/.config/hypr/quickshell-host.lua` para ajustar monitores, teclado y GPU. Después inicia sesión en Hyprland y ejecuta `qs` si aún no está funcionando. Para NixOS consulta las [instrucciones específicas](docs/guide.md#nixos).

```bash
./install.sh --help                         # Todas las opciones
./install.sh --lang es --no-deps --no-sddm # Sin paquetes ni tema de login
```

También puedes usar `--no-hypr`, `--no-dotfiles`, `--no-font`, `--no-restart` o `--copy`. La opción `--yes` acepta las preguntas automáticamente; revisa las opciones antes de usarla. `--copy` copia la shell en lugar de enlazarla: vuelve a usar esa opción al actualizar una instalación copiada.

## Atajos principales

| Atajo | Acción |
|---|---|
| `Super + Espacio` | Lanzador |
| `Super + A` / `Super + D` | Panel izquierdo / derecho |
| `Super + V` | Historial del portapapeles |
| `Super + W` | Fondos de pantalla |
| `Super + X` | Calendario |
| `Super + M` | Bloquear pantalla |
| `Super + S` | Capturar una región |

Los fondos se buscan en `~/Pictures/Wallpapers` de forma predeterminada. Cambia el tema desde el panel izquierdo.

## Actualizar y desinstalar

```bash
./update.sh --lang es
./uninstall.sh --lang es
```

El actualizador exige un árbol Git limpio y descarga con `git pull --ff-only`; guarda o confirma tus cambios locales antes de ejecutarlo. Después vuelve a enlazar los archivos de aplicaciones y reinicia la shell si está activa. Usa `--no-restart` para evitar el reinicio, o `--copy` si instalaste mediante copia. La actualización no instala dependencias ni actualiza Hyprland o SDDM por defecto; usa las opciones explícitas de `install.sh` cuando las necesites. La desinstalación ofrece retirar los enlaces y restaurar respaldos; revisa sus preguntas antes de continuar.

Para configuración avanzada, dependencias opcionales y resolución de problemas, consulta la [guía completa](docs/guide.md).
