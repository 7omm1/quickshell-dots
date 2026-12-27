# Quickshell Dots · borrador de la primera beta

**Versión propuesta `v0.1.0-beta.1` · sin publicar.** No hay una matriz de distribuciones ni dispositivos validados. Pruébala en una VM o cuenta de prueba con una vía alternativa de acceso.

## Qué cambia

- El calendario recupera alarmas recientes tras suspensión o reinicio. Conserva la lista existente y guarda las entregas, las alarmas pospuestas y los avisos pendientes de No molestar en un archivo separado.
- El instalador registra los originales de Quickshell, Hyprland y las aplicaciones. Las actualizaciones conservan el modo de instalación de la shell. Al desinstalar, las copias se archivan con sus cambios locales.
- El canal estable selecciona la versión numérica más alta de `origin` con formato `vX.Y.Z`. Una beta exige su etiqueta exacta. El canal de desarrollo se activa explícitamente con `./update.sh --dev`.

## Probar la beta cuando esté publicada

Comprueba el origen y el commit anunciado antes de ejecutar el instalador. Usa un clon limpio separado de tu configuración. El ejemplo omite paquetes, fuente, personalización de aplicaciones, Hyprland, SDDM y reinicio.

```bash
git clone https://github.com/7omm1/quickshell-dots.git
cd quickshell-dots
./install.sh --version v0.1.0-beta.1 --lang es --no-deps --no-font --no-dotfiles --no-hypr --no-sddm --no-restart
git rev-parse HEAD
```

Para otra beta, indica su etiqueta con `./update.sh --version TAG`. Para pasar a estable, usa `./update.sh` cuando haya una estable descendiente del commit instalado. Si falla la instalación tras cambiar de revisión, el clon y sus enlaces pueden apuntar ya a la nueva revisión. Revisa `git status` y el registro de instalación antes de reintentar. Para volver atrás, conserva tus cambios y usa un clon separado de la versión anterior con una copia de tus datos compatible.

## Datos y alarmas

Con la shell cerrada, guarda una copia de `${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/`, incluidos `todos.json`, `calendar_reminders.json` y, si existe, `calendar_alarm_history.json`. No hace falta convertir los recordatorios. La primera apertura puede avisar de eventos de las últimas 24 horas que la versión anterior ya hubiera mostrado, porque no guardaba ese historial.

- Cada entrega se identifica por recordatorio, fecha local y hora. Las alarmas de todo el día usan las 09:00. Se omiten fechas inexistentes, por ejemplo el 31 de abril. Las altas y cambios de programación cuentan desde el minuto de la edición.
- Al arrancar o reanudar, se consideran todos los vencimientos de las últimas 24 horas. El historial se depura tras siete días. Posponer retrasa el aviso diez minutos. Al salir de No molestar se notifican los avisos retenidos. No se despierta el equipo.
- Si falla una escritura se avisa y se reintenta cada cinco segundos con el estado más reciente. Un archivo ilegible queda protegido. Si es el historial, las alarmas siguen funcionando en memoria. Cierra la shell, guarda el archivo defectuoso aparte, revisa permisos y restaura una copia válida antes de volver a abrirla.
- No se garantiza una entrega única ante cierre abrupto durante el guardado, historial inaccesible, varias instancias simultáneas o cambios extremos del reloj. El registro indica que la shell procesó el aviso. No confirma que se haya oído o visto.

## Recuperación de la configuración

Conserva el clon en su ruta y usa el mismo usuario y las mismas variables XDG. Antes de cambiar de versión, guarda también `${XDG_STATE_HOME:-$HOME/.local/state}/quickshell-dots/install.json` si existe. Cada destino tiene su propio respaldo en `<destino>.backup.<fecha>.<sufijo>/original`. Las copias intermedias pueden ocupar espacio.

1. Cierra la shell y usa `./uninstall.sh --lang es`. Si aceptas la restauración, se usa la ruta exacta registrada para cada original. Los destinos reemplazados por el usuario quedan intactos si ya no coinciden. Si un respaldo registrado falta, revisa el error antes de continuar.
2. Si tienes un respaldo antiguo sin registro, inspecciónalo y comprueba su procedencia. Mueve el destino actual a otra ruta libre y devuelve el original a su ruta exacta, sin seguir enlaces ni fusionar directorios. Conserva los respaldos hasta comprobar el siguiente inicio.
3. Los cambios se aplican por archivo o directorio. Una interrupción puede dejar una instalación parcial. La desinstalación conserva fuentes, iconos generados, enlaces auxiliares en `~/.local/bin`, paquetes, ajustes del equipo y cambios de sistema.
4. Si instalaste SDDM, revisa las copias `*.backup.*/original` y el estado anterior del gestor de inicio de sesión antes de modificarlo. Comprueba `/usr/share/sddm/themes/quickshell`, `/etc/sddm.conf.d/{quickshell,91-quickshell-status}.conf`, el avatar en `/var/lib/quickshell-sddm/` y las unidades `quickshell-sddm-status.{service,timer}` en `/etc/systemd/system/`. Restaura los archivos y el estado previo del temporizador con acceso alternativo. En NixOS revisa el módulo y la generación anterior.

## Estado de verificación

En el árbol de trabajo se ejecutaron pruebas locales de calendario, instalación y recuperación aisladas y servicios de Quickshell sin interfaz visible. Se simularon las etiquetas remotas y los fallos de almacenamiento. No se ha validado una descarga de la beta publicada ni una ejecución de GitHub Actions. Quedan pendientes las [pruebas manuales](pruebas-release.md), incluidas instalación con privilegios, suspensión real, bloqueo y recuperación, audio, Bluetooth, red, GPU y varias pantallas.
