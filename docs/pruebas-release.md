# Pruebas antes de una release

Registra para cada prueba: fecha, commit (`git rev-parse --short HEAD`), distribución y versión, GPU, versiones de Hyprland y Quickshell, resultado y pasos para reproducir cualquier error. Empieza en una máquina virtual o usuario de pruebas; no uses tu sesión principal para probar desinstalación o bloqueo. Una VM no sustituye las pruebas de GPU, audio, Bluetooth y varios monitores en hardware real.

## Comprobaciones automáticas

Ejecuta `bash tests/check.sh` desde el clon con Bash, Git, Python 3, Node.js y herramientas GNU. El flujo de GitHub Actions lo ejecuta en Ubuntu en cada push o pull request y admite ejecución manual. Comprueba sintaxis, recurrencias en tres zonas horarias, escrituras interrumpidas, fallos de respaldo y el ciclo de instalación en directorios temporales. La prueba de Git simula el anuncio de etiquetas y usa un commit existente de un clon local. No publica ni crea etiquetas.

Si existe `qs`, se ejecuta además `bash tests/quickshell.sh` con servicios reales, interfaz fuera de pantalla, estado de escritorio simulado, audio y notificaciones sustituidos. Verifica escrituras rápidas, reintento tras fallo, reinicio y JSON dañado. Si ves `SKIP`, esa parte sigue pendiente en ese entorno. No equivale a probar una sesión completa.

## Instalación y recuperación

En una VM con instantánea, crea archivos de prueba en `~/.config/quickshell` y `~/.config/hypr/hyprland.lua`. Prueba:

1. Instalación interactiva con `./install.sh --lang es`, revisando cada pregunta. Comprueba que existan respaldos y que Hyprland y la shell arranquen.
2. En otra instantánea, ejecuta `./install.sh --lang es --no-deps --no-sddm --no-font --no-restart` con las dependencias ya disponibles. Repite con `--copy`.
3. Comprueba que `./update.sh --lang es --no-restart` se detenga si no hay estables. Prueba `--dev` en una rama con seguimiento y repite con cambios locales, archivos nuevos y sin red. Verifica que un fallo no inicie la instalación.
4. Cuando haya etiquetas en un remoto de pruebas autorizado, instala con `--stable` y `--version TAG`. Comprueba selección numérica, exclusión de betas, etiqueta anotada y ligera, HEAD separado y rechazo de una versión anterior al actualizar. Compara el SHA y los archivos instalados. Verifica las dos modalidades de instalación y la actualización de Hyprland copiado con `--hypr --copy`.
5. Ejecuta `./uninstall.sh --lang es` con y sin restauración. Repite con `--yes` en una VM desechable. Prueba varias reinstalaciones, enlaces rotos y ajenos, carpetas con espacios, copias editadas, registro inválido y respaldo ausente. Comprueba los originales de Quickshell, Hyprland, Yazi y Zsh, los datos personales y `quickshell-host.lua`.
6. Prueba dependencias faltantes, permisos insuficientes, disco lleno e interrupciones entre pasos. Comprueba recuperación manual. Prueba SDDM y sus respaldos por separado con una instantánea y acceso alternativo.

Repite como mínimo en las distribuciones que quieras declarar compatibles, empezando por Arch y NixOS, y después Debian/Ubuntu, Fedora y openSUSE si vas a anunciarlas. Registra también las versiones concretas de Hyprland y Quickshell.

## Datos y recordatorios

1. Crea, edita, completa y elimina tareas. Crea varios recordatorios con hora, repetición y colores distintos; cambia el tema y reinicia la shell. Verifica que los datos y colores persistan.
2. Haz cambios rápidos consecutivos y reinicia después de unos segundos; debe conservarse el último estado.
3. En un usuario de prueba, cierra la shell y guarda una copia de `~/.local/share/quickshell/todos.json` y `calendar_reminders.json` (o la ruta bajo `$XDG_DATA_HOME`). Introduce JSON inválido en uno, inicia la shell y comprueba que se avise del error y el archivo no se sobrescriba. Restaura la copia con la shell cerrada.
4. Programa alarmas normales y de todo el día (09:00), simultáneas, semanales, mensuales y anuales con intervalos. Prueba fin de mes, 29 de febrero y horario de verano. Editar el título no debe rearmar una entrega. Cambiar la hora a una posterior debe permitir la nueva entrega.
5. Suspende antes de la hora, despierta pasados varios minutos y repite cruzando medianoche. Comprueba la recuperación de las últimas 24 horas y la exclusión de alarmas más antiguas. Reinicia tras guardar el historial, también mientras hay una alarma pospuesta o en modo No molestar. Verifica sonido, panel y notificaciones al desactivarlo.
6. Conserva también `calendar_alarm_history.json`. Prueba errores de lectura y escritura por separado. Un historial ilegible debe conservarse y avisar. Al recuperar permisos de escritura, verifica el reintento y reinicia después del guardado. Prueba cerrar inmediatamente después de una alarma y registra posibles duplicados.

## Escritorio y periféricos

- Comprueba el arranque, los paneles, lanzador, bandeja, atajos, notificaciones, portapapeles, captura y grabación. Repite tras reiniciar Hyprland.
- Prueba bloqueo y desbloqueo con contraseña correcta e incorrecta, suspensión, reconexión de pantalla y varios monitores. Hazlo en una sesión de prueba con acceso alternativo para recuperarla.
- En hardware real, prueba conectar y desconectar monitores, escalado y resoluciones distintas; audio y micrófono, Wi-Fi, Bluetooth, batería e impresoras disponibles.
- Desconecta la red y retira herramientas opcionales para comprobar mensajes y recuperación. Prueba temas claros y oscuros, contraste, textos largos, idioma y navegación por teclado.
- Revisa registros con `qs log` y anota mensajes y pasos de reproducción. No compartas contraseñas, tokens ni datos personales de los registros.

## Resultado de la release

Corrige primero pérdidas de datos, fallos de bloqueo y errores que impidan instalar o iniciar. Anota los problemas restantes en las notas de la versión, junto con las distribuciones y el hardware efectivamente probados. Marca como beta una versión que todavía no haya pasado esas pruebas.
