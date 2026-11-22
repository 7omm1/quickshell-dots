#!/usr/bin/env bash
# Recompila el complemento que hace que la selección siga al ratón.
set -euo pipefail
cd "$(dirname "$0")"
gcc -shared -fPIC -O2 -o libwofi-hover.so wofi-hover.c -ldl
echo "Compilado: $(pwd)/libwofi-hover.so"
