"""Read desktop settings and perform the actions exposed by Ajustes."""

import configparser
from contextlib import contextmanager
import fcntl
import grp
import json
import os
from pathlib import Path
import pwd
import re
import shutil
import shlex
import subprocess
import sys
import tempfile
import time
from urllib.parse import urlsplit
from uuid import uuid4

HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "quickshell"
USER = pwd.getpwuid(os.getuid()).pw_name
PROXY = CONFIG / "environment.d/70-quickshell-proxy.conf"
AUTOLOGIN = Path("/etc/sddm.conf.d/90-quickshell-autologin.conf")
MONITOR_PENDING = CACHE / "monitor-preview.json"
MONITOR_RULES = CONFIG / "hypr/quickshell-monitors.lua"


def run(*args, check=False, timeout=10):
    try:
        result = subprocess.run(args, capture_output=True, text=True, timeout=timeout,
                                env={**os.environ, "LC_ALL": "C"})
    except (OSError, subprocess.TimeoutExpired) as error:
        if check:
            raise ValueError(f"No se pudo ejecutar {args[0]}.") from error
        return ""
    if check and result.returncode:
        raise ValueError(result.stderr.strip() or result.stdout.strip() or
                         f"{args[0]} rechazó el cambio.")
    return result.stdout.strip() if result.returncode == 0 else ""


def launch(*args):
    subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                     stderr=subprocess.DEVNULL, start_new_session=True)


def terminal(*args):
    configured = run("xdg-mime", "query", "default", "application/x-terminal-emulator")
    if configured and not args and shutil.which("gio"):
        app = desktop_files().get(configured)
        if app:
            launch("gio", "launch", str(app[0]))
            return
    if shutil.which("xdg-terminal-exec"):
        launch("xdg-terminal-exec", *args)
        return
    candidates = {"kitty.desktop": "kitty", "Alacritty.desktop": "alacritty",
                  "org.kde.konsole.desktop": "konsole", "foot.desktop": "foot"}
    for app in dict.fromkeys((candidates.get(configured), "kitty", "alacritty", "konsole", "foot", "xterm")):
        if app and shutil.which(app):
            launch(app, *(["-e", *args] if args else []))
            return
    raise ValueError("No se encontró una terminal compatible.")


def open_files():
    desktop_id = run("xdg-mime", "query", "default", "inode/directory")
    app = desktop_files().get(desktop_id)
    if app and app[1].get("terminal", "").lower() == "true":
        command = shlex.split(app[1].get("exec", ""))
        if not command:
            raise ValueError("La aplicación predeterminada no tiene un comando válido.")
        args = []
        has_path = False
        for part in command:
            if part in ("%f", "%F", "%u", "%U"):
                args.append(str(HOME))
                has_path = True
            elif part == "%%":
                args.append("%")
            elif not part.startswith("%"):
                args.append(part)
        if not has_path:
            args.append(str(HOME))
        terminal(*args)
    else:
        launch("xdg-open", str(HOME))


def atomic_write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as temp:
        staged = Path(temp.name)
        try:
            temp.write(value)
            temp.close()
            staged.replace(path)
        finally:
            staged.unlink(missing_ok=True)


def card(title, rows=(), fields=(), actions=()):
    return dict(title=title, rows=rows, fields=fields, actions=actions)


def field(label, value="", choices=None):
    return dict(label=label, value=str(value), choices=choices)


def action(label, name, *args):
    return dict(label=label, name=name, args=args)


def nm_rows(*args):
    count = args[1].count(",") + 1
    for line in run("nmcli", "-t", *args).splitlines():
        fields = [""]
        for match in re.finditer(r"\\(.)|(:)|([^\\:]+)", line):
            escaped, separator, text = match.groups()
            if separator:
                fields.append("")
            else:
                fields[-1] += escaped or text
        if len(fields) == count:
            yield fields


def read_conf(path):
    config = configparser.ConfigParser(interpolation=None, strict=False)
    try:
        config.read(path, encoding="utf-8")
    except (configparser.Error, OSError, UnicodeError):
        config.clear()
    return config


def read_key_values(path):
    if not path.is_file():
        return {}
    return dict(line.partition("=")[::2] for line in path.read_text().splitlines()
                if "=" in line and not line.startswith("#"))


def network():
    devices = list(nm_rows("-f", "DEVICE,TYPE,STATE,CONNECTION", "device", "status"))
    active = []
    for name, kind, status, connection in devices:
        if kind in ("loopback", "dummy"):
            continue
        addresses = run("nmcli", "-e", "no", "-g", "IP4.ADDRESS,IP6.ADDRESS", "device", "show", name)
        active.append((f"{name} · {kind}", " · ".join(filter(lambda s: s and s != "--",
                       [connection, addresses.replace("\n", " · ")])) or status))
    wifi_on = run("nmcli", "radio", "wifi") == "enabled"
    found = {ssid: f"{signal}% · {security or 'Abierta'}" for ssid, signal, security
             in nm_rows("-f", "SSID,SIGNAL,SECURITY", "device", "wifi", "list", "--rescan", "no")
             if ssid}
    saved, vpn = {}, {}
    for name, uuid, kind, device in nm_rows("-f", "NAME,UUID,TYPE,DEVICE", "connection", "show"):
        if kind in ("vpn", "wireguard"):
            vpn[uuid] = (name, device and device != "--")
        elif kind in ("wifi", "802-11-wireless", "ethernet", "802-3-ethernet"):
            saved[uuid] = name
    editor = [action("Editar conexiones e IP", "network-editor")] if shutil.which("nmcli") else []
    proxy = read_key_values(PROXY)
    connected = [(connection, "Conectada") for _, kind, status, connection in devices
                 if kind not in ("loopback", "dummy") and status == "connected" and connection and connection != "--"]
    return [
        card("Conexión actual", connected or [("Estado", "Sin conexión")]),
        card("Wi-Fi", list(found.items())[:12] or [("Estado", "Activado" if wifi_on else "Desactivado")],
             actions=[action("Apagar Wi-Fi" if wifi_on else "Encender Wi-Fi", "wifi", "off" if wifi_on else "on"),
                      action("Buscar redes", "wifi-scan"), action("Conectarse a una red", "wifi-editor")]),
        card("VPN", [(name, "Conectada" if connected else "Desconectada")
                     for name, connected in vpn.values()] or [("Estado", "Sin VPN configuradas")],
             [field("VPN", next(iter(vpn), ""), {k: v[0] for k, v in vpn.items()})] if vpn else [],
             [action("Conectar", "network-up"), action("Desconectar", "network-down")] if vpn else []),
    ]


def monitors():
    try:
        return [entry for entry in json.loads(run("hyprctl", "-j", "monitors") or "[]")
                if not entry["name"].startswith("HEADLESS")]
    except (ValueError, KeyError, TypeError):
        return []


def monitor_mode(entry):
    return f"{entry['width']}x{entry['height']}@{entry['refreshRate']:.2f}"


def displays():
    result = []
    for entry in monitors():
        name = entry["name"]
        modes = {m.removesuffix("Hz"): m for m in entry.get("availableModes", [])}
        mode = monitor_mode(entry)
        modes.setdefault(mode, mode + "Hz")
        orientation = {"0": "Normal", "1": "90°", "2": "180°", "3": "270°",
                       "4": "Espejo", "5": "Espejo · 90°", "6": "Espejo · 180°", "7": "Espejo · 270°"}
        result.append(card(name, [("Monitor", entry.get("description") or name)],
                           [field("Resolución y frecuencia", mode, modes),
                            field("Escala fraccionaria", entry["scale"]),
                            field("Posición (XxY)", f"{entry['x']}x{entry['y']}"),
                            field("Orientación", entry.get("transform", 0), orientation)],
                           [action("Probar durante 15 s", "monitor-preview", name)]))
    if not result:
        result.append(card("Monitores", [("Estado", "Sin salidas de Hyprland detectadas")]))
    return result


def monitor_rule(name, mode, scale, position, rotation):
    rule = dict(output=name, mode=mode, scale=float(scale), position=position, transform=int(rotation))
    args = ", ".join(f"{key} = {json.dumps(value)}" for key, value in rule.items())
    return "hl.monitor({ " + args + " })"


def apply_monitor(*values):
    response = run("hyprctl", "eval", monitor_rule(*values), check=True)
    if re.search(r"\b(error|invalid|failed)\b", response, re.I):
        raise ValueError(response)


def desktop_files():
    paths = [DATA, *map(Path, (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":"))]
    apps = {}
    for directory in paths:
        for path in sorted((directory / "applications").glob("*.desktop")):
            if path.name in apps:
                continue
            entry = read_conf(path)
            if entry.has_section("Desktop Entry"):
                apps[path.name] = (path, dict(entry["Desktop Entry"]))
    return apps


def applications():
    apps = desktop_files()
    result = []
    for kind, title, mime, categories in (
        ("browser", "Navegador", "x-scheme-handler/https", {"WebBrowser"}),
        ("files", "Gestor de archivos", "inode/directory", {"FileManager"}),
        ("terminal", "Terminal", "application/x-terminal-emulator", {"TerminalEmulator"}),
    ):
        choices = {key: item.get("name", key) for key, (_, item) in apps.items()
                   if set(item.get("categories", "").split(";")) & categories and
                   item.get("hidden") != "true" and item.get("nodisplay") != "true"}
        current = run("xdg-mime", "query", "default", mime)
        if kind == "terminal":
            path = CONFIG / "xdg-terminals.list"
            current = next((line for line in path.read_text().splitlines()
                            if line.endswith(".desktop")), current) if path.is_file() else current
        if current and current not in choices:
            choices[current] = current
        result.append(card(title, [("Actual", choices.get(current, current or "Sin definir"))],
                           [field("Aplicación", current, choices)] if choices else [],
                           [action("Guardar", "default-app", kind)] if choices else []))
    launchable = {key: item.get("name", key) for key, (_, item) in apps.items()
                  if item.get("exec") and item.get("nodisplay") != "true" and item.get("hidden") != "true"}
    result.append(card("Aplicaciones al iniciar", fields=[field("Aplicación", "", launchable)],
                       actions=[action("Añadir aplicación", "autostart-add"),
                                action("Abrir carpeta de inicio", "autostart-folder")]))
    entries = autostart_files()
    for name, (path, entry) in sorted(entries.items()):
        disabled = entry.get("hidden") == "true"
        restrictions = entry.get("onlyshowin") or entry.get("notshowin")
        result.append(card(entry.get("name", name), [
            ("Estado", "Desactivado" if disabled else "Habilitado"),
            ("Origen", "Personal" if path.parent == CONFIG / "autostart" else "Sistema"),
            ("Restricciones del escritorio", restrictions or ""),
        ], actions=[action("Activar" if disabled else "Desactivar", "autostart-toggle", name)]))
    return result


def autostart_files():
    entries = {}
    for directory in [CONFIG, *map(Path, (os.environ.get("XDG_CONFIG_DIRS") or "/etc/xdg").split(":"))]:
        for path in (directory / "autostart").glob("*.desktop"):
            config = read_conf(path)
            if path.name not in entries and config.has_section("Desktop Entry"):
                entries[path.name] = (path, dict(config["Desktop Entry"]))
    return entries


def region():
    zone = run("timedatectl", "show", "-p", "Timezone", "--value")
    ntp = run("timedatectl", "show", "-p", "NTP", "--value") == "yes"
    synchronized = run("timedatectl", "show", "-p", "NTPSynchronized", "--value") == "yes"
    locales = run("locale", "-a").splitlines()
    active_locale = read_key_values(Path("/etc/locale.conf"))
    lang = active_locale.get("LANG", os.environ.get("LANG", "")).strip('"')
    currency = active_locale.get("LC_MONETARY", os.environ.get("LC_MONETARY", lang)).strip('"')
    return [
        card("Zona horaria", [("Actual", zone or "No disponible")],
             [field("Zona", zone, run("timedatectl", "list-timezones").splitlines())],
             [action("Guardar zona", "timezone")]),
        card("Sincronización automática", [("Servicio NTP", "Activado" if ntp else "Desactivado"),
                                            ("Reloj", "Sincronizado" if synchronized else "Sin sincronizar")],
             actions=[action("Desactivar" if ntp else "Activar", "ntp", "false" if ntp else "true")]),
        card("Idioma y moneda del sistema", [("Aplicación", "Después de volver a iniciar sesión")],
             [field("Idioma (LANG)", lang, list(dict.fromkeys([lang, *locales]))),
              field("Moneda (LC_MONETARY)", currency, list(dict.fromkeys([currency, *locales])))],
             [action("Guardar configuración regional", "locale")]),
    ]


def account():
    groups = run("id", "-nG", USER).split()
    admin = next((name for name in ("wheel", "sudo") if name in groups), "")
    candidates = {f.name: f.stem for base in ("/usr/share/wayland-sessions", "/usr/share/xsessions")
                  for f in Path(base).glob("*.desktop")}
    managed = read_conf(AUTOLOGIN)
    service = Path("/etc/systemd/system/display-manager.service").resolve().name
    login_files = ["/usr/lib/sddm/sddm.conf.d/" + f.name for f in Path("/usr/lib/sddm/sddm.conf.d").glob("*.conf")]
    login_files += sorted(str(f) for f in Path("/etc/sddm.conf.d").glob("*.conf"))
    login_files.append("/etc/sddm.conf")
    login = read_conf(login_files)
    auto_user = login.get("Autologin", "User", fallback="")
    full_name = pwd.getpwnam(USER).pw_gecos.split(",")[0]
    actions = [action("Cambiar contraseña", "password")]
    admin_group = next((name for name in ("wheel", "sudo") if name in {g.gr_name for g in grp.getgrall()}), "")
    if not admin and admin_group and os.getuid() != 0:
        actions.append(action("Conceder grupo administrador", "admin", admin_group))
    return [
        card("Cuenta actual", [("Usuario", USER), ("Nombre", full_name),
                             ("Grupos", ", ".join(groups)),
                             ("Permisos", "Administrador (" + admin + ")" if admin else "Usuario estándar")],
             actions=actions),
        card("Inicio automático (SDDM)", [("Estado", f"Activo para {auto_user}" if auto_user else "Desactivado"),
                                         ("Gestor de acceso", service or "No detectado")],
             [field("Sesión", login.get("Autologin", "Session", fallback=""), candidates)]
             if service == "sddm.service" and candidates else [],
             (([action("Habilitar inicio automático", "autologin-on")] if candidates else []) +
              ([action("Desactivar inicio automático de Ajustes", "autologin-off")] if managed.has_section("Autologin") else []))
             if service == "sddm.service" else []),
    ]


def pick(values):
    if not values or not values[0]:
        raise ValueError("Selecciona una opción primero.")
    return values[0]


def autostart(name, desktop_id):
    if not re.fullmatch(r"[^/\r\n]+\.desktop", desktop_id):
        raise ValueError("Identificador de aplicación inválido.")
    destination = CONFIG / "autostart" / desktop_id
    if name == "autostart-add":
        source = desktop_files().get(desktop_id)
        if not source:
            raise ValueError("No se encontró la aplicación.")
        if desktop_id not in autostart_files():
            atomic_write(destination, source[0].read_text())
            return
        if autostart_files()[desktop_id][1].get("hidden") != "true":
            return
    existing = autostart_files().get(desktop_id)
    if not existing:
        raise ValueError("No se encontró la entrada de inicio.")
    config = configparser.ConfigParser(interpolation=None, strict=False)
    config.optionxform = str
    config.read(existing[0], encoding="utf-8")
    config["Desktop Entry"]["Hidden"] = "false" if existing[1].get("hidden") == "true" else "true"
    from io import StringIO
    output = StringIO()
    config.write(output, space_around_delimiters=False)
    atomic_write(destination, output.getvalue())


def display_preview(output, values):
    mode, scale, position, rotation = values
    entry = next((item for item in monitors() if item["name"] == output), None)
    if not entry:
        raise ValueError("El monitor ya no está conectado.")
    if (not re.fullmatch(r"\d+x\d+@\d+(?:\.\d+)?", mode)
            or not re.fullmatch(r"\d+(?:\.\d+)?", scale) or not 0.5 <= float(scale) <= 4
            or not re.fullmatch(r"-?\d{1,6}x-?\d{1,6}", position)
            or rotation not in tuple(map(str, range(8)))):
        raise ValueError("Revisa el modo, la escala, la orientación y la posición (por ejemplo, 0x0).")
    previous = [output, monitor_mode(entry), entry["scale"], f"{entry['x']}x{entry['y']}", entry.get("transform", 0)]
    token = uuid4().hex
    with display_lock():
        if MONITOR_PENDING.is_file() and time.time() - MONITOR_PENDING.stat().st_mtime < 25:
            raise ValueError("Confirma o cancela la prueba anterior.")
        atomic_write(MONITOR_PENDING, json.dumps({
            "token": token, "previous": previous, "proposed": [output, *values]
        }))
    try:
        launch(sys.executable, str(Path(__file__).resolve()), "monitor-rollback-worker", token)
        apply_monitor(output, mode, scale, position, rotation)
    except Exception:
        restore_display()
        raise


@contextmanager
def display_lock():
    CACHE.mkdir(parents=True, exist_ok=True)
    with (CACHE / "monitor-preview.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        yield


def restore_display(token=None):
    with display_lock():
        try:
            data = json.loads(MONITOR_PENDING.read_text())
            if token is not None and data["token"] != token:
                return
            previous = data["previous"]
        except FileNotFoundError:
            return
        try:
            apply_monitor(*previous)
        finally:
            MONITOR_PENDING.unlink(missing_ok=True)


def confirm_display():
    with display_lock():
        if not MONITOR_PENDING.is_file() or time.time() - MONITOR_PENDING.stat().st_mtime >= 15:
            raise ValueError("La prueba ya terminó. Vuelve a aplicar el modo.")
        data = json.loads(MONITOR_PENDING.read_text())
        rule = monitor_rule(*data["proposed"])
        prefix = "hl.monitor({ output = " + json.dumps(data["proposed"][0]) + ","
        previous = MONITOR_RULES.read_text().splitlines() if MONITOR_RULES.is_file() else []
        lines = [line for line in previous if not line.startswith(prefix)]
        atomic_write(MONITOR_RULES, "\n".join([*lines, rule]) + "\n")
        MONITOR_PENDING.unlink()


def apply_avatar(path):
    source = Path(path)
    with source.open("rb") as file:
        sample = file.read(16)
    if sample.startswith(b"\x89PNG\r\n\x1a\n"):
        extension = "png"
    elif sample.startswith(b"\xff\xd8\xff"):
        extension = "jpg"
    elif sample.startswith((b"GIF87a", b"GIF89a")):
        extension = "gif"
    elif sample.startswith(b"RIFF") and sample[8:12] == b"WEBP":
        extension = "webp"
    else:
        raise ValueError("Elige un archivo PNG, JPEG, GIF o WebP válido.")
    root = DATA / "quickshell"
    root.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=root, suffix="." + extension, prefix="avatar-", delete=False) as temp:
        with source.open("rb") as file:
            shutil.copyfileobj(file, temp)
        destination = Path(temp.name)
    pointer = root / "avatar-path"
    previous = Path(pointer.read_text().strip()) if pointer.is_file() else None
    atomic_write(pointer, str(destination))
    if previous and previous.parent == root and previous.name.startswith("avatar-"):
        previous.unlink(missing_ok=True)
    return str(destination)


def edit(name, args, values):
    if name == "network-editor":
        if shutil.which("nm-connection-editor"):
            launch("nm-connection-editor")
        elif shutil.which("nmtui"):
            terminal("nmtui", "edit")
        else:
            raise ValueError("No se encontró un editor de NetworkManager.")
    elif name == "wifi-editor":
        terminal("nmtui", "connect")
    elif name == "wifi":
        run("nmcli", "radio", "wifi", "on" if args[0] == "on" else "off", check=True)
    elif name == "wifi-scan":
        run("nmcli", "device", "wifi", "rescan", check=True)
        time.sleep(1)
    elif name in ("network-up", "network-down", "network-edit"):
        uuid = pick(values)
        if not re.fullmatch(r"[0-9a-fA-F-]{36}", uuid):
            raise ValueError("Perfil de conexión inválido.")
        if name == "network-edit":
            terminal("nmcli", "connection", "edit", "uuid", uuid)
        else:
            run("nmcli", "connection", name.removeprefix("network-"), "uuid", uuid, timeout=35, check=True)
    elif name == "proxy":
        url, exclusion = values
        if not re.fullmatch(r"https?://[A-Za-z0-9.:/_?&=%\[\]-]+", url) or not urlsplit(url).hostname:
            raise ValueError("Introduce una URL http:// o https:// válida, sin credenciales.")
        if not re.fullmatch(r"[A-Za-z0-9.,:_*/\[\]-]*", exclusion):
            raise ValueError("Separa los hosts excluidos con comas.")
        atomic_write(PROXY, f"http_proxy={url}\nhttps_proxy={url}\nno_proxy={exclusion}\n")
    elif name == "proxy-clear":
        PROXY.unlink(missing_ok=True)
    elif name == "monitor-preview":
        display_preview(args[0], values)
        return {"pending": True, "message": "Prueba activa. Confirma antes de que termine la cuenta regresiva."}
    elif name == "monitor-confirm":
        confirm_display()
        return {"pending": False, "message": "Modo guardado para las próximas sesiones de Quickshell Dots."}
    elif name == "monitor-revert":
        restore_display()
        return {"pending": False, "message": "Configuración anterior restaurada."}
    elif name == "default-app":
        app = pick(values)
        if app not in desktop_files():
            raise ValueError("La aplicación ya no está instalada.")
        kind = args[0]
        if kind == "browser":
            for mime in ("x-scheme-handler/http", "x-scheme-handler/https"):
                run("xdg-mime", "default", app, mime, check=True)
        elif kind == "files":
            run("xdg-mime", "default", app, "inode/directory", check=True)
        elif kind == "terminal":
            run("xdg-mime", "default", app, "application/x-terminal-emulator", check=True)
            path = CONFIG / "xdg-terminals.list"
            lines = path.read_text().splitlines() if path.is_file() else []
            atomic_write(path, "\n".join([app, *(line for line in lines if line != app)]) + "\n")
    elif name in ("autostart-add", "autostart-toggle"):
        autostart(name, args[0] if args else pick(values))
    elif name == "autostart-folder":
        (CONFIG / "autostart").mkdir(parents=True, exist_ok=True)
        launch("xdg-open", str(CONFIG / "autostart"))
    elif name == "timezone":
        run("timedatectl", "set-timezone", pick(values), check=True, timeout=60)
    elif name == "ntp":
        run("timedatectl", "set-ntp", "true" if args[0] == "true" else "false", check=True, timeout=60)
    elif name == "locale":
        lang, money = values
        if not all(re.fullmatch(r"[A-Za-z0-9_.@-]+", item) for item in values):
            raise ValueError("Selecciona un idioma y una región monetaria.")
        run("localectl", "set-locale", "LANG=" + lang, "LC_MONETARY=" + money, check=True, timeout=60)
    elif name == "password":
        terminal("passwd")
    elif name == "admin":
        if args[0] not in ("wheel", "sudo"):
            raise ValueError("Grupo de administrador desconocido.")
        run("pkexec", "/usr/bin/usermod", "-aG", args[0], USER, check=True, timeout=120)
    elif name in ("autologin-on", "autologin-off"):
        if Path("/etc/systemd/system/display-manager.service").resolve().name != "sddm.service":
            raise ValueError("El gestor de acceso activo no es SDDM.")
        if name.endswith("-off"):
            run("pkexec", "/usr/bin/rm", "-f", str(AUTOLOGIN), check=True, timeout=120)
        else:
            session = pick(values)
            if (not re.fullmatch(r"[\w.-]+\.desktop", session)
                    or not any((Path(root) / session).is_file()
                               for root in ("/usr/share/wayland-sessions", "/usr/share/xsessions"))):
                raise ValueError("Elige una sesión disponible.")
            with tempfile.NamedTemporaryFile(mode="w") as temp:
                temp.write(f"[Autologin]\nUser={USER}\nSession={session}\nRelogin=false\n")
                temp.flush()
                run("pkexec", "/usr/bin/install", "-D", "-m", "0644", temp.name, str(AUTOLOGIN), check=True, timeout=120)
    elif name == "avatar":
        return {"avatar": apply_avatar(args[0]), "message": "Foto de perfil actualizada."}
    else:
        raise ValueError("Acción desconocida.")
    return {"message": "Acción completada."}


def main():
    if sys.argv[1] == "monitor-rollback-worker":
        time.sleep(15)
        restore_display(sys.argv[2])
        return
    if sys.argv[1] == "files":
        open_files()
        return
    if sys.argv[1] == "terminal":
        terminal(*sys.argv[2:])
        return
    if sys.argv[1] == "read":
        panels = {"network": network, "displays": displays, "apps": applications,
                  "region": region, "users": account}
        print(json.dumps({"cards": panels[sys.argv[2]]()}))
        return
    request = json.loads(sys.argv[2])
    result = edit(request["name"], request["args"], request["values"])
    print(json.dumps(result))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError, TypeError, IndexError) as error:
        print(json.dumps({"error": str(error)}))
        sys.exit(1)
