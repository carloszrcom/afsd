# Plataforma: Web (Next.js o Astro · TypeScript · Tailwind · shadcn/ui)
Adaptador de plataforma de AFSD. Las skills del núcleo son iguales en todos los plugins de AFSD; lo propio de cada plataforma vive solo aquí.
Lo leen `afsd init`/`afsd adopt` (una vez por proyecto), `afsd arch` y `afsd build plan`. En el día a día no se lee: lo necesario queda copiado en `02-DOCS/wiki/reglas.md` del proyecto.

- Extensiones de código: .ts, .tsx, .js, .jsx, .mjs, .css, .astro
- IDE: el que use el usuario (VS Code, Cursor, WebStorm); AFSD trabaja desde la terminal
- Dispositivo de pruebas: el navegador Chromium de Playwright (sin ventana), a 390 px (móvil) y 1440 px (escritorio)
- Preset de arquitectura: web-next (Next.js) · web-astro (si `package.json` tiene `astro`; ver **Astro** al final)

## Proyecto
Debe existir ya un proyecto web con `package.json` en la raíz y `node_modules/` instalado.
Si no existe: «Crea primero el proyecto con `npx create-next-app@latest <nombre> --ts --tailwind --eslint --app --src-dir --import-alias "@/*"`, entra en la carpeta, haz el primer commit y vuelve a lanzar `afsd <init|adopt>`». **Nunca crees el proyecto de la app** ni cambies su `package.json` (scripts, `name`, versiones) desde `init` o `adopt`, salvo lo que pide **Comprobaciones** y con su sí.
Si el proyecto no es Next.js (Vite, Astro, Remix…), sigue: todo vale salvo el preset, y en `captura.sh` hay que ajustar `URL_BASE` al puerto de su servidor de desarrollo (Vite 5173, Astro 4321).
**Astro** (`astro` en `package.json`): sigue la sección **Astro** al final, que sustituye a lo propio de Next en cada apartado.
Gestor de paquetes: el del archivo de bloqueo (`package-lock.json` → npm, `pnpm-lock.yaml` → pnpm, `yarn.lock` → yarn, `bun.lock`/`bun.lockb` → bun). Úsalo siempre; nunca mezcles.

## test.sh
Copia desde la carpeta `plantillas/` de la raíz del plugin, sin reescribirlos: `test.sh` → `01-TOOLS/build/test.sh` y `captura.sh` → `01-TOOLS/build/captura.sh` (`chmod +x` a los dos y, si hay git, `git update-index --chmod=+x`).
- `captura.sh`: si el servidor de desarrollo no usa `http://localhost:3000`, cambia `URL_BASE` y dilo.
- Ejecuta `01-TOOLS/build/test.sh` una vez (después de **Comprobaciones**): es la línea base de tests.
Línea **Comandos** de Actual en `arquitectura.md`: `Comandos: tests con 01-TOOLS/build/test.sh (--tipos compilar, --e2e Playwright, --build tipos+lint+build) · capturas con 01-TOOLS/build/captura.sh · arquitectura con bash 01-TOOLS/arch/check.sh · navegador: Chromium de Playwright`.

## Comprobaciones
Una sola vez; si fallan, para y dilo con el arreglo, sin seguir:
- **Dependencias instaladas.** Existe `node_modules/`. Si no: «Ejecuta `<gestor> install`».
- **Hay tests unitarios (Vitest).** Si `node_modules/.bin/vitest` no existe (la plantilla de Next no lo trae), avisa de que sin tests AFSD no puede verificar nada y ofrece instalarlo tú, solo con su sí, como decisión `D-NN`:
  `<gestor> add -D vitest @vitejs/plugin-react vite-tsconfig-paths jsdom @testing-library/react @testing-library/dom @testing-library/user-event @testing-library/jest-dom` (con npm: `npm i -D …`),
  Si npm falla con `ERESOLVE` por `@types/node` (la plantilla trae `^20` y Vitest pide 22 o más), antes `npm i -D @types/node@24` (es lo que instala la guía de Vitest de Next).
  `vitest.config.mts` con `plugins: [tsconfigPaths(), react()]`, `test: { environment: 'jsdom', setupFiles: ['./vitest.setup.ts'], include: ['src/**/*.test.{ts,tsx}'], testTimeout: 10000, hookTimeout: 10000 }`,
  `vitest.setup.ts` con `import '@testing-library/jest-dom/vitest'` y `vi.mock('server-only', () => ({}))` (si no, todo test que importe algo de `src/server` falla), en `tsconfig.json` `"types": ["vitest/globals"]` solo si se usan globals (mejor importar de `vitest`), el script `"test": "vitest run"` si no hay uno, y un test de ejemplo `src/domain/ejemplo.test.ts`. Después, `test.sh` debe decir «Tests: 1 ejecutados…».
- **Playwright (recomendado; sin él no hay capturas).** Si no está `node_modules/.bin/playwright`, ofrécelo igual (solo con su sí, `D-NN`): `<gestor> add -D @playwright/test`, `npx playwright install chromium`, `playwright.config.ts` con `testDir: 'e2e'`, `use: { baseURL: 'http://localhost:3000' }`, proyectos `movil` (390×844) y `escritorio` (1440×900) con Chromium, y `webServer: { command: '<gestor> run dev', url: 'http://localhost:3000', reuseExistingServer: true, timeout: 120000 }`; en `.gitignore`, `test-results/` y `playwright-report/`. Si el usuario dice que no, avisa de que los criterios visuales quedarán `[~]`.
- **Compila.** `01-TOOLS/build/test.sh --tipos` termina en «Tipos: OK». Si no, enseña los errores: no sigas sobre un proyecto que no compila.

## gitignore
`node_modules/`, `.next/`, `out/`, `dist/`, `coverage/`, `test-results/`, `playwright-report/`, `.env*` (con `!.env.example`), `*.tsbuildinfo`, `next-env.d.ts`, `.vercel/`, `.DS_Store`

## Bloque CLAUDE.md
Líneas propias de la plataforma para el bloque `## AFSD` (`afsd-init` paso 5 dice dónde van):
```
- Compilar y tests: siempre con `01-TOOLS/build/test.sh` (filtra la salida para gastar pocos tokens; `npx vitest`/`npx playwright` directos solo para lo que el script no cubra). En cada tarea: `01-TOOLS/build/test.sh --tipos` (compilar) y `01-TOOLS/build/test.sh <ruta o parte del nombre del archivo de test>` (solo los de la tarea), no todos; suite completa: `01-TOOLS/build/test.sh`, y `--e2e` si hay Playwright; al cerrar una feature, `--build` (tipos, lint y build de producción). Cuenta los tests en su línea «Tests: N ejecutados, F fallidos»: 0 ejecutados nunca vale como prueba.
- Lo visual: `01-TOOLS/build/captura.sh <ruta>` hace capturas a 390 px y 1440 px en Chromium (arranca el servidor de desarrollo si no está) y escribe la ruta de los PNG: léelos con Read y juzga contra el criterio y la skill `web`, guía `diseno`. `captura.sh --ui <ruta>` da el árbol de accesibilidad (roles y nombres), más barato que una imagen para comprobar textos, enlaces y botones. Interacciones (clics, formularios): test de Playwright en `e2e/`. Si tienes las herramientas de Chrome del usuario, úsalas solo si él lo pide.
- Next.js: esta versión puede no ser la que conoces. Antes de usar una API de Next de la que no estés seguro, lee su guía en `node_modules/next/dist/docs/` (ver `AGENTS.md`, que reescribe `next dev`: commitéalo) y respeta los avisos de obsoleto. Con `cacheComponents`, los datos del momento (sesión, `cookies()`, BD) van dentro de `<Suspense>`; si no, `next build` falla.
- Diseño: toda pantalla sigue la skill `web`, guía `diseno` (tokens de Tailwind en `globals.css`, componentes de `src/components/ui` de shadcn, estados vacío, cargando y error, móvil primero, accesible). Nada de colores, tamaños o sombras sueltos fuera de los tokens.
- Tests que no se cuelgan: Vitest con `testTimeout` en la config; esperas con `findBy*`/`waitFor` (tienen límite), nunca un `while` o un `setTimeout` para esperar; temporizadores con `vi.useFakeTimers()`; nada de red real en tests unitarios (fakes de los repositorios o `msw`). Playwright: esperas con `expect(locator)` (auto-espera con límite), nunca `page.waitForTimeout`. Si `test.sh` corta por tiempo (salida 124), ejecuta por archivo para aislar el colgado y arréglalo antes de seguir.
- Proyecto: usa el gestor de paquetes del archivo de bloqueo; dependencias nuevas con su línea en `decisions.md`; no cambies versiones mayores (Next, React, Tailwind) ni `tsconfig.json`/`next.config.*` sin una spec que lo pida. Secretos solo en `.env.local` (nunca en el código ni en git; los nombres, en `.env.example`); lo que lleva `NEXT_PUBLIC_` llega al navegador.
- Captura autónoma (lo visual, sin el usuario): escenarios solo en desarrollo (`?escenario=<nombre>`) que montan la situación; Playwright los abre, guarda `page.screenshot()` (o vídeo) y vuelca la consola a un archivo. Mira los PNG leyéndolos.
```

## CLAUDE.md mínimo
`CLAUDE.md` se paga en cada turno de cada chat y de cada agente; el detalle, solo cuando hace falta:
- `02-DOCS/wiki/reglas.md`: `# Reglas de trabajo` y debajo el bloque completo de `afsd-init` paso 5 con las líneas de **Bloque CLAUDE.md** (en Astro, las de su sección), sin resumir.
- `CLAUDE.md`: solo el contenido de `plantillas/CLAUDE.md` (raíz del plugin), tal cual.

## Mapa
Fuentes de `afsd arch sync`, además de `README`/`docs`, árbol de carpetas y `git log`: `package.json` (scripts y dependencias) · `next.config.*`, `tsconfig.json` (alias `@/`), `components.json` (shadcn) · árbol de rutas `src/app/**/{page,layout,route}.tsx?` · `proxy.ts` (o `middleware.ts`, su nombre antiguo) · `prisma/schema.prisma` o `drizzle.config.*` · búsquedas puntuales (`'use client'`, `'use server'`, `export async function (GET|POST)`, `generateMetadata`, `revalidate`, `@revenuecat/purchases-js`, `stripe`, `next-auth`, `@supabase`).

## Tecnología
Referencia: Next.js (App Router) con React Server Components, TypeScript estricto, Tailwind CSS con tokens en `globals.css`, shadcn/ui (sobre Base UI o Radix, según el estilo que elija `shadcn init`) para los componentes, `lucide-react` para iconos, Zod para validar en los bordes (formularios, Server Actions, respuestas de API), Vitest + Testing Library, Playwright. Datos, si hacen falta: Drizzle (o Prisma) sobre Postgres; auth con Auth.js o la del proveedor de datos. Despliegue: Vercel.
Para que se pueda probar sin personas: la lógica (reglas de negocio, cálculos, validaciones, estado de un juego) va en TypeScript puro en `src/domain` con tests de Vitest; las páginas y componentes, finos por encima, con tests de Testing Library para el comportamiento y capturas de `captura.sh` o Playwright para lo visual.

## Pagos
- Interfaz en domain: `interface PurchaseService` (`src/domain/pagos/`). Stub en data: `StubPurchaseService`. Composición en `src/server/container.ts` (servidor) o en un proveedor de React en `src/components/providers/` (cliente).
- Regla de pagos en `arquitectura.md`: `check: only src/data,src/server` con `from ['"](@revenuecat/purchases-js|stripe|@stripe/)`.
- Spec aparcada `pagos-revenuecat/01-revenuecat.md`: RevenueCat Web Billing (`@revenuecat/purchases-js`, cobra con Stripe y comparte los *entitlements* con las apps de iOS y Android del mismo proyecto de RevenueCat) con `RevenueCatPurchaseService` en data que sustituye al stub en la composición; `appUserID` = el id del usuario autenticado (sin login no hay compras en web); API key pública en `NEXT_PUBLIC_REVENUECAT_API_KEY` (`.env.local`, y en `.env.example` el nombre); productos y ofertas en RevenueCat enlazados a la cuenta de Stripe; pruebas en modo *sandbox* de Stripe; comprobar el derecho también en el servidor (API REST de RevenueCat o *webhooks*) antes de servir contenido de pago. Si la web no tiene app hermana, la alternativa es Stripe directo (Checkout + *webhook* `checkout.session.completed` en un Route Handler): anótalo como decisión al reactivar la spec.

## Permisos
Además de los comunes que propone `afsd build plan`: `"Bash(01-TOOLS/build/test.sh *)"`, `"Bash(01-TOOLS/build/captura.sh *)"`, `"Bash(npx vitest *)"`, `"Bash(npx playwright *)"`, `"Bash(npx tsc *)"`, `"Bash(npm run *)"` (o el gestor del proyecto: `"Bash(pnpm *)"`…), `"Bash(node *)"`.

## Astro
Para proyectos con `astro` en `package.json`. Lo de arriba vale salvo lo que cambia aquí. Convenciones: skill `web`, guía `astro`; arquitectura: preset `web-astro`; despliegue por defecto: Cloudflare Workers.
- **Proyecto nuevo** (si no existe, dilo así): `npm create astro@latest <nombre> -- --template minimal --install --git`, `cd <nombre>`, `npx astro add react tailwind sitemap cloudflare`, `npm i -D @astrojs/check typescript`, en `tsconfig.json` `"paths": { "@/*": ["./src/*"] }`, y en `astro.config.mjs` `site: '<dominio>'` y `adapter: process.env.VITEST ? undefined : cloudflare()`. Primer commit.
- **test.sh / captura.sh**: `URL_BASE="http://localhost:4321"` en `captura.sh`. Las dos exportan `ASTRO_DEV_BACKGROUND=0`. `test.sh --tipos` usa `astro check`; `--build` añade el JS por página (límite `PRESUPUESTO_JS_KB`).
- **Comprobaciones**: además de las de arriba, `@astrojs/check` instalado (si no, ofrécelo: sin él no se comprueban los `.astro`). Vitest: `vitest.config.ts` = `import { getViteConfig } from 'astro/config'; export default getViteConfig({ test: { include: ['src/**/*.test.{ts,tsx}'], testTimeout: 10000, hookTimeout: 10000 } })`, sin `vitest.setup.ts` de `server-only`; tests de islas con `// @vitest-environment jsdom`. Playwright: `baseURL` y `webServer.url` `http://localhost:4321`, `webServer.env: { ASTRO_DEV_BACKGROUND: '0' }`. Con Cloudflare: existe `wrangler.jsonc`, `worker-configuration.d.ts` está generado (`npx wrangler types`) y hay `.dev.vars.example` si hay variables.
- **gitignore**, además: `.astro/`, `.wrangler/`, `.dev.vars*` (con `!.dev.vars.example`).
- **Bloque CLAUDE.md**: cambia la línea «Next.js: …» por:
  `- Astro: esta versión puede no ser la que conoces; sigue la skill web (guía astro) y, si dudas de una API, mira los @docs de node_modules/astro/dist/types/public/config.d.ts. Cero JS por defecto: islas con client:visible/idle y el presupuesto de JS de test.sh --build. Rutas dinámicas con prerender = false; entorno y bindings de Cloudflare solo en src/server; las islas solo llaman a /api propias. Servidor de desarrollo: bajo un agente se va a segundo plano (astro dev status|stop).`
  Y en la línea «Proyecto: …», `astro.config.*` y `wrangler.jsonc` en lugar de `next.config.*`; secretos en `.dev.vars` (local) y `wrangler secret put` (producción).
- **Mapa**: `astro.config.*`, `wrangler.jsonc` (bindings), `src/content.config.ts`, árbol de `src/pages/**`, `src/features/*/` (subcarpetas), `src/server/`, `src/actions/`, `src/middleware.ts`, `migrations/`; búsquedas: `client:load`, `server:defer`, `prerender = false`, `cloudflare:workers`, `defineAction`, `getCollection`.
- **Tecnología**: Astro 7 (estático por defecto, islas de React o Preact), TypeScript estricto, Tailwind 4 (`@tailwindcss/vite`) con tokens en `src/styles/global.css`, shadcn/ui en islas, Zod (`astro/zod`) en los bordes, colecciones de contenido, Actions para formularios. Datos en Cloudflare: D1, KV, R2; sesiones en KV. Tests: Vitest (domain, data con `fetch` inyectado, D1 con `node:sqlite`), Container API para `.astro`, Playwright contra un *stub* local de las APIs. Despliegue: `astro build && wrangler deploy`.
- **Pagos**: igual que arriba, con la composición en `src/server/container.ts`; las reglas del preset ya limitan los SDK de pago a `data` y `server`.
- **Permisos**, además: `"Bash(npx astro *)"`, `"Bash(npx wrangler types)"`, `"Bash(npx wrangler d1 execute * --local *)"`. Nunca `wrangler deploy`, `secret` ni `--remote` sin que el usuario lo pida.

