#!/usr/bin/env python3
"""Install the Firefox native messaging manifest for the current user."""
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
manifest = {
    'name': 'org.quickshell.firefox_progress',
    'description': 'Forward Firefox download progress to Quickshell',
    'path': str(HERE / 'native-host.py'),
    'type': 'stdio',
    'allowed_extensions': ['quickshell-download-progress@quickshell-dots.local'],
}
directory = Path.home() / '.mozilla' / 'native-messaging-hosts'
directory.mkdir(parents=True, exist_ok=True)
target = directory / (manifest['name'] + '.json')
if target.exists():
    raise SystemExit(f'Refusing to overwrite existing manifest: {target}')
target.write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
print(target)
