#!/bin/bash
# AFSD · tests de Android con salida corta (Gradle). Lo copia `afsd init` desde el plugin; ajusta VARIANTE si hace falta.
# Uso:  01-TOOLS/build/test.sh                              tests unitarios (JVM) de todos los módulos
#       01-TOOLS/build/test.sh :app 'com.x.LoginViewModelTest' tests unitarios de un módulo, filtrados (--tests de Gradle; vale '*Login*')
#       01-TOOLS/build/test.sh --ui [:app] [clase]          tests instrumentados en el emulador arrancado
#       01-TOOLS/build/test.sh --shots [:app] [patrón]      graba las capturas de Roborazzi y lista los PNG
#       01-TOOLS/build/test.sh --build [:app]               solo compilar
# Salida: unas pocas líneas («Tests: N ejecutados, F fallidos…» y los fallos). Log completo en $TMPDIR/afsd-test.log
set -u
VARIANTE="Debug"
JDK=""       # vacío = automático. Si Gradle no admite ese JDK, pon aquí uno compatible (p. ej. un JDK 17 o 21)
LIMITE=900   # segundos; si Gradle no termina, se corta: probablemente un test colgado
cd "$(dirname "$0")/../.." || exit 1
LOG="${TMPDIR:-/tmp}/afsd-test.log"

# JDK: JDK de este script → JAVA_HOME → el que usa Android Studio para el proyecto (.gradle/config.properties) → el JBR de Android Studio
if [ -n "$JDK" ]; then export JAVA_HOME="$JDK"
elif [ -z "${JAVA_HOME:-}" ]; then
  j="$(sed -n 's/^java\.home=//p' .gradle/config.properties 2>/dev/null | head -1)"
  for c in "$j" "/Applications/Android Studio.app/Contents/jbr/Contents/Home" "$HOME/Applications/Android Studio.app/Contents/jbr/Contents/Home"; do
    [ -n "$c" ] && [ -d "$c" ] && export JAVA_HOME="$c" && break
  done
fi
SDK="$(sed -n 's/^sdk\.dir=//p' local.properties 2>/dev/null | head -1)"; SDK="${SDK:-${ANDROID_HOME:-$HOME/Library/Android/sdk}}"
command -v adb >/dev/null 2>&1 || export PATH="$PATH:$SDK/platform-tools"

modo=unit
case "${1:-}" in --ui) modo=ui; shift ;; --shots) modo=shots; shift ;; --build) modo=build; shift ;; esac
mod="${1:-}"; filtro="${2:-}"
pref=""; [ -n "$mod" ] && pref="${mod}:"
extra=()
case "$modo" in
  unit)  tarea="test${VARIANTE}UnitTest"; [ -n "$filtro" ] && extra=(--tests "$filtro") ;;
  shots) tarea="recordRoborazzi${VARIANTE}"; [ -n "$filtro" ] && extra=(--tests "$filtro") ;;
  build) tarea="assemble${VARIANTE}" ;;
  ui)    tarea="connected${VARIANTE}AndroidTest"
         [ -n "$filtro" ] && extra=("-Pandroid.testInstrumentationRunnerArguments.class=$filtro")
         if ! adb devices 2>/dev/null | grep -qE '^emulator-[0-9]+[[:space:]]+device$'; then
           echo "No hay ningún emulador arrancado (adb devices). Arranca uno en Android Studio (Device Manager) y repite."; exit 3
         fi ;;
esac

rm -f "$LOG.timeout"; touch "$LOG.inicio"
./gradlew "${pref}${tarea}" "${extra[@]+"${extra[@]}"}" --console=plain -q --continue > "$LOG" 2>&1 &
pid=$!
( sleep "$LIMITE"; kill -TERM "$pid" 2>/dev/null && touch "$LOG.timeout" ) >/dev/null 2>&1 &
vigia=$!
wait "$pid"; rc=$?
kill "$vigia" 2>/dev/null; wait "$vigia" 2>/dev/null

if [ -f "$LOG.timeout" ]; then
  rm -f "$LOG.timeout"; ./gradlew --stop >/dev/null 2>&1
  echo "Gradle no terminó en ${LIMITE}s y se ha cortado: probablemente hay un test colgado."
  echo "Aíslalo ejecutando por módulo o clase (test.sh :módulo 'Clase') y arréglalo (runTest, Turbine, sin collect infinito)."
  exit 124
fi

# Errores de compilación o de Gradle (cortos)
errores=0
if [ "$rc" -ne 0 ]; then
  if grep -A1 'What went wrong' "$LOG" | grep -qE '^[0-9]+(\.[0-9]+)+$|Unsupported class file major version'; then
    echo "Gradle no admite el JDK ${JAVA_HOME:-del sistema}. Pon en JDK= de este script uno compatible"
    echo "(candidatos: /usr/libexec/java_home -V, ~/.gradle/jdks/*/*/Contents/Home) o actualiza el wrapper de Gradle desde Android Studio."
    exit "$rc"
  fi
  grep -E -A2 'What went wrong' "$LOG" | grep -vE '^\* What went wrong|^--$|^$' | head -n 6
  grep -E '^e: |error:|Could not resolve' "$LOG" | head -n 20
  errores=1
fi

case "$modo" in
  build) [ "$rc" -eq 0 ] && echo "BUILD OK (${tarea})" || echo "BUILD FALLIDO (rc=$rc). Log: $LOG"; exit "$rc" ;;
  shots)
    echo "Capturas de Roborazzi (las más recientes):"
    find . -path '*/build/outputs/roborazzi/*' -name '*.png' -newer "$LOG.inicio" 2>/dev/null | grep -v '/\.' | head -n 20
    [ "$rc" -ne 0 ] && echo "Falló (rc=$rc). ¿Tiene el proyecto el plugin de Roborazzi? Log: $LOG"
    exit "$rc" ;;
esac

if [ "$modo" = ui ]; then patron='build/outputs/androidTest-results'; else patron="build/test-results/${tarea}"; fi
base="."; [ -n "$mod" ] && base="./$(printf '%s' "${mod#:}" | tr ':' '/')"
python3 - "$base" "$patron" "$LOG.inicio" "$rc" "$LOG" "$errores" <<'PY'
import os, sys, glob
import xml.etree.ElementTree as ET
base, patron, marca, rc, log, errores = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5], sys.argv[6] == "1"
xmls = [p for p in glob.glob(os.path.join(base, "**", "TEST-*.xml"), recursive=True) if patron in p.replace(os.sep, "/")]
inicio = os.stat(marca).st_mtime_ns
nuevos = [p for p in xmls if os.stat(p).st_mtime_ns > inicio]
nota = ""
if not nuevos and xmls and rc == 0:
    nuevos, nota = xmls, " (sin cambios desde la última ejecución: Gradle no los repitió; son esos resultados)"
total = fallos = saltados = 0
detalles = []
for p in nuevos:
    try:
        raiz = ET.parse(p).getroot()
    except Exception:
        continue
    for suite in ([raiz] if raiz.tag == "testsuite" else raiz.iter("testsuite")):
        for caso in suite.iter("testcase"):
            total += 1
            if caso.find("skipped") is not None:
                saltados += 1
                continue
            err = caso.find("failure")
            if err is None:
                err = caso.find("error")
            if err is not None:
                fallos += 1
                texto = (err.get("message") or err.text or "").strip().splitlines()
                detalles.append("✘ %s.%s: %s" % (caso.get("classname", "").split(".")[-1], caso.get("name"), " | ".join(texto[:2])[:220]))
ejec = total - saltados
print("Tests: %d ejecutados, %d fallidos, %d saltados%s" % (ejec, fallos, saltados, nota))
for d in detalles[:10]:
    print(d)
if len(detalles) > 10:
    print("… y %d fallos más (log: %s)" % (len(detalles) - 10, log))
if ejec == 0:
    print("0 tests ejecutados: no cuenta como prueba (¿filtro sin coincidencias, módulo sin tests o fallo de compilación?).")
    if rc != 0 and not errores:
        with open(log, encoding="utf-8", errors="replace") as f:
            print("".join(f.readlines()[:20]).rstrip())
PY
exit "$rc"
