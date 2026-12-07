#!/bin/bash
# AFSD · mirar la web en el navegador (Chromium de Playwright, sin ventana) gastando pocos tokens.
# Uso:  01-TOOLS/build/captura.sh [ruta]                capturas PNG a 390 px (móvil) y 1440 px (escritorio); escribe sus rutas (léelas con Read)
#       01-TOOLS/build/captura.sh [ruta] --movil        solo móvil   (--escritorio: solo escritorio)
#       01-TOOLS/build/captura.sh [ruta] --completa     página entera, no solo lo que cabe en pantalla (imágenes más largas: úsalo poco)
#       01-TOOLS/build/captura.sh --ui [ruta]           árbol de accesibilidad resumido (roles, nombres, enlaces): comprobar textos y botones sin imagen
# ruta: /, /precios, /productos/1… (por defecto /). Si el servidor de desarrollo no responde, lo arranca, captura y lo para.
# También dice el código HTTP y los errores de la consola del navegador.
set -u
URL_BASE="http://localhost:3000"   # el del servidor de desarrollo (Next 3000, Vite 5173, Astro 4321)
ESPERA=90                          # segundos máximos para que arranque el servidor de desarrollo
export ASTRO_DEV_BACKGROUND=0      # Astro 7 se va a segundo plano si detecta un agente; aquí lo arrancamos y paramos nosotros
cd "$(dirname "$0")/../.." || exit 1
OUT="${TMPDIR:-/tmp}"

ui=0; tam="ambos"; completa=0; ruta="/"
for a in "$@"; do
  case "$a" in
    --ui) ui=1 ;; --movil) tam="movil" ;; --escritorio) tam="escritorio" ;; --completa) completa=1 ;;
    -*) echo "Opción desconocida: $a"; exit 2 ;;
    *) ruta="$a" ;;
  esac
done

node -e 'try{require.resolve("playwright")}catch(e){require.resolve("@playwright/test")}' 2>/dev/null \
  || { echo "Playwright no está instalado en el proyecto (npm i -D @playwright/test && npx playwright install chromium)."; exit 3; }

responde() { curl -s -o /dev/null -m 3 "$URL_BASE" 2>/dev/null; }
servidor=""
parar() { [ -n "$servidor" ] && kill -TERM -- "-$servidor" 2>/dev/null; servidor=""; }
trap parar EXIT
if ! responde; then
  if   [ -f pnpm-lock.yaml ]; then RUN="pnpm run"
  elif [ -f yarn.lock ]; then RUN="yarn run"
  elif [ -f bun.lock ] || [ -f bun.lockb ]; then RUN="bun run"
  else RUN="npm run"; fi
  set -m
  $RUN dev > "$OUT/afsd-dev.log" 2>&1 &
  servidor=$!
  set +m
  i=0
  until responde; do
    sleep 1; i=$((i + 1))
    if ! kill -0 "$servidor" 2>/dev/null || [ "$i" -ge "$ESPERA" ]; then
      echo "El servidor de desarrollo no arrancó en $URL_BASE (${i}s). Últimas líneas de $OUT/afsd-dev.log:"
      tail -n 12 "$OUT/afsd-dev.log"
      echo "Si usa otro puerto, cambia URL_BASE al principio de este script."
      exit 1
    fi
  done
  echo "(servidor de desarrollo arrancado para la captura; se para al terminar)"
fi

node - "$URL_BASE" "$ruta" "$ui" "$tam" "$completa" "$OUT" <<'JS'
const [base, ruta, ui, tam, completa, out] = process.argv.slice(2)
let pw
try { pw = require('playwright') } catch (e) { pw = require('@playwright/test') }
const TAMANOS = { movil: { width: 390, height: 844 }, escritorio: { width: 1440, height: 900 } }
const url = new URL(ruta, base).href
const nombre = (ruta.replace(/[^a-zA-Z0-9]+/g, '-').replace(/^-|-$/g, '') || 'inicio').slice(0, 40)
;(async () => {
  let navegador
  try { navegador = await pw.chromium.launch() } catch (e) {
    console.log('No se pudo abrir Chromium de Playwright: ' + String(e.message).split('\n')[0])
    console.log('Instálalo con: npx playwright install chromium'); process.exit(3)
  }
  const errores = []
  const abrir = async (t, movil) => {
    const ctx = await navegador.newContext({ viewport: TAMANOS[t], deviceScaleFactor: 1, isMobile: movil, hasTouch: movil })
    const page = await ctx.newPage()
    page.on('console', m => { if (m.type() === 'error') errores.push(m.text().split('\n')[0].slice(0, 200)) })
    page.on('pageerror', e => errores.push('excepción: ' + String(e.message).split('\n')[0].slice(0, 200)))
    const r = await page.goto(url, { waitUntil: 'load', timeout: 45000 })
    await page.waitForLoadState('networkidle', { timeout: 5000 }).catch(() => {})
    await page.evaluate(() => document.fonts && document.fonts.ready).catch(() => {})
    await page.waitForTimeout(300)
    return { page, estado: r ? r.status() : '?' }
  }
  try {
    if (ui === '1') {
      const { page, estado } = await abrir('escritorio', false)
      console.log(`${url} · HTTP ${estado} · título: ${await page.title()}`)
      const arbol = (await page.locator('body').ariaSnapshot()).split('\n')
      console.log(arbol.slice(0, 120).map(l => l.length > 160 ? l.slice(0, 157) + '…' : l).join('\n'))
      if (arbol.length > 120) console.log(`… (recortado: ${arbol.length} líneas)`)
    } else {
      for (const t of tam === 'ambos' ? ['movil', 'escritorio'] : [tam]) {
        const { page, estado } = await abrir(t, t === 'movil')
        const archivo = `${out.replace(/\/$/, '')}/afsd-captura-${nombre}-${t}.png`
        await page.screenshot({ path: archivo, fullPage: completa === '1' })
        const desborda = await page.evaluate(() => document.documentElement.scrollWidth > window.innerWidth + 1)
        console.log(`${archivo}  (${t} ${TAMANOS[t].width}px · HTTP ${estado}${desborda ? ' · ⚠ desborda en horizontal' : ''})`)
      }
    }
  } catch (e) {
    console.log('Falló la captura de ' + url + ': ' + String(e.message).split('\n')[0]); process.exitCode = 1
  }
  const unicos = [...new Set(errores)]
  if (unicos.length) { console.log(`Errores de consola (${unicos.length}):`); for (const e of unicos.slice(0, 5)) console.log('  ' + e) }
  await navegador.close()
})()
JS
