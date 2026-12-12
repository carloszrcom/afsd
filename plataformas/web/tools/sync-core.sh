#!/bin/bash
# AFSD · copia el NÚCLEO común de este plugin a otro plugin de AFSD (p. ej. de afsd-plugin a afsd-android, o al revés).
# El núcleo es igual en todas las plataformas; lo propio de cada una (plataforma.md, presets, skills de código,
# plugin.json, README) no se toca.
# Uso:  bash tools/sync-core.sh --check <otro-plugin>   solo dice qué archivos del núcleo difieren
#       bash tools/sync-core.sh <otro-plugin>           copia el núcleo de aquí al otro
#       bash tools/sync-core.sh --force <otro-plugin>   copia aunque el otro tenga cambios del núcleo sin commit
# Regla: mejora el núcleo en un solo repo, haz commit y sincroniza hacia el otro el mismo día.
set -u
AQUI="$(cd "$(dirname "$0")/.." && pwd)"
CORE="
commands/resume.md
commands/stop.md
hooks/afsd_hook.py
hooks/hooks.json
skills/afsd-adopt/SKILL.md
skills/afsd-arch/SKILL.md
skills/afsd-arch/check.sh
skills/afsd-auto/SKILL.md
skills/afsd-build/SKILL.md
skills/afsd-close/SKILL.md
skills/afsd-feature/SKILL.md
skills/afsd-init/SKILL.md
skills/afsd-lessons/SKILL.md
skills/afsd-ping/SKILL.md
skills/afsd-plan/SKILL.md
skills/afsd-quick/SKILL.md
tools/sync-core.sh
workflows/afsd-build.js
"
modo=copiar; forzar=0
while [ $# -gt 1 ]; do
  case "$1" in --check) modo=check ;; --force) forzar=1 ;; *) echo "Opción desconocida: $1"; exit 2 ;; esac
  shift
done
[ $# -eq 1 ] || { sed -n '5,7p' "$0"; exit 2; }
DEST="$(cd "$1" 2>/dev/null && pwd)" || { echo "No existe: $1"; exit 2; }
[ -f "$DEST/.claude-plugin/plugin.json" ] && [ -f "$DEST/plataforma.md" ] || { echo "$DEST no es un plugin de AFSD (falta plugin.json o plataforma.md)"; exit 2; }
[ "$DEST" != "$AQUI" ] || { echo "Origen y destino son el mismo"; exit 2; }

distintos=""
for f in $CORE; do
  if [ ! -f "$AQUI/$f" ]; then echo "Falta en el origen: $f"; exit 1; fi
  cmp -s "$AQUI/$f" "$DEST/$f" || distintos="$distintos $f"
done
if [ -z "$distintos" ]; then echo "Núcleo idéntico en $(basename "$AQUI") y $(basename "$DEST")."; exit 0; fi
echo "Difieren:"; for f in $distintos; do echo "  $f"; done
[ "$modo" = check ] && exit 1

if [ "$forzar" -eq 0 ] && git -C "$DEST" rev-parse >/dev/null 2>&1; then
  sucios="$(cd "$DEST" && git status --porcelain -- $distintos 2>/dev/null)"
  if [ -n "$sucios" ]; then
    echo "El destino tiene cambios sin commit en archivos del núcleo (se perderían):"; echo "$sucios"
    echo "Haz commit allí (y sincroniza en sentido contrario si son mejoras) o usa --force."; exit 1
  fi
fi
for f in $distintos; do
  mkdir -p "$DEST/$(dirname "$f")"
  cp -p "$AQUI/$f" "$DEST/$f"
done
chmod +x "$DEST/skills/afsd-arch/check.sh" "$DEST/tools/sync-core.sh" 2>/dev/null
echo "Copiados a $DEST. Revisa con: git -C \"$DEST\" diff --stat"
