"""Explicitly requested translation and local stem export."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from urllib.parse import unquote, urlparse


def translate(lines):
    if not shutil.which("trans"):
        raise ValueError("Se necesita translate-shell.")
    result = []
    for i in range(0, len(lines), 12):
        chunk = lines[i:i + 12]
        output = subprocess.run(["trans", "-brief", ":es"], input="\n".join(chunk) + "\n",
                                capture_output=True, text=True, check=True, timeout=45)
        translated = output.stdout.strip().splitlines()
        if len(translated) != len(chunk):
            raise ValueError("La traducción no conserva los versos.")
        result.extend(translated)
    return json.dumps(result, ensure_ascii=False)


def instrumental(url):
    path = Path(unquote(urlparse(url).path))
    if not url.startswith("file://") or not path.is_file():
        raise ValueError("Elige un archivo local.")
    if not shutil.which("demucs"):
        raise ValueError("Se necesita Demucs para separar las voces.")
    folder = Path.home() / "Music" / "Karaoke"
    folder.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=folder) as tmp:
        subprocess.run(["demucs", "--two-stems", "vocals", "-o", tmp, str(path)],
                       stdout=subprocess.DEVNULL, check=True, timeout=1800)
        output = next(Path(tmp).rglob("no_vocals.wav"))
        dest = folder / (path.stem + " (instrumental).wav")
        dest.hardlink_to(output)
    return "Guardado en " + str(dest)


if __name__ == "__main__":
    try:
        action, arg = sys.argv[1:]
        print(translate(json.loads(arg)) if action == "translate" else instrumental(arg))
    except FileExistsError:
        print("El instrumental ya existe en ~/Music/Karaoke.")
        sys.exit(1)
    except ValueError as error:
        print(error)
        sys.exit(1)
    except (OSError, StopIteration, subprocess.SubprocessError):
        print("No se pudo completar la operación.")
        sys.exit(1)
