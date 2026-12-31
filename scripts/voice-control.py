#!/usr/bin/env python3
"""Supervise local dictation and expose its status to the accessibility panel."""
import array
import fcntl
import json
import math
import os
from pathlib import Path
import select
import shutil
import signal
import subprocess
import sys
import time

HOME = Path.home()
DIR = Path(os.environ.get('XDG_RUNTIME_DIR', '/tmp')) / ('quickshell-voice-' + str(os.getuid()))
DIR.mkdir(mode=0o700, parents=True, exist_ok=True)
STATE = DIR / 'state.json'
LOG = HOME / '.local/state/quickshell/voice.log'
MODEL = HOME / '.config/nerd-dictation/model'
PYTHON = HOME / '.local/share/nerd-dictation/venv/bin/python'
SCRIPT = Path(__file__).resolve()

def save(**values):
    values['pid'] = os.getpid()
    values['updated'] = time.time()
    tmp = DIR / ('state.%s.tmp' % os.getpid())
    tmp.write_text(json.dumps(values, ensure_ascii=False))
    os.replace(tmp, STATE)

def read():
    try:
        data = json.loads(STATE.read_text())
        if data.get('phase') in ('installing', 'starting', 'listening'):
            try: os.kill(int(data['pid']), 0)
            except (OSError, ValueError, KeyError):
                data.update(phase='error', message='El dictado o la instalación terminó inesperadamente.')
        return data
    except (OSError, ValueError): return {'phase': 'idle'}

def missing():
    items = [name for name in ('pw-cat', 'wtype') if not shutil.which(name)]
    if not PYTHON.exists() or not (MODEL / 'am/final.mdl').is_file() or not (MODEL / 'conf/model.conf').is_file():
        items.append('modelo de voz')
    if PYTHON.exists():
        try:
            check = subprocess.run([str(PYTHON), '-c', 'import importlib.util,sys; sys.exit(importlib.util.find_spec("vosk") is None)'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5)
            if check.returncode: items.append('Vosk')
        except (OSError, subprocess.TimeoutExpired): items.append('Vosk')
    return items

def launch(action):
    if read().get('phase') in ('installing', 'starting', 'listening'): return
    LOG.parent.mkdir(parents=True, exist_ok=True)
    with LOG.open('a') as log:
        subprocess.Popen([sys.executable, str(SCRIPT), action], stdin=subprocess.DEVNULL,
                         stdout=log, stderr=log, start_new_session=True)

def worker_install():
    save(phase='installing', message='Autoriza la instalación en la terminal si se solicita.')
    try:
        result = subprocess.run(['bash', str(SCRIPT.with_name('install-voice.sh'))], timeout=900)
        if result.returncode: raise RuntimeError('No se completó la instalación. Comprueba la autorización y el registro.')
        absent = missing()
        if absent: raise RuntimeError('Faltan: ' + ', '.join(absent))
        save(phase='idle', message='Instalación completada.')
    except (OSError, subprocess.TimeoutExpired, RuntimeError) as exc:
        save(phase='error', message=str(exc))
        notify('Error de instalación del dictado', str(exc))

def notify(title, message):
    if shutil.which('notify-send'):
        subprocess.Popen(['notify-send', title, message], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

def audio_levels(samples):
    if not samples:
        return 0.0, [0.0] * 5
    rms = math.sqrt(sum(value * value for value in samples) / len(samples)) / 32768
    if rms < 0.004:
        return 0.0, [0.0] * 5
    bands = []
    for frequency in (200, 400, 800, 1600, 3000):
        coefficient = 2 * math.cos(2 * math.pi * frequency / 16000)
        previous = previous2 = 0.0
        for sample in samples:
            current = sample / 32768 + coefficient * previous - previous2
            previous2, previous = previous, current
        magnitude = math.sqrt(max(0, previous * previous + previous2 * previous2 - coefficient * previous * previous2)) / len(samples)
        bands.append(round(min(1.0, magnitude * 16), 3))
    return rms, bands

def worker_listen():
    lock = (DIR / 'lock').open('w')
    try: fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError: return
    recorder = None
    stopped = False
    def stop(*_):
        nonlocal stopped
        stopped = True
    signal.signal(signal.SIGTERM, stop)
    try:
        save(phase='starting', message='Preparando el micrófono…')
        absent = missing()
        if absent: raise RuntimeError('Faltan: ' + ', '.join(absent))
        from vosk import Model, KaldiRecognizer, SetLogLevel
        SetLogLevel(-1)
        model = Model(str(MODEL))
        recognizer = KaldiRecognizer(model, 16000)
        recorder = subprocess.Popen(['pw-cat', '--record', '--raw', '--format=s16', '--rate=16000', '--channels=1', '-'], stdout=subprocess.PIPE)
        last_audio = time.monotonic()
        last_update = 0
        announced = False
        while not stopped:
            ready, _, _ = select.select([recorder.stdout], [], [], 1)
            if recorder.poll() is not None: raise RuntimeError('La captura de audio terminó. Consulta el registro.')
            if not ready:
                if time.monotonic() - last_audio > 8: raise RuntimeError('El micrófono no entrega audio. Comprueba la entrada seleccionada.')
                continue
            chunk = os.read(recorder.stdout.fileno(), 4000)
            if not chunk: raise RuntimeError('El micrófono dejó de entregar audio.')
            last_audio = time.monotonic()
            samples = array.array('h', chunk[:len(chunk) // 2 * 2])
            level, bands = audio_levels(samples)
            if recognizer.AcceptWaveform(chunk):
                text = json.loads(recognizer.Result()).get('text', '').strip()
                if text:
                    result = subprocess.run(['wtype', '--', text + ' '], timeout=10)
                    if result.returncode: raise RuntimeError('No se pudo escribir en la ventana activa. Comprueba que Wayland permita wtype.')
            if not announced:
                notify('Dictado por voz', 'Micrófono activo. El reconocimiento se procesa localmente.')
                announced = True
            if time.monotonic() - last_update >= 0.1:
                save(phase='listening', level=round(level, 3), bands=bands)
                last_update = time.monotonic()
        save(phase='idle', message='Dictado detenido.')
        notify('Dictado por voz', 'Micrófono desactivado.')
    except Exception as exc:
        print(repr(exc), flush=True)
        save(phase='error', message=str(exc) or 'El dictado terminó inesperadamente.')
        notify('Error de dictado', str(exc) or 'El dictado terminó inesperadamente.')
    finally:
        if recorder and recorder.poll() is None:
            recorder.terminate()
            try: recorder.wait(timeout=3)
            except subprocess.TimeoutExpired: recorder.kill(); recorder.wait()

def main():
    action = sys.argv[1] if len(sys.argv) > 1 else 'status'
    if action == 'status':
        data = read()
        data['missing'] = missing()
        data['log'] = str(LOG)
        print(json.dumps(data, ensure_ascii=False))
    elif action == 'install': launch('worker-install')
    elif action == 'start':
        if read().get('phase') in ('installing', 'starting', 'listening'): return
        if missing(): save(phase='error', message='Faltan: ' + ', '.join(missing()))
        else:
            LOG.parent.mkdir(parents=True, exist_ok=True)
            env = os.environ.copy()
            if shutil.which('gcc'):
                library = subprocess.run(['gcc', '-print-file-name=libstdc++.so.6'], capture_output=True, text=True).stdout.strip()
                if os.path.isfile(library):
                    env['LD_LIBRARY_PATH'] = os.path.dirname(library) + ':' + env.get('LD_LIBRARY_PATH', '')
            with LOG.open('a') as log:
                subprocess.Popen([str(PYTHON), str(SCRIPT), 'worker-listen'], stdin=subprocess.DEVNULL,
                                 stdout=log, stderr=log, start_new_session=True, env=env)
    elif action == 'stop':
        data = read()
        if data.get('phase') in ('starting', 'listening'):
            try: os.kill(int(data['pid']), signal.SIGTERM)
            except (OSError, ValueError, KeyError): pass
    elif action == 'worker-install': worker_install()
    elif action == 'worker-listen': worker_listen()

if __name__ == '__main__': main()
