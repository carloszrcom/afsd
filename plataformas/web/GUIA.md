# AFSD Web · guía rápida

Arranca siempre con `cwa` (Claude Code con AFSD Web) desde la carpeta del proyecto.
Cada paso termina con **Siguiente** y el prompt exacto: pégalo tal cual (en este chat o en uno nuevo).

## 1. Web nueva
1. `npx create-next-app@latest mi-web --ts --tailwind --eslint --app --src-dir --import-alias "@/*"`, `cd mi-web`, primer commit. AFSD **nunca** crea proyectos.
   Con Astro: `npm create astro@latest mi-web -- --template minimal --install --git`, `cd mi-web`, `npx astro add react tailwind sitemap cloudflare`, `npm i -D @astrojs/check typescript`, primer commit.
2. `afsd init` → copia `test.sh` y `captura.sh`, te ofrece instalar Vitest y Playwright (`sí`), ejecuta los tests una vez y ofrece el commit (`sí`).
3. Chat nuevo: `afsd arch define` → preset `web-next`. Te pregunta qué es (contenido, app con usuarios, juego), datos, pagos e identidad visual: ten a mano un color de marca, una tipografía y 2–3 webs que te gusten. Commit.
4. Primera feature recomendada: `afsd feature diseno-base: tokens de color y tipografía, layout con cabecera y pie, componentes base de shadcn`.
5. Sigue en 3.

## 2. Web que ya estaba en desarrollo
`git switch -c afsd-adopt` → `afsd adopt` (mapa barato + línea base de tests) → opcional `afsd arch define` → revisa `02-DOCS/wiki/arquitectura.md` → commit.

## 3. Feature paso a paso
1. `afsd feature <idea>` → preguntas → `apruebo la spec`
2. Chat nuevo: `afsd plan` → `apruebo el plan` → `empieza por T1 y encadena las tareas de código; para si algo falla`
3. Lo visual: el agente hace capturas a 390 y 1440 px y las revisa; tú mírala con `npm run dev` en tu navegador.
4. Chat nuevo: `afsd close` → `confirmado, todo correcto` → `haz el commit`

## 4. Feature en automático
`afsd auto <idea>` (o `--plan`) → `apruebo la spec` → los subagentes hacen el resto (plan, revisión y tareas difíciles con Opus; código fácil, verificación y cierre con Sonnet) → pruebas lo visual → `confirmado` → `haz el commit`.

## 5. Cambio pequeño
`afsd quick <cambio>`: hasta ~3 archivos, tests + `check.sh` + commit con confirmación.

## 6. Web entera desde el documento de diseño
1. Proyecto creado, documento en `docs/diseno.md` (qué es, páginas, textos, estilo, referencias), commit. `afsd init` → `/clear` → `afsd arch define` → commit.
2. `/clear` → `afsd build plan docs/diseno.md` → preguntas → `apruebo el roadmap` → acepta los permisos (`test.sh`, `captura.sh`, `npx vitest`, `npm run`…).
3. `/afsd:build` (prueba: `/afsd:build con maxSpecs 3`). Progreso en `/workflows`. Mac despierto: `caffeinate -dims` en otra terminal.
   Parar al acabar la spec: `/afsd:stop`; seguir: `/afsd:resume` y `/afsd:build`. Decisiones `[bloqueante]` en `decisions.md`: cámbialas a `[decidido]` y relanza.
4. `/clear` → `afsd build report` → prueba lo que diga → ajustes con `afsd quick` o `afsd feature`. Merge de `afsd/build` tú.

## Publicar
Astro en Cloudflare: la primera vez `npx wrangler login`, crea D1/KV si los usa y `npx wrangler secret put <NOMBRE>` por cada secreto; cada versión, `01-TOOLS/build/test.sh --build` y `npm run deploy` (= `astro build && wrangler deploy`). Detalle: skill `web-astro`, `references/cloudflare.md`.
Next en Vercel: conecta el repositorio en vercel.com (detecta Next solo) y copia las variables de `.env.example` con sus valores en el panel. Cada push a `main` publica; cada rama, una vista previa.

## Si algo va raro
- `afsd lowcost` → nada pasa de Sonnet en este proyecto (`afsd lowcost off` lo quita). Con una orden: `afsd lowcost auto <idea>`, `afsd lowcost build plan <doc.md>`. Solo un lanzamiento: `/afsd:build lowcost`.
- `afsd ping` → plataforma, versión, hooks y proyecto.
- `01-TOOLS/build/test.sh` sale con 124 → test colgado: ejecuta por archivo (`test.sh src/domain/x.test.ts`) para encontrarlo.
- «Playwright no encuentra su navegador» → `npx playwright install chromium`.
- `npm install` con `ERESOLVE` por `@types/node` → `npm i -D @types/node@24`.
- `captura.sh` no arranca el servidor → mira el puerto (`URL_BASE` al principio del script).
- `bash 01-TOOLS/arch/check.sh` → huella y violaciones de arquitectura. `afsd arch sync` → rehace el mapa.
- Estado actual: `02-DOCS/wiki/estado.md`.
