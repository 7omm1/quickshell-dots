"""Exercise libnm profiles without accessing the host's network or credentials."""
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import wifi
from wifi import GLib, NM

NAME = " Café: 5G|\\ "
KEY = " abcd12 "


def profile_for(name):
    profile = wifi.trial_profile(None, name, "wpa-psk", "old-password")
    ip = NM.SettingIP4Config.new()
    ip.props.method = "auto"
    ip.add_dns("192.0.2.1")
    profile.add_setting(ip)
    profile.normalize()
    profile.verify()
    profile.get_flags = lambda: 0
    profile.get_version_id = lambda: 42
    profile.get_unsaved = lambda: False
    profile.update2 = Mock()
    profile.update2_finish = Mock()
    return profile


class WifiTest(unittest.TestCase):
    def setUp(self):
        self.client = Mock()
        self.device = Mock(spec=NM.DeviceWifi)
        self.device.get_last_scan.return_value = NM.utils_get_timestamp_msec()
        self.device.get_iface.return_value = "wlp2s0"
        self.client.get_devices.return_value = [self.device]
        self.client.get_device_by_iface.return_value = self.device
        self.ap = Mock()
        self.ap.get_ssid.return_value = GLib.Bytes.new(NAME.encode())
        self.ap.get_strength.return_value = 74
        self.ap.get_bssid.return_value = "02:00:00:00:00:01"
        self.ap.get_wpa_flags.return_value = 0
        self.ap.get_rsn_flags.return_value = wifi.SECURITY.KEY_MGMT_PSK
        self.device.get_access_points.return_value = [self.ap]
        self.profile = profile_for(NAME)
        self.active = Mock()
        self.active.get_state.return_value = NM.ActiveConnectionState.ACTIVATED

    def test_scan_and_reconnect_by_uuid(self):
        other = profile_for(NAME)
        self.profile.get_setting_connection().props.autoconnect_priority = 5
        self.device.get_available_connections.return_value = [other, self.profile]
        row = wifi.scan(self.client)["networks"][0]
        self.assertEqual(row["ssid"], NAME)
        self.assertEqual(row["uuid"], self.profile.get_uuid())
        self.assertNotIn("old-password", json.dumps(row))
        self.client.get_connection_by_uuid.return_value = self.profile
        with patch.object(wifi, "call", return_value=self.active) as call:
            result = wifi.action(self.client, dict(action="connect", network=row, password="", remember=True))
            self.assertEqual(result, "connected")
            self.client.get_connection_by_uuid.assert_called_once_with(row["uuid"])
            self.assertIs(call.call_args.args[0], self.client.activate_connection_async)
            self.assertIs(call.call_args.args[2], self.profile)

    def attempt(self, profile, remember, expected):
        with patch.object(wifi, "call", side_effect=[(self.active, None), True]) as call:
            result = wifi.activate(self.client, self.device, self.ap, profile, KEY, remember)
            self.assertEqual(result, expected)
            first = call.call_args_list[0].args
            self.assertEqual(first[-1].unpack()["persist"], "volatile")
            trial = first[2]
            self.assertEqual(wifi.ssid_of(trial.get_setting_wireless()), NAME)
            self.assertEqual(trial.get_setting_wireless_security().get_psk(), KEY)
            if profile:
                self.assertNotEqual(trial.get_uuid(), profile.get_uuid())
                self.assertEqual(trial.get_setting_ip4_config().get_dns(0), "192.0.2.1")
                self.assertEqual(profile.get_setting_wireless_security().get_psk(), "old-password")
            return call.call_args_list

    def test_failed_password_never_writes(self):
        self.active.get_state.return_value = NM.ActiveConnectionState.DEACTIVATED
        self.assertEqual(len(self.attempt(self.profile, True, "failed")), 1)

    def test_do_not_remember(self):
        for profile in (None, self.profile):
            self.assertEqual(len(self.attempt(profile, False, "connected")), 1)

    def test_save_only_after_activation(self):
        calls = self.attempt(None, True, "connected")
        self.assertIs(calls[1].args[0], self.active.get_connection().save_async)
        update = self.attempt(self.profile, True, "connected")[1].args
        self.assertIs(update[0], self.profile.update2)
        settings = update[2].unpack()
        self.assertEqual(settings["connection"]["uuid"], self.profile.get_uuid())
        self.assertEqual(settings["802-11-wireless-security"]["psk"], KEY)
        self.assertEqual(update[-1].unpack()["version-id"], 42)

    def test_agent_owned_secret_is_not_replaced(self):
        self.profile.get_setting_wireless_security().props.psk_flags = NM.SettingSecretFlags.AGENT_OWNED
        self.assertEqual(len(self.attempt(self.profile, True, "temporary")), 1)

    def test_legacy_file_requires_verified_secrets(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "wifi-passwords.json"
            self.client.get_connections.return_value = [self.profile]
            self.profile.get_secrets = Mock()
            secrets = self.profile.get_secrets.return_value
            secrets.unpack.return_value = {NM.SETTING_WIRELESS_SECURITY_SETTING_NAME: {"psk": KEY}}
            for old in ({NAME: "different"}, {NAME: KEY, "other": KEY}):
                path.write_text(json.dumps(old))
                wifi.retire_legacy(self.client, path)
                self.assertEqual(json.loads(path.read_text()), old)
            path.write_text(json.dumps({NAME: KEY}))
            wifi.retire_legacy(self.client, path)
            self.assertFalse(path.exists())


if __name__ == "__main__":
    unittest.main()
