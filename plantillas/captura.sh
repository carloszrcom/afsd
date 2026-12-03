#!/bin/bash
# AFSD · mirar la app en el emulador arrancado gastando pocos tokens.
# Uso:  01-TOOLS/build/captura.sh         guarda una captura PNG y escribe su ruta (léela con la herramienta Read)
#       01-TOOLS/build/captura.sh --ui    árbol de la interfaz resumido: texto, descripción, id, centro [x,y] y si es pulsable
# Para tocar: adb shell input tap <x> <y> · escribir: adb shell input text '<texto>' · atrás: adb shell input keyevent 4
set -u
cd "$(dirname "$0")/../.." || exit 1
SDK="$(sed -n 's/^sdk\.dir=//p' local.properties 2>/dev/null | head -1)"; SDK="${SDK:-${ANDROID_HOME:-$HOME/Library/Android/sdk}}"
command -v adb >/dev/null 2>&1 || export PATH="$PATH:$SDK/platform-tools"
EMU="$(adb devices 2>/dev/null | awk '/^emulator-[0-9]+[[:space:]]+device$/ {print $1; exit}')"
[ -n "$EMU" ] || { echo "No hay ningún emulador arrancado (adb devices). Arranca uno en Android Studio (Device Manager)."; exit 3; }

if [ "${1:-}" = "--ui" ]; then
  adb -s "$EMU" exec-out uiautomator dump /dev/tty 2>/dev/null | python3 -c '
import sys, re
import xml.etree.ElementTree as ET
datos = sys.stdin.read()
datos = datos[datos.find("<?xml"):datos.rfind(">") + 1] if "<?xml" in datos else datos
try:
    raiz = ET.fromstring(datos)
except Exception as e:
    print("No se pudo leer el árbol de la interfaz:", e); sys.exit(1)
n = 0
for nodo in raiz.iter("node"):
    t, d = nodo.get("text", ""), nodo.get("content-desc", "")
    rid = nodo.get("resource-id", "").split("/")[-1]
    pulsable = nodo.get("clickable") == "true" or nodo.get("long-clickable") == "true"
    if not (t or d or rid or pulsable):
        continue
    m = re.findall(r"\d+", nodo.get("bounds", ""))
    centro = "[%d,%d]" % ((int(m[0]) + int(m[2])) // 2, (int(m[1]) + int(m[3])) // 2) if len(m) == 4 else ""
    marcas = [k for k in ("checked", "selected", "focused") if nodo.get(k) == "true"] + ([] if nodo.get("enabled", "true") == "true" else ["deshabilitado"])
    partes = [repr(t) if t else "", ("desc=" + repr(d)) if d else "", ("id=" + rid) if rid else "", centro, "pulsable" if pulsable else ""] + marcas
    print(" · ".join(p for p in partes if p))
    n += 1
    if n >= 80:
        print("… (recortado a 80 elementos)"); break
if n == 0:
    print("Sin elementos con texto, descripción o id. En Compose, añade Modifier.testTag + semantics { testTagsAsResourceId = true } o contentDescription.")
'
  exit $?
fi

OUT="${TMPDIR:-/tmp}/afsd-captura.png"
adb -s "$EMU" exec-out screencap -p > "$OUT" 2>/dev/null && [ -s "$OUT" ] || { echo "No se pudo hacer la captura"; exit 1; }
echo "$OUT"
