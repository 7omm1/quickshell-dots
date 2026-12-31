# Revisión del shell

La revisión inicial del 30 de diciembre de 2026 abarcó 25 520 líneas de QML. Los puntos 1, 2 y 3 están implementados y probados en un entorno aislado. Queda la validación en equipo real.

## 1. Conectividad y privacidad

**Estado del 30 de diciembre de 2026.** Se implementaron los cuatro cambios. Queda pendiente la validación con hardware Wi-Fi y una sesión de Hyprland.

### Perfiles y contraseñas Wi-Fi

- **Reconexión.** El [escaneo con libnm](../scripts/wifi.py#L71) obtiene los puntos de acceso y perfiles compatibles directamente de NetworkManager. Si hay varios perfiles para la misma red, se prioriza la preferencia de autoconexión, después la última conexión y finalmente el UUID. La reconexión usa el UUID seleccionado.
- **Cambio de clave.** La [activación](../scripts/wifi.py#L138) prueba la clave nueva en una conexión temporal con un UUID distinto. Para un perfil existente se copian sus ajustes, incluidos IP y DNS. El perfil original se actualiza únicamente tras la activación correcta, con «Recordar contraseña» habilitado y si sigue en la misma versión.
- **Privacidad.** El [panel](../bar/WifiPanel.qml) entrega la clave por la entrada estándar del [proceso auxiliar](../services/System.qml#L311). El shell ya no escribe claves en JSON ni las pasa como argumentos de comandos. NetworkManager gestiona la persistencia. Desmarcar «Recordar contraseña» mantiene la clave nueva solo durante la conexión y conserva cualquier perfil anterior.
- **Caracteres especiales.** Los SSID se leen de campos estructurados. Se respetan los espacios iniciales y finales de nombres y claves, además de los dos puntos, las barras invertidas y el carácter `|`. Las redes con SSID que no se pueda decodificar como UTF-8 se omiten.
- **Límites.** El formulario admite claves personales WPA-PSK y SAE. Las redes empresariales requieren un perfil configurado en NetworkManager. Si el secreto pertenece a un agente externo, el perfil tiene cambios pendientes o libnm no ofrece control de versión, la sesión con la nueva clave permanece temporal y el panel lo indica.

El auxiliar requiere Python 3, PyGObject y la interfaz de introspección NM 1.0 de libnm. El instalador y el módulo NixOS incluyen las dependencias. Para comprobarlas desde la raíz del repositorio se puede ejecutar `"${QS_WIFI_PYTHON:-python3}" scripts/wifi.py check`.

### Archivo de contraseñas anterior

Al iniciar el servicio y después de conectar, el [verificador](../scripts/wifi.py#L195) compara las entradas de `${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/wifi-passwords.json` con los secretos de perfiles persistentes. Solo retira el archivo si puede confirmar todas las claves y el archivo sigue intacto. Si falta un perfil, una clave difiere o se deniega el acceso, el archivo puede seguir conteniendo claves en texto plano. El shell no lo usa para autenticar ni sobrescribe perfiles a partir de sus datos.

### VPN

El [estado de la VPN](../services/System.qml#L61) ya no consulta `/tmp/quickshell-vpn-preview`. La demostración se habilita explícitamente al iniciar Quickshell con `QS_VPN_DEMO=1`. La barra indica «DEMO» y el [panel](../bar/VpnPanel.qml) muestra «VPN · Demostración». Una conexión real tiene preferencia y el modo de demostración nunca activa `vpnActive`.

### Verificación

- [Pruebas de Wi-Fi](../tests/wifi.py). Usan perfiles libnm en memoria y simulan las operaciones de red. Cubren selección por UUID, caracteres especiales, errores de autenticación, persistencia opcional, secretos administrados por agentes y retirada del archivo antiguo.
- [Prueba de Quickshell](../tests/connectivity.sh). Ejecuta System.qml sin pantalla con un auxiliar simulado. Comprueba la entrada estándar, la opción de recordar y la separación entre demostración y VPN activa.
- **Pendiente en equipo real.** Probar una clave incorrecta con DNS personalizado, reconectar después de cerrar sesión, comprobar la caducidad de la conexión temporal y verificar el indicador al conectar y desconectar una VPN. Revisar foco, Escape, bordes y transiciones del panel en las escalas disponibles.

## 2. Rendimiento en reposo

Los temporizadores de [System](../services/System.qml), [ResourceSampler](../services/ResourceSampler.qml) y [UIState](../services/UIState.qml) tienen las siguientes frecuencias en reposo.

| Consulta | Intervalo normal | Activaciones por minuto, aprox. |
|---|---:|---:|
| Brillo (respaldo con dispositivo) | 2 s | 30 |
| Estadísticas del sistema | Según la métrica | 53 |
| Teclado, red y VPN (respaldo compartido) | 60 s | 1 |
| Perfil energético | 4 s | 15 |
| Luz nocturna (respaldo) | 30 s | 2 |
| Grabación (respaldo) | 30 s | 2 |
| Información estática | 60 s | 1 |
| Estado de pantallas en Hyprland | 10 s | 6 |
| **Total** | | **110** |

La estimación inicial era de 304 activaciones por minuto. El cálculo suma los temporizadores recurrentes de estas consultas en el perfil normal, con paneles cerrados y pantalla encendida. Excluye el inicio, los eventos, las animaciones y los reintentos por fallos. Separar las métricas aumenta el número de temporizadores frente a la consulta conjunta, pero evita lanzar todo el grupo de procesos en cada muestra. Las activaciones no equivalen a procesos iniciados ni miden consumo de energía.

### Sustituir consultas periódicas por eventos

- **Audio — implementado.** La barra y [System.qml](../services/System.qml) usan volumen y silencio de [Audio.qml](../services/Audio.qml), respaldado por PipeWire. Se retiraron las dos consultas periódicas de `pactl`; el OSD agrupa los cambios simultáneos y no muestra un aviso al cambiar de salida. La prueba aislada de [conectividad](../tests/connectivity.sh) cubre cambios externos, silencio, controles locales y cambio de dispositivo. Queda pendiente comprobarlos con dispositivos PipeWire reales.
- **Brillo — implementado.** `brightnessctl -m` identifica el dispositivo y su máximo. [System.qml](../services/System.qml) vigila y relee `brightness` en sysfs sin crear procesos cada vez. El respaldo se ejecuta cada 2 s, cada 5 s en ahorro y cada 30 s si falta el dispositivo. La [prueba aislada](../tests/connectivity.sh) comprueba el arranque sin OSD y un cambio externo de un punto porcentual en un archivo simulado. Falta confirmar qué cambios notifica el controlador físico.
- **Voz — implementado.** [UIState.qml](../services/UIState.qml) vigila con `FileView` el archivo de estado y actualiza las bandas al recibir cambios, sin recargarlo cada 120 ms. Un temporizador de una sola activación apaga el indicador si la información de escucha caduca. La [prueba aislada](../tests/voice.sh) cubre la creación inicial, reemplazos atómicos, expiración, recuperación y eliminación del archivo. Queda pendiente comprobar la animación durante el dictado real.
- **Teclado y red — implementado.** [System.qml](../services/System.qml) consulta el teclado al inicio, al cambiar la distribución, al recargar Hyprland y al cambiar el monitor enfocado. `nmcli monitor` e `ip monitor link` actualizan red y VPN, con reintento tras 5 s y respaldo compartido con teclado cada minuto. Los contadores VPN se refrescan cada 2,5 s con el panel abierto. La [prueba aislada](../tests/connectivity.sh) simula un cambio de distribución, conexión Wi-Fi y reconexión del monitor de NetworkManager con Ethernet. Queda probar los eventos reales del compositor y de túneles VPN.
- **Grabación — implementado.** [UIState.qml](../services/UIState.qml) vigila `qs-record-process` con `FileView` y valida la sesión mediante [record.sh](../scripts/record.sh) al iniciar, al cambiar el archivo y cada 30 s como respaldo. Si el proceso muere sin limpiar el archivo, el indicador puede tardar hasta 30 s en apagarse. La [prueba aislada](../tests/recording.sh) usa el script real con un grabador simulado y cubre una sesión previa, inicio local y externo, parada y fallo de arranque. Falta probar la captura real de pantalla, región y ventana en Hyprland.
- **Luz nocturna — implementado.** [UIState.qml](../services/UIState.qml) comprueba el estado inicial y los cambios locales, observa la salida del proceso que inicia y comprueba cada 30 s los cambios externos. La [prueba aislada](../tests/night-light.sh) simula una sesión existente, apagado, encendido y salida espontánea. Falta validar la temperatura en Hyprland.

### Adaptar las estadísticas a lo que está visible

**Implementado.** [ResourceSampler.qml](../services/ResourceSampler.qml) lee CPU, memoria y tráfico directamente desde `/proc`. Consulta la batería y las zonas térmicas de sysfs por separado, usa `df` para la raíz y conserva el [auxiliar de GPU](../scripts/gpu-stats.sh). [System.qml](../services/System.qml) mantiene su interfaz pública y gestiona las alertas de batería.

La pestaña Sistema de la barra izquierda acelera CPU, RAM, GPU, temperatura y disco. La página Sistema de ajustes acelera también batería y tráfico. El panel de batería acelera solo la batería. La cápsula conserva su lectura cada 15 s al cerrar el panel. La [prueba de recursos](../tests/resources.sh) combina lecturas reales de `/proc` y disco con sensores y GPU simulados.

| Métrica | Panel cerrado | Panel abierto |
|---|---:|---:|
| CPU | 5 s | 1 s |
| RAM | 10 s | 2 s |
| GPU | 15 s | 2 s |
| Temperatura | 10 s | 3 s |
| Almacenamiento | 60 s | 10 s |
| Batería | 15 s | 5 s |
| Velocidad de red | 3 s | 1 s |

### Bloqueo, apagado de pantallas y reanudación

**Implementado.** En ahorro energético se duplican los intervalos de las métricas salvo el de batería. Con la sesión bloqueada se usan los intervalos de ahorro de panel cerrado y se pausan las animaciones y consultas de geometría de la barra. [LockView.qml](../sidebar/LockView.qml) conserva el formulario de desbloqueo y reduce la frecuencia de sus dos animaciones de fondo.

[System.qml](../services/System.qml) comprueba los monitores de Hyprland cada 10 s y al recibir eventos de pantalla. Solo suspende las métricas no esenciales y las animaciones de bloqueo cuando todas las salidas físicas habilitadas informan que están apagadas. Mantiene la batería cada 15 s, el bloqueo, las alarmas y los avisos críticos. Al volver la imagen, desbloquear o detectar un salto de tiempo tras una suspensión, refresca los datos. La [prueba aislada](../tests/resources.sh) cubre los ritmos de CPU, el bloqueo, varias salidas, la pausa y la reanudación simulados. Queda verificar DPMS, suspensión, desbloqueo y alertas reales en Hyprland.

### Verificación del punto 2

La suite [tests/check.sh](../tests/check.sh) terminó con código 0 el 31 de diciembre de 2026. El analizador de Qt aceptó los archivos QML modificados. La carga del shell completo sin pantalla quedó limitada por la falta de un backend para `PanelWindow`.

Comparación exploratoria de [System.qml](../services/System.qml) frente a `c8928ba` en Quickshell sin interfaz gráfica, con el mismo perfil equilibrado y servicios de escritorio simulados. Se tomó una muestra de 6,8 s por escenario y versión. La CPU incluye el proceso y los hijos ya terminados, como porcentaje de un núcleo. La memoria residente corresponde solo a Quickshell al final de cada muestra.

| Escenario | CPU anterior → actual | Memoria residente anterior → actual | Invocaciones observadas antes → ahora |
|---|---:|---:|---:|
| Reposo | 6,03 % → 0,29 % | 77,3 → 89,4 MiB | 42 → 1 |
| Pestaña Sistema activa | 7,50 % → 1,03 % | 77,2 → 89,8 MiB | 42 → 7 |

Se contaron invocaciones de `bash`, `nmcli`, `ip`, `brightnessctl`, `hyprctl` y `df` mediante envoltorios de prueba. Estos añaden coste a cada llamada. El aumento de memoria de unos 12 MiB y la reducción de CPU necesitan confirmación con el shell completo. Falta medir energía, latencia y consumo sostenido antes y después de suspender con los mismos monitores.

## 3. Reutilización de componentes

### Estado de los paneles de la barra

**Implementado.** [BarPanelState.qml](../services/BarPanelState.qml) centraliza la selección mediante `UIState.barPanel` y las operaciones `show()`, `hide()` y `toggle()`. Los cinco singletons mantienen sus nombres y especifican su `panelId`. Batería usa las mismas coordenadas que los demás. Se retiraron `panelTop`, `panelX`, `panelW` y `panelH` tras confirmar que solo las escribía [BarPopout.qml](../bar/BarPopout.qml) y ningún componente las leía. La [prueba de paneles](../tests/bar-panels.sh) comprueba selección exclusiva, cambio de panel y cierre sin afectar a otro panel activo.

### Posición de las cápsulas

**Implementado.** [CapsuleGeometry.qml](../bar/CapsuleGeometry.qml) sigue el elemento y sus contenedores hasta el contenido de la ventana. Usa los márgenes reales de la barra y conserva el centro durante la deformación al pulsar. [PanelIcon](../bar/PanelIcon.qml), [VolumeCapsule](../bar/VolumeCapsule.qml) y el tanque de [BatteryCapsule](../bar/BatteryCapsule.qml) usan este componente. Cada pantalla consulta su propio centro en lugar de compartir la última posición publicada. Se retiraron los temporizadores de 250 ms.

La [prueba de paneles](../tests/bar-panels.sh) cubre cambios de tamaño, márgenes, desplazamiento de contenedores, cambio de padre y dos monitores simulados. También comprueba el movimiento de la cápsula al variar el ancho de la bandeja y retirar una tarea, y simula la entrada y salida del puntero mediante las funciones de UIState. Pasó sin pantalla a escalas 1×, 1,5× y 2×. La suite completa [tests/check.sh](../tests/check.sh) terminó con código 0.

Al cambiar de panel, [BarPopout.qml](../bar/BarPopout.qml) anima el centro horizontal, el ancho y el alto con la misma curva de 280 ms. La [prueba de transición](../tests/bar-transition.sh) reproduce el salto horizontal de la versión anterior y verifica las posiciones intermedias, la inversión del movimiento antes de terminar y el cierre. Pasó sin pantalla a escalas 1×, 1,5× y 2×.

Se conservaron `Page`, [ScreenFrame.qml](../bar/ScreenFrame.qml) y [DropReveal.qml](../sidebar/DropReveal.qml). Queda verificar en Hyprland la alineación, las esquinas, el desenfoque, la sombra y los bordes sobre fondos claros y oscuros en las escalas disponibles. Probar apertura, cierre, redimensionamiento, cambio de panel, puntero, foco, Escape y clics externos.

### Recarga de Quickshell

La sesión de Hyprland rechazó las recargas que declaraban `NetworkMonitor` y `PanelTransition` dentro de sus componentes. Se movieron a [NetworkMonitor.qml](../services/NetworkMonitor.qml) y [PanelTransition.qml](../bar/PanelTransition.qml). [Clock.qml](../services/Clock.qml) conserva el último instante válido durante la recarga. El registro de la instancia activa confirmó la carga de la configuración actualizada.

### Código sin uso

**Retirado.** No se encontraron referencias a `CursorPos.qml` en el código. En una prueba aislada de 700 ms con `hyprctl` simulado, usar los cinco estados de panel no produjo consultas de cursor. Al acceder expresamente a `CursorPos.x`, el control produjo ocho consultas. Se eliminó el singleton sin atribuirle consumo en reposo.

## 4. Organización del código

| Archivo | Líneas en la revisión inicial | División propuesta |
|---|---:|---|
| [System.qml](../services/System.qml) | 891 | Red, Bluetooth, brillo, batería, perfiles de energía, estadísticas y teclado |
| [MediaPlayerFull.qml](../sidebar/MediaPlayerFull.qml) | 2557 | Controles, portada, línea de tiempo, proveedor de letras, vista de letras y karaoke |
| [Bar.qml](../bar/Bar.qml) | 1437 | Grupos de indicadores y controles compartidos |
| [LeftSidebar.qml](../sidebar/LeftSidebar.qml) | 1372 | Contenido de cada pestaña y navegación |
| [LockView.qml](../sidebar/LockView.qml) | 1045 | Presentación y controles de entrada, preservando el ciclo de bloqueo |
| [ReminderPanel.qml](../sidebar/ReminderPanel.qml) | 836 | Lista y edición de recordatorios |
| [RightSidebar.qml](../sidebar/RightSidebar.qml) | 717 | Grupos de controles rápidos |
| [WifiPanel.qml](../bar/WifiPanel.qml) | 623 | Lista de redes y formulario de autenticación |

Migrar una responsabilidad por vez. Mantener inicialmente la interfaz pública de System para que los consumidores puedan cambiar de forma gradual. Separar también la grabación y la actividad de voz de UIState.

## 5. Funciones propuestas

- **Configuración.** Ampliar los ajustes de módulos y orden de la barra, transparencia, animaciones, demora de apertura al pasar el puntero, frecuencia de actualización, umbrales de batería y preferencias por monitor.
- **Diagnóstico.** Añadir el comando IPC `qs ipc call shell diagnostics` para consultar dependencias, versiones de Qt y Quickshell, servicios, procesos, temporizadores y errores recientes. Excluir secretos y contenido del portapapeles.
- **Privacidad del portapapeles.** Permitir pausar la captura, definir caducidad y límites, respetar contenido marcado como sensible y ofrecer limpieza al bloquear la sesión. Definir expresamente qué ocurre con los elementos fijados.
- **Accesibilidad.** Completar la navegación por teclado, hacer visible el foco y añadir movimiento reducido, escala de texto, contraste elevado y nombres accesibles para los controles con iconos.

## 6. Orden de trabajo y verificación

1. **Implementado.** Gestión de perfiles y secretos Wi-Fi y separación del modo de demostración VPN. Falta la prueba en equipo real.
2. **Implementado.** Seguimiento por eventos, estadísticas adaptativas y ahorro durante el bloqueo y el apagado de pantallas. Falta la validación en equipo real.
3. **Implementado.** Estado y geometría compartidos de los paneles de la barra. Falta la comprobación visual e interactiva en Hyprland.
4. **Implementado en el punto 2.** Separación de las estadísticas y actualización adaptativa.
5. Dividir progresivamente System, el reproductor y las barras laterales.
6. Ampliar configuración, privacidad, accesibilidad y diagnóstico.

Acompañar cada cambio con pruebas de regresión. Comparar CPU, memoria, procesos iniciados y latencia de respuesta antes y después, con el mismo perfil energético y los mismos monitores. Repetir en reposo, con paneles abiertos y tras suspender y reanudar la sesión.

### Resultado de la revisión inicial

La suite [tests/check.sh](../tests/check.sh) terminó con código 0. Incluyó alarmas en tres zonas horarias, almacenamiento, recuperación, reversión de cambios, ciclo de vida y karaoke. Consultar también el [plan de pruebas de lanzamiento](pruebas-release.md).

Quickshell advirtió que se compiló con Qt 6.12.0 y que el entorno utilizaba Qt 6.12.1. Conviene alinear las versiones antes de investigar fallos de estabilidad. Las pruebas aisladas también mostraron limitaciones de IPC, D-Bus y contexto gráfico. Quedan pendientes las mediciones de consumo y las comprobaciones visuales e interactivas en Hyprland.
