#!/usr/bin/env python3
"""Supervise local dictation and expose its status to the accessibility panel."""
import array
import fcntl
import json
import math
import os
import queue
from pathlib import Path
import select
import shutil
import signal
import subprocess
import sys
import threading
import time

HOME = Path.home()
DIR = Path(os.environ.get('XDG_RUNTIME_DIR', '/tmp')) / ('quickshell-voice-' + str(os.getuid()))
DIR.mkdir(mode=0o700, parents=True, exist_ok=True)
STATE = DIR / 'state.json'
LOG = HOME / '.local/state/quickshell/voice.log'
CONFIG = HOME / '.config/nerd-dictation'
MODELS = {'es': CONFIG / 'model', 'en': CONFIG / 'model-en', 'mix': CONFIG / 'model-whisper'}
PREF = CONFIG / 'voice-mode'

def selected_mode():
    try:
        mode = PREF.read_text().strip()
        return 'mix' if mode == 'es' else (mode if mode in MODELS else 'mix')
    except OSError:
        return 'mix'

def set_mode(mode):
    if mode not in MODELS:
        raise ValueError('Idioma de dictado desconocido.')
    CONFIG.mkdir(parents=True, exist_ok=True)
    temp = PREF.with_name('voice-mode.%s.tmp' % os.getpid())
    temp.write_text(mode)
    os.replace(temp, PREF)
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

def missing(mode=None):
    mode = mode or selected_mode()
    model = MODELS[mode]
    items = [name for name in ('pw-cat', 'wtype') if not shutil.which(name)]
    required = ('model.bin', 'config.json', 'tokenizer.json') if mode == 'mix' else ('am/final.mdl', 'conf/model.conf')
    if not PYTHON.exists() or not all((model / name).is_file() for name in required):
        items.append('modelo de voz')
    if PYTHON.exists():
        try:
            module = 'faster_whisper' if mode == 'mix' else 'vosk'
            check = subprocess.run([str(PYTHON), '-c', 'import importlib.util,sys; sys.exit(importlib.util.find_spec(sys.argv[1]) is None)', module], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5)
            if check.returncode: items.append('Whisper' if mode == 'mix' else 'Vosk')
        except (OSError, subprocess.TimeoutExpired): items.append('Whisper' if mode == 'mix' else 'Vosk')
    return items

def launch(action, mode):
    if read().get('phase') in ('installing', 'starting', 'listening'): return
    LOG.parent.mkdir(parents=True, exist_ok=True)
    with LOG.open('a') as log:
        subprocess.Popen([sys.executable, str(SCRIPT), action, mode], stdin=subprocess.DEVNULL,
                         stdout=log, stderr=log, start_new_session=True)

def worker_install(mode):
    save(phase='installing', message='Autoriza la instalación en la terminal si se solicita.')
    try:
        result = subprocess.run(['bash', str(SCRIPT.with_name('install-voice.sh')), mode], timeout=1800)
        if result.returncode: raise RuntimeError('No se completó la instalación. Comprueba la autorización y el registro.')
        absent = missing(mode)
        if absent: raise RuntimeError('Faltan: ' + ', '.join(absent))
        save(phase='idle', message='Instalación completada.')
        notify('Dictado por voz', 'Instalación completada. Iniciando el micrófono.')
        subprocess.Popen([sys.executable, str(SCRIPT), 'start', mode],
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL, start_new_session=True)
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

def worker_listen(mode):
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
        absent = missing(mode)
        if absent: raise RuntimeError('Faltan: ' + ', '.join(absent))
        recognizer = None
        jobs = queue.Queue(maxsize=3)
        errors = queue.Queue()
        if mode == 'mix':
            from faster_whisper import WhisperModel
            model = WhisperModel(str(MODELS[mode]), device='cpu', compute_type='int8', local_files_only=True)
            def transcribe():
                import numpy as np
                while True:
                    pcm = jobs.get()
                    if pcm is None:
                        return
                    try:
                        audio = np.frombuffer(pcm, dtype='<i2').astype(np.float32) / 32768.0
                        segments, _ = model.transcribe(audio, language=None, beam_size=1,
                                                       best_of=1, temperature=0.0,
                                                       condition_on_previous_text=False)
                        text = ' '.join(segment.text.strip() for segment in segments).strip()
                        if text and not stopped:
                            result = subprocess.run(['wtype', '--', text + ' '], timeout=10)
                            if result.returncode:
                                raise RuntimeError('No se pudo escribir en la ventana activa.')
                    except Exception as exc:
                        errors.put(exc)
                        return
            threading.Thread(target=transcribe, daemon=True).start()
        else:
            from vosk import Model, KaldiRecognizer, SetLogLevel
            SetLogLevel(-1)
            model = Model(str(MODELS[mode]))
            recognizer = KaldiRecognizer(model, 16000)
        utterance = bytearray()
        preroll = bytearray()
        speech_seen = False
        silence_samples = 0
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
            chunk = os.read(recorder.stdout.fileno(), 1600)
            if not chunk: raise RuntimeError('El micrófono dejó de entregar audio.')
            last_audio = time.monotonic()
            samples = array.array('h', chunk[:len(chunk) // 2 * 2])
            level, bands = audio_levels(samples)
            if not errors.empty():
                raise errors.get()
            if mode == 'mix':
                if level >= 0.008:
                    if not speech_seen:
                        utterance.extend(preroll)
                        preroll.clear()
                    speech_seen = True
                    silence_samples = 0
                elif speech_seen:
                    silence_samples += len(samples)
                else:
                    preroll.extend(chunk)
                    del preroll[:-6400]
                if speech_seen:
                    utterance.extend(chunk)
                    if silence_samples >= 6400 or len(utterance) >= 16000 * 2 * 5:
                        if len(utterance) >= 8000:
                            try: jobs.put_nowait(bytes(utterance))
                            except queue.Full: raise RuntimeError('El equipo no procesa el dictado con suficiente rapidez.')
                        utterance.clear()
                        speech_seen = False
                        silence_samples = 0
            elif recognizer.AcceptWaveform(chunk):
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
    mode = sys.argv[2] if len(sys.argv) > 2 else selected_mode()
    if mode not in MODELS: raise SystemExit('Idioma de dictado desconocido')
    if action == 'status':
        data = read()
        data['missing'] = missing(mode)
        data['mode'] = mode
        data['log'] = str(LOG)
        print(json.dumps(data, ensure_ascii=False))
    elif action == 'select':
        if read().get('phase') not in ('installing', 'starting', 'listening'):
            set_mode(mode)
            save(phase='idle')
    elif action == 'install': launch('worker-install', mode)
    elif action == 'start':
        if read().get('phase') in ('installing', 'starting', 'listening'): return
        if missing(mode): save(phase='error', message='Faltan: ' + ', '.join(missing(mode)))
        else:
            LOG.parent.mkdir(parents=True, exist_ok=True)
            env = os.environ.copy()
            if mode == 'mix':
                env['HF_HUB_OFFLINE'] = '1'
            if shutil.which('gcc'):
                library = subprocess.run(['gcc', '-print-file-name=libstdc++.so.6'], capture_output=True, text=True).stdout.strip()
                if os.path.isfile(library):
                    env['LD_LIBRARY_PATH'] = os.path.dirname(library) + ':' + env.get('LD_LIBRARY_PATH', '')
            with LOG.open('a') as log:
                subprocess.Popen([str(PYTHON), str(SCRIPT), 'worker-listen', mode], stdin=subprocess.DEVNULL,
                                 stdout=log, stderr=log, start_new_session=True, env=env)
    elif action == 'stop':
        data = read()
        if data.get('phase') in ('starting', 'listening'):
            try: os.kill(int(data['pid']), signal.SIGTERM)
            except (OSError, ValueError, KeyError): pass
    elif action == 'worker-install': worker_install(mode)
    elif action == 'worker-listen': worker_listen(mode)

if __name__ == '__main__': main()
