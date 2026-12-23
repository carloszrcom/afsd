#!/bin/bash
# AFSD · monta el plugin de cada plataforma en dist/<plataforma> = core/ + plataformas/<plataforma>/.
# dist/ no se versiona ni se edita a mano: se regenera entero desde las fuentes.
# Uso:  bash tools/build.sh                 monta todas las plataformas
#       bash tools/build.sh android web     solo esas
#       bash tools/build.sh -q android      sin mensajes (para los alias de ~/.zshrc)
set -eu
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
callado=0
[ "${1:-}" = "-q" ] && { callado=1; shift; }
if [ $# -eq 0 ]; then
  set -- $(cd "$RAIZ/plataformas" && ls -d */ | tr -d /)
fi
listar() { (cd "$1" && find . -type f ! -name .DS_Store ! -name '*.pyc' ! -name debug.log | sed 's|^\./||' | sort); }

for p in "$@"; do
  PLAT="$RAIZ/plataformas/$p"
  [ -f "$PLAT/.claude-plugin/plugin.json" ] && [ -f "$PLAT/plataforma.md" ] \
    || { echo "plataformas/$p no es una plataforma de AFSD (falta plugin.json o plataforma.md)"; exit 2; }
  choques="$(comm -12 <(listar "$RAIZ/core") <(listar "$PLAT"))"
  [ -z "$choques" ] || { echo "plataformas/$p repite archivos del núcleo (edítalos solo en core/):"; echo "$choques"; exit 1; }

  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  rsync -a --exclude .DS_Store --exclude '__pycache__' --exclude debug.log "$RAIZ/core/" "$TMP/"
  rsync -a --exclude .DS_Store "$PLAT/" "$TMP/"
  chmod +x "$TMP/skills/afsd-arch/check.sh" "$TMP/skills/afsd-close/tests-afectados.sh"
  [ -d "$TMP/plantillas" ] && chmod +x "$TMP"/plantillas/*.sh 2>/dev/null || true
  # Órdenes bajo demanda: si el plugin.json de la plataforma carga hooks/bajo-demanda.json, las skills afsd-* salen de skills/
  # (sus descripciones dejan de ocupar contexto) y el hook dice dónde leer la que se pide. Si no, ese archivo sobra.
  if grep -q 'hooks/bajo-demanda.json' "$TMP/.claude-plugin/plugin.json"; then
    mkdir -p "$TMP/ordenes" && mv "$TMP"/skills/afsd-* "$TMP/ordenes/"
  else
    rm -f "$TMP/hooks/bajo-demanda.json"
  fi
  mkdir -p "$RAIZ/dist/$p"
  # --delete quita lo que ya no está en las fuentes; debug.log y la caché de python se conservan.
  rsync -a --delete --exclude debug.log --exclude '__pycache__' "$TMP/" "$RAIZ/dist/$p/"
  rm -rf "$TMP"; trap - EXIT
  [ "$callado" -eq 1 ] || echo "dist/$p listo ($(listar "$RAIZ/dist/$p" | wc -l | tr -d ' ') archivos)"
done
