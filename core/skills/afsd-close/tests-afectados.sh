#!/bin/bash
# AFSD · qué tests ejecutar según lo que cambió (git), para no pasar la suite completa sin motivo.
# Uso:  bash 01-TOOLS/tests/tests-afectados.sh                cambios respecto a HEAD (incluye los nuevos sin seguimiento)
#       bash 01-TOOLS/tests/tests-afectados.sh --desde <ref>  cambios respecto a <ref> (p. ej. main)
#       bash 01-TOOLS/tests/tests-afectados.sh --todo         fuerza la suite completa (cuando lo pide el usuario)
#       bash 01-TOOLS/tests/tests-afectados.sh --registrar "<acción>" "<N> pasados, <M> fallidos"
#            anota el resultado de una acción de la lista (texto exacto, o `todo` para la suite completa) junto a la
#            huella del código afectado. Si después nada de ese código cambia, la acción sale «ya verde» y, si lo están
#            todas, la decisión es `registrada`: el cierre cita el registro en vez de repetir los tests.
#            El registro es local (`.git/afsd-tests.txt`, últimas 200 líneas): no entra en ningún commit.
#       … --registrar "<acción>" "<N> pasados, <M> fallidos" --rojos "<id1>,<id2>"
#            con fallos: nombra los tests que fallaron. Si son exactamente M y todos están en
#            01-TOOLS/tests/rojos-conocidos.txt (un id por línea, `#` comenta: fallos ya presentes en la línea base),
#            se registra como verde («N pasados, 0 fallidos (M conocidos)»). Si alguno no está, es una regresión.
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
# Salida corta: una línea por acción con cuántos archivos y cuáles, y al final `Decisión: nada | selección | todo | registrada`.
# Compatible con bash 3.2 (macOS).
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
MAPA="01-TOOLS/tests/mapa.txt"
DESDE=HEAD
REG_ACC=""; REG_RES=""; REG_ROJOS=""
ROJOS="01-TOOLS/tests/rojos-conocidos.txt"
while [ $# -gt 0 ]; do
  case "$1" in
    --desde) DESDE="${2:?falta la ref tras --desde}"; shift 2 ;;
    --todo) echo "Forzado con --todo."; echo "Decisión: todo"; exit 0 ;;
    --registrar)
      REG_ACC="${2:?falta la acción tras --registrar}"; REG_RES="${3:?falta el resultado: \"<N> pasados, <M> fallidos\"}"; shift 3
      printf '%s\n' "$REG_RES" | grep -Eq '^[0-9]+ pasados?, [0-9]+ fallidos?$' \
        || { echo "resultado con otro formato: usa \"<N> pasados, <M> fallidos\" (contados en el log real)"; exit 64; } ;;
    --rojos) REG_ROJOS="${2:?falta la lista tras --rojos}"; shift 2 ;;
    *) echo "uso: $0 [--desde <ref>] [--todo] [--registrar \"<acción>\" \"<N> pasados, <M> fallidos\" [--rojos \"<id>,…\"]]"; exit 64 ;;
  esac
done
if ! git rev-parse --git-dir >/dev/null 2>&1; then echo "Sin git: no se sabe qué cambió."; echo "Decisión: todo"; exit 0; fi

CAMBIADOS="$( { git diff --name-only "$DESDE" -- 2>/dev/null; git ls-files --others --exclude-standard; } \
  | grep -Ev '(^|/)(__pycache__/|\.DS_Store$)|\.pyc$' | LC_ALL=C sort -u)"
if [ -z "$CAMBIADOS" ]; then
  [ -n "$REG_ACC" ] && { echo "Sin cambios desde $DESDE: no hay nada que registrar."; exit 0; }
  echo "Sin cambios desde $DESDE."; echo "Decisión: nada"; exit 0
fi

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
ACCIONES="$(printf '%s\n' "$PARES" | cut -f1 | LC_ALL=C sort -u)"

# Registro de resultados: huella = ref de partida + contenido de los archivos cambiados que piden tests
# (los `nada`, como specs y docs, no cuentan: marcar la spec al cerrar no invalida un test ya verde).
hash12() { if command -v shasum >/dev/null 2>&1; then shasum -a 256; else sha256sum; fi | cut -c1-12; }
HUELLA="$( { git rev-parse -q --verify "$DESDE" 2>/dev/null
  printf '%s\n' "$PARES" | awk -F'\t' '$1 != "nada" { print $2 }' | while IFS= read -r f; do
    echo "## $f"; if [ -f "$f" ]; then cat "$f"; else echo "(borrado)"; fi
  done; } | hash12)"
REG="$(git rev-parse --git-path afsd-tests.txt)"
if [ -n "$REG_ACC" ]; then
  if [ "$REG_ACC" = nada ] || ! printf '%s\n' "$ACCIONES" | grep -qxF -- "$REG_ACC"; then
    echo "«${REG_ACC}» no es una acción de la lista actual; copia el texto exacto de una de estas:"
    printf '%s\n' "$ACCIONES" | grep -vx nada | sed 's/^/  /'; exit 64
  fi
  M_FALL="$(printf '%s' "$REG_RES" | sed -E 's/.*, ([0-9]+) fallidos?$/\1/')"
  if [ "$M_FALL" -gt 0 ] && [ -n "$REG_ROJOS" ]; then
    NUEVOS=""; K=0; IFS_ANT="$IFS"; IFS=$'\n'
    for r in $(printf '%s' "$REG_ROJOS" | tr ',' '\n' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//'); do
      K=$((K + 1))
      [ -f "$ROJOS" ] && grep -v '^#' "$ROJOS" | sed -E 's/[[:space:]]+$//' | grep -qxF -- "$r" || NUEVOS="$NUEVOS $r"
    done; IFS="$IFS_ANT"
    if [ -z "$NUEVOS" ] && [ "$K" -eq "$M_FALL" ]; then
      REG_RES="$(printf '%s' "$REG_RES" | sed -E 's/, [0-9]+ fallidos?$//'), 0 fallidos ($M_FALL conocidos)"
    elif [ -n "$NUEVOS" ]; then
      echo "Regresión: no están en $ROJOS:$NUEVOS (se registra como fallo)."
    else
      echo "--rojos nombra $K tests y el resultado dice $M_FALL fallidos: se registra como fallo."
    fi
  fi
  printf '%s\t%s\t%s\t%s\n' "$(date '+%Y-%m-%d %H:%M')" "$HUELLA" "$REG_ACC" "$REG_RES" >> "$REG"
  tail -n 200 "$REG" > "$REG.tmp" && mv "$REG.tmp" "$REG"
  echo "Registrado: $REG_ACC · $REG_RES · huella $HUELLA"; exit 0
fi
# «Ya verde»: la última línea registrada de esa acción tiene esta huella, ≥ 1 pasado y 0 fallidos.
verde() {
  [ -f "$REG" ] || return 1
  awk -F'\t' -v a="$1" -v h="$HUELLA" '$3 == a { u = $0; uh = $2; ur = $4; uf = $1 }
    END { if (u != "" && uh == h && ur ~ /^[1-9][0-9]* pasados?, 0 fallidos?( \([0-9]+ conocidos?\))?$/) { print uf " · " ur; ok = 1 } exit !ok }' "$REG"
}
N=$(printf '%s\n' "$CAMBIADOS" | wc -l | tr -d ' ')
echo "Tests según el diff desde $DESDE ($N archivos; $ORIGEN; huella $HUELLA):"
# Una línea por acción, en orden de aparición: cuántos archivos y los dos primeros.
printf '%s\n' "$PARES" | awk -F'\t' '
  !($1 in n) { orden[++k] = $1 }
  { n[$1]++; if (n[$1] <= 2) ej[$1] = ej[$1] (n[$1] > 1 ? ", " : "") $2 }
  END { for (i = 1; i <= k; i++) { a = orden[i]; et = (a == "todo") ? "todo (suite completa)" : a
        printf "- %s · %d: %s%s\n", et, n[a], ej[a], (n[a] > 2 ? sprintf(" (+%d)", n[a] - 2) : "") } }'
PENDIENTES=0; VERDES=""
while IFS= read -r a; do
  [ "$a" = nada ] && continue
  if v="$(verde "$a")"; then VERDES="$VERDES- ya verde con este mismo código: $a · $v"$'\n'; else PENDIENTES=$((PENDIENTES + 1)); fi
done <<EOF
$ACCIONES
EOF
[ -n "$VERDES" ] && printf '%s' "$VERDES"
if printf '%s\n' "$ACCIONES" | grep -qvx nada && [ "$PENDIENTES" -eq 0 ]; then
  echo "Decisión: registrada (todas las órdenes de arriba ya pasaron con este mismo código; cita las líneas «ya verde» como prueba, sin volver a ejecutarlas)"
elif printf '%s\n' "$ACCIONES" | grep -qx todo; then
  echo "Decisión: todo (la suite completa y, además, las órdenes de arriba que no formen parte de ella ni estén «ya verde»)"
elif printf '%s\n' "$ACCIONES" | grep -qvx nada; then
  echo "Decisión: selección (solo las órdenes de arriba que no son «nada» ni «ya verde»; sin suite completa)"
else
  echo "Decisión: nada (no hay tests que ejecutar)"
fi
