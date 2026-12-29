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

**En preparación para la primera beta.** Consulta el [borrador de notas](docs/beta.md) y el [plan de pruebas](docs/pruebas-release.md). La detección de una distribución no implica que se haya probado.

## Requisitos

Necesitas Linux con **Hyprland 0.56 o posterior compatible con configuración Lua**, Quickshell, Qt 6 con 5Compat y JetBrainsMono Nerd Font. Los scripts necesitan Bash, Python 3, utilidades GNU y Git para seleccionar versiones. El instalador detecta familias Arch, Debian/Ubuntu, Fedora, openSUSE y NixOS; la disponibilidad de paquetes depende de la versión y los repositorios de cada distribución. Puede ser necesario instalar Hyprland o Quickshell manualmente.

Para aprovechar todas las funciones se necesitan herramientas adicionales: PipeWire y `pactl` para audio, NetworkManager para Wi-Fi, BlueZ para Bluetooth, `cliphist` y `wl-clipboard` para el portapapeles, y herramientas de captura o grabación según la función. Consulta la [lista completa de dependencias](docs/guide.md#requirements).

## Instalación

Usa un clon de confianza fuera de `~/.config` y empieza en una VM o usuario de pruebas. Estos comandos instalan el código actual del clon, que puede ser de desarrollo.

```bash
git clone https://github.com/7omm1/quickshell-dots.git
cd quickshell-dots
./install.sh --lang es
```

El asistente ofrece instalar dependencias, la fuente, los archivos de aplicaciones y el tema SDDM; instala la configuración de Hyprland por defecto. Las operaciones del sistema pueden solicitar `sudo` o `pkexec`. Las configuraciones sustituidas se guardan junto al destino en directorios únicos `*.backup.*/original`. Por defecto la configuración se enlaza al repositorio: conserva el clon en su ubicación.

En Arch Linux, para preparar Git y después solicitar también las dependencias, los archivos de aplicaciones y el tema SDDM, puedes copiar estos comandos:

```bash
sudo pacman -S --needed git python
git clone https://github.com/7omm1/quickshell-dots.git
cd quickshell-dots
./install.sh --lang es --deps --dotfiles --sddm
```

Revisa los mensajes del instalador: algunos paquetes pueden no estar disponibles en los repositorios configurados, y Quickshell o una versión compatible de Hyprland pueden requerir instalación adicional. El instalador instala SDDM si falta y configura el tema, pero no cambia automáticamente el gestor de inicio de sesión. Si deseas usar SDDM, comprueba primero qué gestor tienes activo y, tras configurarlo, habilítalo con `sudo systemctl enable sddm`. Cierra la sesión actual y selecciona Hyprland en la pantalla de inicio. El botón **Cerrar sesión** del panel termina la sesión de Hyprland; si SDDM está activo, vuelve a su pantalla de inicio.

Edita `~/.config/hypr/quickshell-host.lua` para ajustar monitores, teclado y GPU. Después inicia sesión en Hyprland y ejecuta `qs` si aún no está funcionando. Para NixOS consulta las [instrucciones específicas](docs/guide.md#nixos).

```bash
./install.sh --help                         # Todas las opciones
./install.sh --lang es --no-deps --no-sddm # Sin paquetes ni tema de login
```

También puedes usar `--no-hypr`, `--no-dotfiles`, `--no-font`, `--no-restart` o `--copy`. La opción `--yes` acepta las preguntas automáticamente; revisa las opciones antes de usarla. `--copy` copia la shell en lugar de enlazarla: el actualizador recuerda ese modo para la shell. Las aplicaciones se enlazan incluso en modo copia.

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

## Versiones y actualizaciones

| Objetivo | Instalación | Actualización |
|---|---|---|
| Última estable publicada | `./install.sh --stable` | `./update.sh` o `./install.sh --update` |
| Versión exacta | `./install.sh --version TAG` | `./update.sh --version TAG` |
| Desarrollo | `./install.sh` desde la rama elegida | `./update.sh --dev` |

Las estables usan `vX.Y.Z`. Las betas como `v0.1.0-beta.1` solo se seleccionan por nombre exacto y deben existir en `origin`. **Hasta que haya una etiqueta estable, el canal estable se detiene**. Las versiones se ordenan numéricamente. El script comprueba que el objeto descargado coincida con el anunciado y deja el clon en HEAD separado. Confía en el remoto, sin verificar firmas. Revisa `git remote get-url origin` antes de instalar.

Guarda cualquier cambio local antes de seleccionar versión. El actualizador exige un clon limpio y una instalación registrada. Si vienes de una instalación antigua, revisa y ejecuta primero `./install.sh` con tus opciones, incluida `--copy` si corresponde. La actualización de versión solo avanza a un descendiente del commit actual o reaplica el mismo commit. Para salir de una versión fija hacia desarrollo, vuelve a una rama con seguimiento, por ejemplo con `git switch main`, antes de usar `--dev`.

Los enlaces reflejan inmediatamente el cambio del clon. El instalador y el actualizador instalan o actualizan Hyprland por defecto; `--no-hypr` lo omite. Se conserva `quickshell-host.lua` y se respaldan las configuraciones existentes. El actualizador omite paquetes, fuente y SDDM por defecto. `--no-restart` evita que el script reinicie la shell. Una recarga automática de Quickshell sigue siendo posible.

## Desinstalación y recuperación

Cierra la shell y ejecuta `./uninstall.sh --lang es` desde el mismo clon. El registro `${XDG_STATE_HOME:-$HOME/.local/state}/quickshell-dots/install.json` asocia cada destino con su original. Se retiran los enlaces registrados que aún coinciden y se archivan las copias, incluso con `--yes`. Si aceptas restaurar, se recuperan los originales registrados. Los respaldos antiguos sin registro se recuperan a mano. Se conservan el clon, los datos, los fondos, los ajustes por equipo, las fuentes, los paquetes y SDDM.

Para recuperación manual, límites de las alarmas y pruebas pendientes, consulta las [notas de la beta](docs/beta.md). Para configuración avanzada y dependencias opcionales, consulta la [guía completa](docs/guide.md).
