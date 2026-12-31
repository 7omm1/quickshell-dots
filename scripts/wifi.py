"""Wi-Fi operations for Quickshell. Credentials only enter through stdin."""
import json
import os
from pathlib import Path
import pwd
import sys
import uuid

import gi
gi.require_version("NM", "1.0")
from gi.repository import GLib, NM

SECURITY = getattr(NM, "80211ApSecurityFlags")
PRIVACY = getattr(NM, "80211ApFlags").PRIVACY
VOLATILE = GLib.Variant("a{sv}", {"persist": GLib.Variant("s", "volatile")})


def call(start, finish, *args):
    """Run one asynchronous libnm operation in this short-lived process."""
    loop = GLib.MainLoop()
    results = []

    def done(source, result, data):
        results.append(result)
        loop.quit()

    start(*args, None, done, None)
    loop.run()
    return finish(results[0])


def wait_active(active):
    # AddAndActivateConnection2 completes before authentication and DHCP.
    loop = GLib.MainLoop()
    handler = active.connect("notify::state", lambda *_: loop.quit())
    def expired():
        loop.quit()
        return GLib.SOURCE_CONTINUE

    timeout = GLib.timeout_add_seconds(35, expired)
    try:
        if active.get_state() == NM.ActiveConnectionState.ACTIVATING:
            loop.run()
        return active.get_state() == NM.ActiveConnectionState.ACTIVATED
    finally:
        GLib.source_remove(timeout)
        active.disconnect(handler)


def ssid_of(obj):
    value = obj.get_ssid()
    return value.get_data().decode("utf-8") if value else ""


def security(ap):
    flags = ap.get_wpa_flags() | ap.get_rsn_flags()
    if flags & SECURITY.KEY_MGMT_PSK:
        return "wpa-psk"
    if flags & SECURITY.KEY_MGMT_SAE:
        return "sae"
    if flags & SECURITY.KEY_MGMT_OWE:
        return "owe"
    return "other" if flags or ap.get_flags() & PRIVACY else "open"


def profile_rank(profile):
    setting = profile.get_setting_connection()
    return setting.get_autoconnect_priority(), setting.get_timestamp(), profile.get_uuid()


def scan(client):
    enabled = client.wireless_get_enabled()
    devices = [d for d in client.get_devices() if isinstance(d, NM.DeviceWifi)]
    networks = {}
    for device in devices if enabled else []:
        if NM.utils_get_timestamp_msec() - device.get_last_scan() > 15000:
            try:
                call(device.request_scan_async, device.request_scan_finish)
            except GLib.Error:
                pass  # NetworkManager may throttle scans. Use the cached results.
        current = device.get_active_access_point()
        available = device.get_available_connections()
        for ap in device.get_access_points():
            try:
                name = ssid_of(ap)
            except UnicodeDecodeError:
                continue
            if not name:
                continue
            mode = security(ap)
            profile = max((p for p in available if ap.connection_valid(p)
                           and not p.get_flags() & NM.SettingsConnectionFlags.VOLATILE),
                          key=profile_rank, default=None)
            row = dict(ssid=name, signal=ap.get_strength(), active=ap == current,
                       secure=mode not in ("open", "owe"), mode=mode,
                       device=device.get_iface(), bssid=ap.get_bssid(),
                       uuid=profile.get_uuid() if profile else "")
            key = name, mode
            old = networks.get(key)
            if not old or rank(row) > rank(old):
                networks[key] = row
    return dict(enabled=enabled, available=bool(devices),
                networks=sorted(networks.values(), key=rank, reverse=True)[:20])


def rank(row):
    return row["active"], bool(row["uuid"]), row["signal"]


def trial_profile(profile, name, mode, password):
    if profile:
        candidate = NM.SimpleConnection.new_clone(profile)
    else:
        candidate = NM.SimpleConnection.new()
        connection = NM.SettingConnection.new()
        connection.props.type = "802-11-wireless"
        connection.props.id = name
        connection.add_permission("user", pwd.getpwuid(os.getuid()).pw_name, None)
        candidate.add_setting(connection)
        wifi = NM.SettingWireless.new()
        wifi.props.ssid = GLib.Bytes.new(name.encode())
        candidate.add_setting(wifi)
    candidate.get_setting_connection().props.uuid = str(uuid.uuid4())
    if password or mode == "owe":
        sec = candidate.get_setting_wireless_security()
        if not sec:
            sec = NM.SettingWirelessSecurity.new()
            sec.props.key_mgmt = mode
            candidate.add_setting(sec)
        if password:
            if sec.get_key_mgmt() not in ("wpa-psk", "sae"):
                raise ValueError("Unsupported authentication")
            sec.props.psk_flags = NM.SettingSecretFlags.NONE
            sec.props.psk = password
    return candidate


def activate(client, device, ap, profile, password, remember):
    if profile and not password:
        active = call(client.activate_connection_async, client.activate_connection_finish,
                      profile, device, ap.get_path())
    else:
        mode = security(ap)
        if mode == "other" or bool(password) != (mode in ("wpa-psk", "sae")):
            raise ValueError("Unsupported authentication")
        version = profile.get_version_id() if profile and hasattr(profile, "get_version_id") else 0
        candidate = trial_profile(profile, ssid_of(ap), mode, password)
        active, _ = call(client.add_and_activate_connection2, client.add_and_activate_connection2_finish,
                         candidate, device, ap.get_path(), VOLATILE)
    if not wait_active(active):
        if active.get_state() == NM.ActiveConnectionState.ACTIVATING:
            call(client.deactivate_connection_async, client.deactivate_connection_finish, active)
        return "failed"
    if not remember or (profile and not password):
        return "connected"
    try:
        if not profile:
            new = active.get_connection()
            call(new.save_async, new.save_finish)
        else:
            # Keep the original UUID, IP settings, permissions and secret ownership.
            updated = NM.SimpleConnection.new_clone(profile)
            sec = updated.get_setting_wireless_security()
            if not version or profile.get_unsaved() or sec.get_psk_flags() != NM.SettingSecretFlags.NONE:
                return "temporary"
            sec.props.psk = password
            args = GLib.Variant("a{sv}", {"version-id": GLib.Variant("t", version)})
            call(profile.update2, profile.update2_finish, updated.to_dbus(NM.ConnectionSerializationFlags.ALL),
                 NM.SettingsUpdate2Flags.TO_DISK, args)
    except GLib.Error:
        return "temporary"
    return "connected"


def action(client, request):
    row = request["network"]
    device = client.get_device_by_iface(row["device"])
    if not isinstance(device, NM.DeviceWifi):
        return "failed"
    if request["action"] == "disconnect":
        ap = device.get_active_access_point()
        if ap and ssid_of(ap) == row["ssid"] and ap.get_bssid() == row["bssid"]:
            call(device.disconnect_async, device.disconnect_finish)
            return "disconnected"
        return "failed"
    ap = next((a for a in device.get_access_points() if a.get_bssid() == row["bssid"]), None)
    if not ap or ssid_of(ap) != row["ssid"] or security(ap) != row["mode"]:
        return "failed"
    profile = client.get_connection_by_uuid(row["uuid"]) if row["uuid"] else None
    if row["uuid"] and (not profile or not ap.connection_valid(profile) or not device.connection_valid(profile)):
        return "failed"
    return activate(client, device, ap, profile, request["password"], request["remember"])


def retire_legacy(client, path):
    """Only remove the old file when every secret is already saved by NM."""
    if path.is_symlink() or not path.is_file():
        return
    before = path.stat()
    if before.st_uid != os.getuid():
        return
    pending = json.loads(path.read_text())
    if not isinstance(pending, dict) or not all(isinstance(p, str) and p for p in pending.values()):
        return
    for profile in client.get_connections():
        wifi = profile.get_setting_wireless()
        if not wifi or profile.get_unsaved():
            continue
        name = ssid_of(wifi)
        if name not in pending:
            continue
        key = NM.SETTING_WIRELESS_SECURITY_SETTING_NAME
        secrets = profile.get_secrets(key, None).unpack()
        if secrets.get(key, {}).get("psk") == pending[name]:
            del pending[name]
    if not pending and path.stat() == before:
        path.unlink()


def main():
    if sys.argv[1] == "check":
        return
    if sys.argv[1] == "migrate":
        data = os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share"
        legacy = Path(data) / "quickshell/wifi-passwords.json"
        if not legacy.is_file():
            return
    client = NM.Client.new(None)
    if not client.get_nm_running():
        raise RuntimeError("NetworkManager unavailable")
    if sys.argv[1] == "scan":
        print(json.dumps(scan(client)))
    elif sys.argv[1] == "migrate":
        retire_legacy(client, legacy)
    else:
        print(action(client, json.load(sys.stdin)))


if __name__ == "__main__":
    try:
        main()
    except (GLib.Error, OSError, ValueError, RuntimeError, KeyError):
        sys.exit(1)
