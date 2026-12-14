#!/bin/bash
# AFSD · qué tests ejecutar según lo que cambió (git), para no pasar la suite completa sin motivo.
# Uso:  bash 01-TOOLS/tests/tests-afectados.sh                cambios respecto a HEAD (incluye los nuevos sin seguimiento)
#       bash 01-TOOLS/tests/tests-afectados.sh --desde <ref>  cambios respecto a <ref> (p. ej. main)
#       bash 01-TOOLS/tests/tests-afectados.sh --todo         fuerza la suite completa (cuando lo pide el usuario)
# Mapa del proyecto: 01-TOOLS/tests/mapa.txt, una regla por línea (`#` comenta):
#   <regex ERE sobre la ruta>  =>  nada | todo | <lo que hay que ejecutar>
#   - Gana la primera regla que encaja; un archivo que no encaja en ninguna cuenta como `todo` (nunca se salta por omisión).
#   - `nada`: no necesita tests (docs, specs…). `todo`: la suite completa, como dice CLAUDE.md.
#   - Lo demás es texto libre: una orden o unos tests. `\1`, `\2`… son los grupos del regex; con ellos, ancla la regla
#     entera (`^…$`), porque se sustituye solo lo que encaja.
#   Ejemplo:
#     ^(02-DOCS|docs)/|\.md$                 => nada
#     ^Tests/([A-Za-z0-9]+)Tests\.swift$     => tests de la suite \1Tests
#     ^tools/scripts/                        => python3 -m unittest discover -s tools/scripts
#     ^Sources/Core/                         => todo
# Sin mapa: 02-DOCS/, .claude/ y *.md → nada; lo demás → todo.
# Salida corta: una línea por acción con cuántos archivos y cuáles, y al final `Decisión: nada | selección | todo`.
# Compatible con bash 3.2 (macOS).
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
MAPA="01-TOOLS/tests/mapa.txt"
DESDE=HEAD
while [ $# -gt 0 ]; do
  case "$1" in
    --desde) DESDE="${2:?falta la ref tras --desde}"; shift 2 ;;
    --todo) echo "Forzado con --todo."; echo "Decisión: todo"; exit 0 ;;
    *) echo "uso: $0 [--desde <ref>] [--todo]"; exit 64 ;;
  esac
done
if ! git rev-parse --git-dir >/dev/null 2>&1; then echo "Sin git: no se sabe qué cambió."; echo "Decisión: todo"; exit 0; fi

CAMBIADOS="$( { git diff --name-only "$DESDE" -- 2>/dev/null; git ls-files --others --exclude-standard; } \
  | grep -Ev '(^|/)(__pycache__/|\.DS_Store$)|\.pyc$' | LC_ALL=C sort -u)"
if [ -z "$CAMBIADOS" ]; then echo "Sin cambios desde $DESDE."; echo "Decisión: nada"; exit 0; fi

recorta() { printf '%s' "$1" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//'; }
PATS=(); ACTS=()
if [ -f "$MAPA" ]; then
  ORIGEN="mapa $MAPA"
  while IFS= read -r l || [ -n "$l" ]; do
    case "$l" in ''|'#'*) continue ;; esac
    case "$l" in *'=>'*) ;; *) echo "regla sin '=>' (se ignora): $l" >&2; continue ;; esac
    PATS+=("$(recorta "${l%%=>*}")"); ACTS+=("$(recorta "${l#*=>}")")
  done < "$MAPA"
else
  ORIGEN="sin mapa: solo docs → nada; crea $MAPA para afinar"
  PATS=('^(02-DOCS|\.claude)/|\.md$'); ACTS=(nada)
fi

D=$'\001'
accion() {
  local f="$1" i=0 a
  while [ $i -lt ${#PATS[@]} ]; do
    if printf '%s\n' "$f" | grep -Eq -- "${PATS[$i]}"; then
      a="${ACTS[$i]}"
      case "$a" in *\\[1-9]*) a="$(printf '%s\n' "$f" | sed -nE "s${D}${PATS[$i]}${D}${a}${D}p")" ;; esac
      printf '%s\n' "$a"; return
    fi
    i=$((i+1))
  done
  echo todo
}

PARES="$(printf '%s\n' "$CAMBIADOS" | while IFS= read -r f; do printf '%s\t%s\n' "$(accion "$f")" "$f"; done)"
N=$(printf '%s\n' "$CAMBIADOS" | wc -l | tr -d ' ')
echo "Tests según el diff desde $DESDE ($N archivos; $ORIGEN):"
# Una línea por acción, en orden de aparición: cuántos archivos y los dos primeros.
printf '%s\n' "$PARES" | awk -F'\t' '
  !($1 in n) { orden[++k] = $1 }
  { n[$1]++; if (n[$1] <= 2) ej[$1] = ej[$1] (n[$1] > 1 ? ", " : "") $2 }
  END { for (i = 1; i <= k; i++) { a = orden[i]; et = (a == "todo") ? "todo (suite completa)" : a
        printf "- %s · %d: %s%s\n", et, n[a], ej[a], (n[a] > 2 ? sprintf(" (+%d)", n[a] - 2) : "") } }'
ACCIONES="$(printf '%s\n' "$PARES" | cut -f1 | LC_ALL=C sort -u)"
if printf '%s\n' "$ACCIONES" | grep -qx todo; then
  echo "Decisión: todo (la suite completa y, además, las órdenes de arriba que no formen parte de ella)"
elif printf '%s\n' "$ACCIONES" | grep -qvx nada; then
  echo "Decisión: selección (solo las órdenes de arriba que no son «nada»; sin suite completa)"
else
  echo "Decisión: nada (no hay tests que ejecutar)"
fi
