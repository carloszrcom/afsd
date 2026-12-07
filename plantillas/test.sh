#!/bin/bash
# AFSD · tests web con salida corta (Vitest, Playwright, TypeScript). Lo copia `afsd init` desde el plugin.
# Uso:  01-TOOLS/build/test.sh                         tests unitarios y de componentes (Vitest), todos
#       01-TOOLS/build/test.sh carrito                 solo los archivos de test cuya ruta contiene «carrito» (varios: a b)
#       01-TOOLS/build/test.sh carrito -t 'vacío'      además, solo los tests cuyo nombre contiene «vacío»
#       01-TOOLS/build/test.sh --e2e [filtro]          tests de extremo a extremo (Playwright, carpeta e2e/); arranca el servidor solo
#       01-TOOLS/build/test.sh --tipos                 compilar: comprobación de tipos (tsc --noEmit), rápido
#       01-TOOLS/build/test.sh --build                 tipos + lint + build de producción (al cerrar una feature)
# Salida: unas pocas líneas («Tests: N ejecutados, F fallidos…» y los fallos). Log completo en $TMPDIR/afsd-test.log
set -u
LIMITE=600   # segundos; si no termina, se corta: probablemente un test colgado
cd "$(dirname "$0")/../.." || exit 1
LOG="${TMPDIR:-/tmp}/afsd-test.log"
JSON="${TMPDIR:-/tmp}/afsd-test.json"
BIN="node_modules/.bin"

[ -f package.json ] || { echo "No hay package.json en $(pwd)."; exit 2; }
[ -d node_modules ] || { echo "Falta node_modules: instala las dependencias (npm install, pnpm install…) y repite."; exit 2; }
command -v node >/dev/null 2>&1 || { echo "No encuentro node en el PATH."; exit 2; }
if   [ -f pnpm-lock.yaml ]; then RUN="pnpm run"
elif [ -f yarn.lock ]; then RUN="yarn run"
elif [ -f bun.lock ] || [ -f bun.lockb ]; then RUN="bun run"
else RUN="npm run"; fi

# Ejecuta "$@" con límite de tiempo, salida al log. Devuelve su código, o 124 si se cortó.
con_limite() {
  set -m
  "$@" > "$LOG" 2>&1 &
  local pid=$!
  set +m
  ( sleep "$LIMITE"; kill -TERM -- "-$pid" 2>/dev/null && touch "$LOG.timeout"; sleep 5; kill -KILL -- "-$pid" 2>/dev/null ) >/dev/null 2>&1 &
  local vigia=$!
  wait "$pid"; local rc=$?
  kill "$vigia" 2>/dev/null; wait "$vigia" 2>/dev/null
  if [ -f "$LOG.timeout" ]; then rm -f "$LOG.timeout"; return 124; fi
  return "$rc"
}
cortado() {
  echo "No terminó en ${LIMITE}s y se ha cortado: probablemente hay un test colgado."
  echo "Aíslalo ejecutando por archivo (test.sh <archivo>) y arréglalo (findBy/waitFor, vi.useFakeTimers, sin red real, sin waitForTimeout)."
  exit 124
}
sin_ansi() { sed -E $'s/\x1b\\[[0-9;]*[a-zA-Z]//g'; }

tipos() {
  if [ ! -f tsconfig.json ]; then echo "Tipos: sin tsconfig.json (no es TypeScript)"; return 0; fi
  [ -x "$BIN/tsc" ] || { echo "Tipos: falta typescript en node_modules"; return 2; }
  # Next genera los tipos de rutas (LayoutProps, PageProps…) en .next/types; sin ellos tsc falla en un proyecto recién creado
  if [ -x "$BIN/next" ]; then "$BIN/next" typegen > "$LOG" 2>&1 || true; fi
  con_limite "$BIN/tsc" --noEmit --pretty false; local rc=$?
  [ "$rc" -eq 124 ] && cortado
  if [ "$rc" -eq 0 ]; then echo "Tipos: OK"; return 0; fi
  local n; n="$(grep -c 'error TS' "$LOG")"
  echo "Tipos: $n error(es)"
  grep 'error TS' "$LOG" | cut -c1-220 | head -n 15
  [ "$n" -gt 15 ] && echo "… y $((n - 15)) más (log: $LOG)"
  [ "$n" -eq 0 ] && head -n 15 "$LOG"
  return "$rc"
}

modo=unit
case "${1:-}" in --e2e) modo=e2e; shift ;; --tipos) modo=tipos; shift ;; --build) modo=build; shift ;; esac

case "$modo" in
  tipos) tipos; exit $? ;;
  build)
    tipos; rt=$?
    rl=0
    if node -e 'process.exit(require("./package.json").scripts?.lint ? 0 : 1)' 2>/dev/null; then
      con_limite $RUN lint; rl=$?
      [ "$rl" -eq 124 ] && cortado
      if [ "$rl" -eq 0 ]; then echo "Lint: OK"
      else echo "Lint: con errores"; sin_ansi < "$LOG" | grep -E '[0-9]+:[0-9]+ +error|^/|✖|Error:' | grep -B1 -E 'error|✖|Error:' | cut -c1-200 | head -n 20; fi
    else echo "Lint: sin script lint (omitido)"; fi
    con_limite $RUN build; rb=$?
    [ "$rb" -eq 124 ] && cortado
    if [ "$rb" -eq 0 ]; then echo "Build: OK"
    else echo "Build: FALLIDO"; sin_ansi < "$LOG" | grep -E -A3 'Failed to compile|Type error|Error:|error TS|Module not found|Build error' | cut -c1-200 | head -n 25; echo "(log: $LOG)"; fi
    [ "$rt" -eq 0 ] && [ "$rl" -eq 0 ] && [ "$rb" -eq 0 ]; exit $? ;;
esac

rm -f "$JSON"; touch "$LOG.inicio"
if [ "$modo" = unit ]; then
  [ -x "$BIN/vitest" ] || { echo "Vitest no está instalado: no hay tests unitarios. Pide a AFSD que lo añada (Comprobaciones de afsd init) o instálalo."; exit 3; }
  con_limite "$BIN/vitest" run --reporter=default --reporter=json --outputFile="$JSON" "$@"; rc=$?
else
  [ -x "$BIN/playwright" ] || { echo "Playwright no está instalado: no hay tests e2e ni capturas automáticas. Pide a AFSD que lo añada."; exit 3; }
  export PLAYWRIGHT_JSON_OUTPUT_NAME="$JSON"
  con_limite "$BIN/playwright" test --reporter=json "$@"; rc=$?
fi
[ "$rc" -eq 124 ] && cortado

node - "$modo" "$JSON" "$rc" "$LOG" "$LOG.inicio" <<'JS'
const fs = require('fs'), path = require('path')
const [modo, json, rcTxt, log, marca] = process.argv.slice(2)
const rc = Number(rcTxt)
const limpio = s => String(s || '').replace(/\x1b\[[0-9;]*[a-zA-Z]/g, '').trim()
const corto = s => limpio(s).split('\n').map(l => l.trim()).filter(Boolean).slice(0, 2).join(' | ').slice(0, 220)
let datos = null
try { datos = JSON.parse(fs.readFileSync(json, 'utf8')) } catch (e) {}
if (!datos) {
  console.log(`Sin resultados (rc=${rc}): no llegó a ejecutar tests. Principio del log:`)
  console.log(limpio(fs.readFileSync(log, 'utf8')).split('\n').filter(l => l.trim()).slice(0, 20).join('\n'))
  process.exit(0)
}
let total = 0, fallos = 0, saltados = 0
const detalles = []
if (modo === 'unit') {
  for (const f of datos.testResults || []) {
    const rel = path.relative(process.cwd(), f.name || '')
    const casos = f.assertionResults || []
    if (f.status === 'failed' && f.message && !casos.some(c => c.status === 'failed')) {
      fallos++; detalles.push(`✘ ${rel}: ${corto(f.message)}`)
    }
    for (const c of casos) {
      total++
      if (['skipped', 'pending', 'todo', 'disabled'].includes(c.status)) { saltados++; continue }
      if (c.status === 'failed') { fallos++; detalles.push(`✘ ${rel} › ${c.fullName || c.title}: ${corto((c.failureMessages || [])[0])}`) }
    }
  }
} else {
  const recorrer = (s, archivo) => {
    for (const sp of s.specs || []) for (const t of sp.tests || []) {
      total++
      if (t.status === 'skipped') { saltados++; continue }
      if (t.status === 'unexpected') {
        fallos++
        const r = (t.results || []).find(r => r.error || (r.errors || []).length) || {}
        const err = r.error || (r.errors || [])[0] || {}
        detalles.push(`✘ ${archivo || s.file} › ${sp.title} [${t.projectName}]: ${corto(err.message)}`)
      }
    }
    for (const h of s.suites || []) recorrer(h, archivo || s.file)
  }
  for (const s of datos.suites || []) recorrer(s, s.file)
  for (const e of datos.errors || []) { fallos++; detalles.push(`✘ ${corto(e.message)}`) }
}
const ejec = total - saltados
if (modo === 'e2e' && detalles.length && detalles.every(d => d.includes("Executable doesn't exist"))) {
  console.log('Playwright no encuentra su navegador: ejecuta `npx playwright install chromium` y repite. (0 tests ejecutados de verdad)')
  process.exit(0)
}
console.log(`Tests: ${ejec} ejecutados, ${fallos} fallidos, ${saltados} saltados`)
for (const d of detalles.slice(0, 10)) console.log(d)
if (detalles.length > 10) console.log(`… y ${detalles.length - 10} fallos más (log: ${log})`)
if (modo === 'e2e') {
  const inicio = fs.statSync(marca).mtimeMs, pngs = []
  const buscar = d => { let es = []; try { es = fs.readdirSync(d, { withFileTypes: true }) } catch (e) { return }
    for (const e of es) { const p = path.join(d, e.name)
      if (e.isDirectory()) { if (e.name !== 'node_modules' && !e.name.startsWith('.')) buscar(p) }
      else if (e.name.endsWith('.png') && fs.statSync(p).mtimeMs > inicio) pngs.push(p) } }
  for (const d of ['test-results', 'e2e']) buscar(d)
  if (pngs.length) { console.log('Capturas nuevas (léelas con Read):'); for (const p of pngs.slice(0, 12)) console.log('  ' + p) }
}
if (ejec === 0) console.log('0 tests ejecutados: no cuenta como prueba (¿filtro sin coincidencias, carpeta sin tests o fallo de compilación?).')
JS
exit "$rc"
