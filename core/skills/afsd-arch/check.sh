#!/bin/bash
# AFSD · comprobación de arquitectura: huella del proyecto + reglas de 02-DOCS/wiki/arquitectura.md
# Uso:  bash 01-TOOLS/arch/check.sh            huella y violaciones (salida corta)
#       bash 01-TOOLS/arch/check.sh --huella   solo la huella actual
#       bash 01-TOOLS/arch/check.sh --tocados  solo lista violaciones en archivos cambiados respecto a HEAD (git, incluye
#                                              los nuevos sin seguimiento); cuenta las anteriores y dice qué retro-specs de
#                                              02-DOCS/specs/_actual/ mencionan esos archivos (para cierres: afsd-close)
# Salida: 0 sin violaciones · 1 con violaciones (con --tocados: solo cuentan las de archivos tocados)
# Reglas comprobables (una línea en la sección Reglas):
#   - R1 <texto> · check: deny <carpeta[,carpeta]> `<regex>`   el patrón no puede aparecer en esas carpetas
#   - R2 <texto> · check: only <carpeta[,carpeta]> `<regex>`   el patrón solo puede aparecer en esas carpetas
#   En las carpetas, `*` vale por un nivel cualquiera: src/features/*/domain
# Compatible con bash 3.2 (macOS). Mira archivos .swift, .kt y .ts/.tsx/.js/.jsx/.mjs/.cjs/.astro/.vue/.svelte (Apple, Android y web);
# la huella incluye Xcode/SPM, Gradle y package.json (nombres de dependencias, sin versiones). Ignora las copias de
# trabajo de Claude Code (`.claude/worktrees/`): son otras ramas del mismo repo, no código de este árbol.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
ARCH="02-DOCS/wiki/arquitectura.md"
MAX=5
EXCL='(^|/)(\.git|\.build|\.swiftpm|DerivedData|Pods|Carthage|build|xcuserdata|\.gradle|\.kotlin|\.idea|\.cxx|node_modules|\.next|\.nuxt|\.svelte-kit|\.astro|\.vercel|\.wrangler|\.turbo|dist|out|coverage|playwright-report|test-results|storybook-static|01-TOOLS|02-DOCS|\.claude/worktrees)(/|$)'

hash12() { if command -v shasum >/dev/null 2>&1; then shasum -a 256; else sha256sum; fi | cut -c1-12; }
code_files() { find . -name node_modules -prune -o \( -name '*.swift' -o -name '*.kt' -o -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' -o -name '*.mjs' -o -name '*.cjs' -o -name '*.astro' -o -name '*.vue' -o -name '*.svelte' \) -type f -print 2>/dev/null | sed 's|^\./||' | grep -Ev "$EXCL" | LC_ALL=C sort; }

gradle_huella() {
  find . \( -name 'settings.gradle' -o -name 'settings.gradle.kts' \) -type f 2>/dev/null | grep -Ev "$EXCL" | LC_ALL=C sort | while IFS= read -r f; do
    echo "# $f"; grep -E '^[[:space:]]*include[[:space:]("]' "$f" | sed 's/^[[:space:]]*//' | LC_ALL=C sort -u
  done
  find . \( -name 'build.gradle' -o -name 'build.gradle.kts' \) -type f 2>/dev/null | grep -Ev "$EXCL" | LC_ALL=C sort | while IFS= read -r f; do
    echo "# $f"; grep -E '^[[:space:]]*(id|alias|kotlin|implementation|api|ksp|kapt|testImplementation|androidTestImplementation)[[:space:](]' "$f" \
      | sed 's/^[[:space:]]*//' | LC_ALL=C sort -u
  done
  find . -name 'libs.versions.toml' -type f 2>/dev/null | grep -Ev "$EXCL" | LC_ALL=C sort | while IFS= read -r f; do
    echo "# $f"; grep -E '(module|id|group) *= *"' "$f" | sed -E 's/,? *version(\.ref)? *= *"[^"]*"//g; s/[[:space:]]+/ /g' | LC_ALL=C sort -u
  done
}

node_huella() {
  find . -name node_modules -prune -o -name package.json -type f -print 2>/dev/null | grep -Ev "$EXCL" | LC_ALL=C sort | while IFS= read -r f; do
    echo "# $f"
    if command -v node >/dev/null 2>&1; then
      node -e 'const p=JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"));for(const k of ["dependencies","devDependencies","peerDependencies","optionalDependencies"])for(const d of Object.keys(p[k]||{}).sort())console.log(k+" "+d);for(const w of [].concat((p.workspaces&&p.workspaces.packages)||p.workspaces||[]))console.log("workspace "+w)' "$f" 2>/dev/null
    else
      grep -oE '"[@a-zA-Z0-9_./-]+"[[:space:]]*:[[:space:]]*"[~^<>=*0-9a-z:./-]' "$f" | sed -E 's/"[[:space:]]*:.*//; s/^"//' | LC_ALL=C sort -u
    fi
  done
}

huella() {
  {
    echo "## carpetas"
    find . -mindepth 1 -maxdepth 2 -type d 2>/dev/null | sed 's|^\./||' | grep -Ev "$EXCL" \
      | grep -Ev '(^|/)\.|\.(xcodeproj|xcworkspace|xcassets|lproj|xcdatamodeld)(/|$)' | LC_ALL=C sort
    echo "## targets y paquetes"
    find . -name project.pbxproj -type f 2>/dev/null | grep -Ev "$EXCL" | LC_ALL=C sort | while IFS= read -r f; do
      grep -E 'productName = |productType = |repositoryURL = ' "$f" | sed 's/^[[:space:]]*//' | LC_ALL=C sort -u
    done
    find . -name Package.swift -type f 2>/dev/null | grep -Ev "$EXCL" | LC_ALL=C sort | while IFS= read -r f; do
      echo "# $f"; grep -E '\.(package|target|testTarget|executableTarget|library)\(' "$f" | sed 's/^[[:space:]]*//'
    done
    g="$(gradle_huella)"
    if [ -n "$g" ]; then echo "## módulos y dependencias (Gradle)"; printf '%s\n' "$g"; fi
    n="$(node_huella)"
    if [ -n "$n" ]; then echo "## paquetes y dependencias (package.json)"; printf '%s\n' "$n"; fi
  } | hash12
}

ACTUAL="$(huella)"
if [ "${1:-}" = "--huella" ]; then echo "$ACTUAL"; exit 0; fi
TOCADOS=""; [ "${1:-}" = "--tocados" ] && TOCADOS=1

if [ ! -f "$ARCH" ]; then echo "Huella: $ACTUAL (no hay $ARCH)"; exit 0; fi
GUARDADA="$(sed -n 's/^Huella: *\([0-9a-f]\{12\}\).*/\1/p' "$ARCH" | head -1)"
if [ -z "$GUARDADA" ]; then echo "Huella: sin guardar (actual: $ACTUAL)"
elif [ "$GUARDADA" = "$ACTUAL" ]; then echo "Huella: igual ($ACTUAL)"
else echo "Huella: cambiada (guardada: $GUARDADA, actual: $ACTUAL)"; fi

TMP="$(mktemp -d 2>/dev/null || mktemp -d -t afsd)"; trap 'rm -rf "$TMP"' EXIT
: > "$TMP/total"; : > "$TMP/n"; : > "$TMP/tocadas"; : > "$TMP/tocados"
if [ -n "$TOCADOS" ]; then
  if git rev-parse --verify -q HEAD >/dev/null 2>&1; then
    { git diff --name-only HEAD; git ls-files --others --exclude-standard; } 2>/dev/null | grep -Ev "$EXCL" | LC_ALL=C sort -u > "$TMP/tocados"
  else
    echo "Aviso: sin git o sin commits; --tocados lista todas las violaciones"; TOCADOS=""
  fi
fi
grep -E '^- R[0-9]+ .*check: (deny|only) ' "$ARCH" | while IFS= read -r line; do
  echo x >> "$TMP/n"
  id="$(printf '%s\n' "$line" | sed -E 's/^- (R[0-9]+).*/\1/')"
  spec="$(printf '%s\n' "$line" | sed -E 's/.*check: //')"
  kind="${spec%% *}"; rest="${spec#* }"; dirs="${rest%% *}"
  regex="$(printf '%s\n' "${rest#* }" | sed -E 's/^`//; s/`[[:space:]]*$//')"
  dirre="$(printf '%s' "$dirs" | sed -E 's/[.]/\\./g; s/[*]/[^\/]+/g; s/,/|/g')"
  : > "$TMP/hits"
  if [ "$kind" = "deny" ]; then
    for d in $(printf '%s' "$dirs" | tr ',' ' '); do
      [ -d "$d" ] || echo "$id aviso: la carpeta $d no existe (regla sin efecto todavía)"
    done
    code_files | grep -E "^($dirre)/" | tr '\n' '\0' | xargs -0 grep -nE "$regex" /dev/null 2>/dev/null > "$TMP/hits"
  else
    code_files | grep -Ev "^($dirre)/" | tr '\n' '\0' | xargs -0 grep -nE "$regex" /dev/null 2>/dev/null > "$TMP/hits"
  fi
  n="$(wc -l < "$TMP/hits" | tr -d ' ')"
  if [ "$n" -gt 0 ] && [ -n "$TOCADOS" ]; then
    awk -F: 'NR==FNR{t[$0]=1;next} ($1 in t)' "$TMP/tocados" "$TMP/hits" > "$TMP/hits_t"
    nt="$(wc -l < "$TMP/hits_t" | tr -d ' ')"
    if [ "$nt" -gt 0 ]; then
      echo "$id $nt violación(es) en archivos tocados [$kind $dirs] (+$((n - nt)) anteriores):"
      sed 's/[[:space:]]\{2,\}/ /g' "$TMP/hits_t" | cut -c1-140 | sed 's/^/  /'
      i=0; while [ "$i" -lt "$nt" ]; do echo x >> "$TMP/tocadas"; i=$((i + 1)); done
    fi
  elif [ "$n" -gt 0 ]; then
    echo "$id $n violación(es) [$kind $dirs]:"
    head -n "$MAX" "$TMP/hits" | sed 's/[[:space:]]\{2,\}/ /g' | cut -c1-140 | sed 's/^/  /'
    [ "$n" -gt "$MAX" ] && echo "  … y $((n - MAX)) más"
  fi
  if [ "$n" -gt 0 ]; then
    i=0; while [ "$i" -lt "$n" ]; do echo x >> "$TMP/total"; i=$((i + 1)); done
  fi
done
REGLAS="$(wc -l < "$TMP/n" | tr -d ' ')"
TOTAL="$(wc -l < "$TMP/total" | tr -d ' ')"
MANUALES="$(grep -E '^- R[0-9]+ ' "$ARCH" | grep -Evc 'check: (deny|only) ')"
if [ -n "$TOCADOS" ]; then
  NT="$(wc -l < "$TMP/tocadas" | tr -d ' ')"
  echo "Reglas: $REGLAS comprobables, $MANUALES manuales · Violaciones: $NT en archivos tocados, $((TOTAL - NT)) anteriores"
  if [ -d 02-DOCS/specs/_actual ] && [ -s "$TMP/tocados" ]; then
    for r in 02-DOCS/specs/_actual/*.md; do
      [ -f "$r" ] || continue
      m="$(while IFS= read -r f; do grep -qF "$f" "$r" && echo "$f"; done < "$TMP/tocados" | head -3 | tr '\n' ' ')"
      [ -n "$m" ] && echo "Retro-spec a revisar: $r (menciona: $m)"
    done
  fi
  [ "$NT" -eq 0 ]
else
  echo "Reglas: $REGLAS comprobables, $MANUALES manuales · Violaciones: $TOTAL"
  [ "$TOTAL" -eq 0 ]
fi
