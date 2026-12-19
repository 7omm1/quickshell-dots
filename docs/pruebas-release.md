# Pruebas antes de una release

Registra para cada prueba: fecha, commit (`git rev-parse --short HEAD`), distribución y versión, GPU, versiones de Hyprland y Quickshell, resultado y pasos para reproducir cualquier error. Empieza en una máquina virtual o usuario de pruebas; no uses tu sesión principal para probar desinstalación o bloqueo. Una VM no sustituye las pruebas de GPU, audio, Bluetooth y varios monitores en hardware real.

## Instalación y recuperación

En una VM con instantánea, crea archivos de prueba en `~/.config/quickshell` y `~/.config/hypr/hyprland.lua`. Prueba:

1. Instalación interactiva con `./install.sh --lang es`, revisando cada pregunta. Comprueba que existan respaldos y que Hyprland y la shell arranquen.
2. En otra instantánea, ejecuta `./install.sh --lang es --no-deps --no-sddm --no-font --no-restart` con las dependencias ya disponibles. Repite con `--copy`.
3. Con la instalación por enlace y por copia, prueba `./update.sh --lang es --no-restart` (añade `--copy` para la instalación copiada). Verifica que los archivos instalados correspondan al commit actualizado. Con cambios locales en el clon, verifica que el actualizador se detenga sin modificarlos.
4. Ejecuta `./uninstall.sh --lang es`, revisa cada pregunta y comprueba que se restauren los respaldos elegidos y se conserven los archivos personales. Prueba `--yes` solo en una VM desechable: acepta también preguntas de eliminación.
5. Repite con red desconectada y dependencias faltantes. Documenta los mensajes y comprueba que no se pierdan configuraciones.

Repite como mínimo en las distribuciones que quieras declarar compatibles, empezando por Arch y NixOS, y después Debian/Ubuntu, Fedora y openSUSE si vas a anunciarlas. Registra también las versiones concretas de Hyprland y Quickshell.

## Datos y recordatorios

1. Crea, edita, completa y elimina tareas. Crea varios recordatorios con hora, repetición y colores distintos; cambia el tema y reinicia la shell. Verifica que los datos y colores persistan.
2. Haz cambios rápidos consecutivos y reinicia después de unos segundos; debe conservarse el último estado.
3. En un usuario de prueba, cierra la shell y guarda una copia de `~/.local/share/quickshell/todos.json` y `calendar_reminders.json` (o la ruta bajo `$XDG_DATA_HOME`). Introduce JSON inválido en uno, inicia la shell y comprueba que se avise del error y el archivo no se sobrescriba. Restaura la copia con la shell cerrada.
4. Programa alarmas para los próximos minutos. Comprueba las normales, de todo el día, repetidas, con la shell reiniciada y con el equipo suspendido al llegar la hora. **Limitación actual:** las alarmas solo se entregan dentro de los dos minutos siguientes a la hora y pueden repetirse tras reiniciar la shell durante ese intervalo; registra los resultados sin considerarlo comportamiento fiable aún.

## Escritorio y periféricos

- Comprueba el arranque, los paneles, lanzador, bandeja, atajos, notificaciones, portapapeles, captura y grabación. Repite tras reiniciar Hyprland.
- Prueba bloqueo y desbloqueo con contraseña correcta e incorrecta, suspensión, reconexión de pantalla y varios monitores. Hazlo en una sesión de prueba con acceso alternativo para recuperarla.
- En hardware real, prueba conectar y desconectar monitores, escalado y resoluciones distintas; audio y micrófono, Wi-Fi, Bluetooth, batería e impresoras disponibles.
- Desconecta la red y retira herramientas opcionales para comprobar mensajes y recuperación. Prueba temas claros y oscuros, contraste, textos largos, idioma y navegación por teclado.
- Revisa registros con `qs log` y anota mensajes y pasos de reproducción. No compartas contraseñas, tokens ni datos personales de los registros.

## Resultado de la release

Corrige primero pérdidas de datos, fallos de bloqueo y errores que impidan instalar o iniciar. Anota los problemas restantes en las notas de la versión, junto con las distribuciones y el hardware efectivamente probados. Marca como beta una versión que todavía no haya pasado esas pruebas.
