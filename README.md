# AFSD Web — Feature-Spec Development para la web

Plugin de **Claude Code** para hacer webs y apps web con **Next.js o Astro + TypeScript + Tailwind + shadcn/ui** con el método AFSD:
features divididas en specs pequeñas, cada una pasa por **spec → plan → implementación → cierre**, y la memoria del proyecto vive en `02-DOCS`
para que un chat nuevo no gaste tokens en volver a investigar.
Autor: Carlos. Estado: versión 0.1.0 (núcleo de AFSD 0.11.1), en pruebas.

Es el mismo método que `afsd-plugin` (Apple) y `afsd-android`. Las skills del método son **idénticas** en los tres plugins; lo propio de la web está en:

| Archivo | Qué es |
|---|---|
| `plataforma.md` | El adaptador: gestor de paquetes, Vitest y Playwright, líneas del bloque AFSD de `CLAUDE.md`, comprobaciones (ofrece instalar Vitest y Playwright), mapa, pagos y permisos |
| `plantillas/test.sh` | Tests con salida corta: lee el JSON de Vitest o Playwright y escribe «Tests: N ejecutados, F fallidos» y los fallos. `--tipos` (tsc, con los tipos de rutas de Next), `--build` (tipos + lint + build). Corta a los 10 min si un test se cuelga |
| `plantillas/captura.sh` | Capturas en Chromium de Playwright a 390 px y 1440 px (arranca y para el servidor de desarrollo solo), aviso si la página desborda, errores de consola, y `--ui`: árbol de accesibilidad en texto |
| `skills/afsd-arch/presets/web-next.md` | Preset de arquitectura: `app` fina, `components`, `domain` puro, `data`, `server`, `config`; 7 reglas comprobables con `check.sh` |
| `skills/afsd-arch/presets/web-astro.md` | Preset para Astro en Cloudflare, webs medianas y grandes: `src/features/<x>/{domain,data,components,client}`, composición en `src/server/container.ts`, páginas finas; 12 reglas comprobables |
| `skills/web-design` | Sistema de diseño y lista de revisión: tokens, tipografía, espaciado, estados, accesibilidad, lo que delata una web «hecha con IA» y cómo juzgar las capturas |
| `skills/web-*` | Convenciones: `web-nextjs` (App Router, Server Actions, SEO), `web-astro` (Astro 7 en Cloudflare: arquitectura por features, islas y presupuesto de JS, colecciones, Actions, D1/KV, SEO; con `references/`), `web-data` (domain, repositorios, fakes, auth), `web-testing` (Vitest, Testing Library, Playwright, sin cuelgues) |

## Cómo se usa
En `~/.zshrc`:
```
cwa() { claude --plugin-dir ~/Repos/afsd-web "$@"; }
```
Abre `cwa` desde la carpeta del proyecto web. Los tres plugins se llaman `afsd` (mismos comandos: `afsd init`, `/afsd:build`…): **no cargues dos a la vez** (`cxa` Apple, `caa` Android, `cwa` web).

**Requisitos.** Node (el de `node -v`), un proyecto creado con `create-next-app` (u otro framework con `package.json`) y `node_modules` instalado. Playwright descarga su Chromium con `npx playwright install chromium` (AFSD lo propone).

## Flujo
Igual que en Apple y Android. Nuevo:
```
npx create-next-app@latest mi-web --ts --tailwind --eslint --app --src-dir --import-alias "@/*"
cd mi-web && git add -A && git commit -m "Proyecto inicial"
```
→ `afsd init` (ofrece instalar Vitest y Playwright) → `afsd arch define` (preset `web-next`; pregunta por identidad visual, datos y pagos). Existente: `afsd adopt`.
Con Astro: `npm create astro@latest mi-web -- --template minimal --install --git` y `npx astro add react tailwind sitemap cloudflare` (lo demás, en la sección **Astro** de `plataforma.md`); `afsd arch define` elige el preset `web-astro`.
Por cada feature: `afsd feature <idea>` → aprobar spec → `afsd plan` → aprobar plan → implementar → `afsd close`. Atajos: `afsd auto <idea>`, `afsd quick <cambio>`.
Web entera desde el documento de diseño: `afsd build plan docs/diseno.md` → `apruebo el roadmap` → `/afsd:build`. Guía paso a paso: `GUIA.md`.
Consejo: la primera spec, `diseno-base` (tokens de color, tipografía y componentes base de shadcn). Todo lo demás la hereda.

## Cómo verifica sin una persona
| Para | Usa | Navegador |
|---|---|---|
| Compilar (en cada tarea) | `01-TOOLS/build/test.sh --tipos` | no |
| Tests de una tarea | `01-TOOLS/build/test.sh <archivo o carpeta> [-t 'nombre']` | no |
| Suite completa | `01-TOOLS/build/test.sh` y `--e2e` | solo `--e2e` |
| Antes de cerrar una feature | `01-TOOLS/build/test.sh --build` (tipos, lint, build de producción; en Astro, JS por página con límite) | no |
| Lo visual | `captura.sh <ruta>` → PNG a 390 y 1440 px que el agente lee y juzga con `web-design` | sí |
| Textos y botones | `captura.sh --ui <ruta>` (árbol de accesibilidad, mucho más barato que una imagen) | sí |
| Arquitectura | `bash 01-TOOLS/arch/check.sh` (reglas `deny`/`only` sobre los `import`; huella con carpetas y dependencias de `package.json`) | no |

## Modelos (plan Pro)
El workflow `/afsd:build` usa **Opus** para pensar (spec, plan, revisor y el último arreglo) y **Sonnet** para hacer. Se cambia en `MODELO_PENSAR` / `MODELO_HACER` al principio de `workflows/afsd-build.js`.

## Mantener el núcleo igual en los tres plugins
El núcleo (skills `afsd-*`, `check.sh`, hooks, `commands/`, el workflow y `tools/sync-core.sh`) es el mismo archivo en los tres repos.
- Mejora el núcleo en **un** repo, haz commit y cópialo a los otros: `bash tools/sync-core.sh ../afsd-plugin` y `bash tools/sync-core.sh ../afsd-android`.
- `bash tools/sync-core.sh --check ../afsd-plugin` dice qué difiere.
- Lo que no es núcleo (este README, `plataforma.md`, presets, plantillas, skills `web-*`, `plugin.json`) es propio de este repo.
- Regla del núcleo: nada de nombres de herramientas ni de plataforma; lo concreto se lee de `plataforma.md` o del bloque AFSD de `CLAUDE.md` del proyecto.

## Estructura que crea en cada proyecto
```
CLAUDE.md                   bloque "AFSD" con las líneas web (test.sh, capturas, diseño, tests sin cuelgues, dependencias y secretos)
01-TOOLS/build/test.sh      tests, tipos y build con salida corta
01-TOOLS/build/captura.sh   capturas y árbol de accesibilidad en Chromium
01-TOOLS/arch/check.sh      huella del proyecto + reglas de arquitectura
02-DOCS/wiki/  estado.md  arquitectura.md  index.md  decisions.md  lessons.md
02-DOCS/specs/ sessions/ archive/ build/
```

## Qué se ha probado (0.1.0)
Con un proyecto real de `create-next-app` (Next 16.5, React 19, Tailwind 4) + Vitest 5 + Playwright:
- `test.sh`: suite que pasa, filtro por archivo y por nombre (`-t`), filtro sin coincidencias (0 tests, no cuenta), test que falla (sale el mensaje del assert), import roto (sale el error del archivo), test colgado (corta y no deja procesos sueltos).
- `test.sh --tipos` en un proyecto recién creado (genera antes los tipos de rutas con `next typegen`; sin eso, tsc fallaba con `LayoutProps`). `--build`: tipos, lint y build OK.
- `test.sh --e2e`: sin el navegador de Playwright (lo explica en una línea), con fallos, y lista las capturas nuevas; arranca y para el servidor.
- `captura.sh`: móvil y escritorio, `--ui`, ruta 404 (HTTP 404 y error de consola), arranca y para el servidor de desarrollo (puerto libre al terminar).
- `check.sh`: las 7 reglas de `web-next` detectan sus violaciones; la huella cambia con dependencias, no con versiones; en proyectos de iOS y Android da la misma huella que antes.
- Hook de edición: lee las extensiones web de `plataforma.md`.
- Skills contrastadas con la documentación que trae Next 16.5 (`node_modules/next/dist/docs`), Zod 4.6, shadcn (estilo `base-nova`, Base UI) y Vitest 5. Su código de ejemplo (Server Action con `useActionState`, `updateTag` y `z.flattenError`, página con `Suspense`, `'use cache'` con `cacheTag`, `params` asíncronos, `error.tsx` con `retry`, test de componente) compila, pasa los tests y supera `next build`; sin `Suspense`, el build falla como dice la skill.
- Encontrado al probar: tras `shadcn init` la web sale en Times (variable de fuente vacía) y `server-only` rompe los tests de `src/server` en Vitest. Los dos están documentados con su arreglo.

- `web-astro` y preset `web-astro` (Astro 7.4, `@astrojs/cloudflare` 14, Vite 8, React 19, Tailwind 4.3, Vitest 5), en un proyecto de prueba: el código de la skill pasa `astro check` y `astro build`; con `astro preview` (workerd) funcionan la ficha con datos de una API (*stub* local), el 404 con su página y el endpoint; Action con errores por campo, isla de servidor, `<Image>`, Fonts API y CSP; Vitest con `getViteConfig`, Container API, repositorio D1 sobre `node:sqlite` y el binding real de D1 compatible en tipos. Las 12 reglas del preset detectan una violación plantada cada una, sin falsos positivos, y pasadas a una copia de NYC Building Check dan 94 violaciones reales (imports relativos fuera de la feature, entorno leído en servicios).
- Encontrado al probar: bajo Claude Code `astro dev` se va a segundo plano y `captura.sh` fallaba dejando el servidor suelto (`ASTRO_DEV_BACKGROUND=0` en las plantillas); `tsc` no ve errores en `.astro` (`--tipos` usa `astro check`); Vitest no arranca con el adaptador de Cloudflare (se quita con `process.env.VITEST`); en Workers, `fetch` guardado en un campo da «Illegal invocation»; `Astro.rewrite('/404')` falla en Cloudflare si la 404 es estática; un `index.ts` barril mete código de más en el JS de las islas; las reglas `only` daban falsos positivos con archivos generados (`worker-configuration.d.ts`), por eso el preset usa `deny`.

**Sin probar en real:** `afsd init`/`adopt` en un proyecto web, `afsd build` entero, proyectos con pnpm/yarn/bun y frameworks distintos de Next.

## Pendiente
- Probar lo anterior en un proyecto nuevo.
- El núcleo habla de «juego» en `afsd build plan` (`wiki/juego.md`): vale para cualquier web, pero el nombre podría hacerse neutral en una versión del núcleo.
- Probar `afsd init`/`adopt` + `afsd arch define` con `web-astro` en un proyecto real (el primero: NYC Building Check, saliendo de rsc-harness).
- `check.sh` (núcleo) ahora mira `.astro`/`.vue`/`.svelte`, ignora `.wrangler` y acepta `*` en las carpetas de las reglas: sincronizar con `tools/sync-core.sh` a `afsd-plugin` y `afsd-android`.
