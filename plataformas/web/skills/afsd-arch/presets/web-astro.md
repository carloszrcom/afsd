# Preset: web-astro
Web con Astro 7 (estática por defecto, islas de React solo donde hace falta), TypeScript estricto, Tailwind 4 y shadcn/ui, desplegada en Cloudflare Workers. Pensado para webs medianas y grandes: código por features y, dentro de cada una, lógica pura separada del acceso a datos.
Alias `@/` = `src/` (en `tsconfig.json`: `"compilerOptions": { "paths": { "@/*": ["./src/*"] } }`; Astro lo resuelve solo). Convenciones de código: skill `web`, guía `astro`.

## Objetivo (se copia adaptando rutas)
- Carpetas:
  `src/pages` (rutas `.astro` y endpoints `api/*.ts`; **finas**: leen con `casos()` de `@/server/container` o con `getCollection`, y pintan componentes; sin lógica ni `fetch`),
  `src/layouts` (`Base.astro`: `<head>` con SEO, fuentes, `ClientRouter`),
  `src/features/<feature>/` con
    `domain/` (modelos, reglas, casos de uso `crearCasos<X>(repo)`, interfaces de repositorio; TypeScript puro, sin Astro, React, `fetch` ni entorno),
    `data/` (implementaciones de los repositorios: `fetch` a APIs, D1, KV, CMS; validan con Zod y mapean a modelos de domain),
    `components/` (`.astro` estáticos e islas `.tsx` de la feature),
    `client/` (opcional: código del navegador que usan las islas, p. ej. llamadas a `/api` propias),
  `src/shared/` (lo común a varias features: `lib/` utilidades sin estado, `domain/` tipos compartidos, `data/` cliente HTTP y caché comunes),
  `src/components` (piezas del sitio: cabecera, pie; `ui/` = shadcn sin lógica de la app),
  `src/server` (`container.ts`: crea las implementaciones de data con el entorno y se las da a los casos de uso; `plataforma.ts`: único sitio que lee `cloudflare:workers` y `astro:env/server`; sesión y autorización),
  `src/actions/index.ts` (Actions: validan con Zod, autorizan y llaman a `casos()`),
  `src/middleware.ts`, `src/content.config.ts` + `src/content/` (colecciones), `src/styles/global.css` (tokens).
- Dentro de una feature, imports relativos (`../domain/x`); fuera de ella, con `@/`. Sin `index.ts` que reexporte la feature (arrastra código a las islas): se importa cada archivo por su ruta.
- Una feature puede usar el `domain` y los `components` de otra, nunca su `data` ni su `client`. Lo que usan muchas, a `src/shared`.
- Renderizado: todo prerenderizado salvo lo que depende de la petición (`export const prerender = false`); trozos por visitante en páginas estáticas con `server:defer`; colecciones para el contenido y los *loaders* para CMS o APIs en build.
- Islas: `client:visible` o `client:idle` por defecto; `client:load` solo arriba del todo y con su razón. JS por página prerenderizada ≤ `PRESUPUESTO_JS_KB` de `test.sh` (100 KB gzip; las páginas de contenido, 0 KB de islas).
- Cloudflare: adaptador `@astrojs/cloudflare`, `wrangler.jsonc` con `vars` (no secretas) y *bindings* (D1, KV, `SESSION`), secretos con `wrangler secret put`, `.dev.vars` en local (nombres en `.dev.vars.example`), tipos con `wrangler types`. Caché en el borde con `Cache-Control` o `routeRules`.
- Datos externos: las islas solo llaman a `/api` propias (nunca a terceros); `data/` con *timeout* (`AbortSignal.timeout`), errores tipados y respuesta degradada si el origen cae.
- Diseño: tokens en `src/styles/global.css` y componentes de `src/components/ui`; skill `web`, guía `diseno`.
- SEO: `site` en la config, `Base.astro` con título, descripción, canónica y Open Graph; sitemap; JSON-LD en las páginas que lo merecen; un `h1` por página.
- Tests: Vitest para `domain` (repositorios *fake* en memoria) y `data` (con `fetch` inyectado); Container API para `.astro`; Testing Library para islas; Playwright en `e2e/` contra un *stub* local de las APIs externas, nunca contra producción.
- Versiones de Astro, React y Tailwind: las del proyecto.

## Reglas (se copian adaptando rutas)
- R1 Domain es TypeScript puro · check: deny src/features/*/domain,src/shared/domain `from ['"]((astro|@astrojs|react|react-dom|cloudflare|drizzle-orm|stripe|@stripe)(['"/:])|@/server[/'"]|[^'"]*/(data|client|components)/)`
- R2 Domain sin entrada/salida · check: deny src/features/*/domain,src/shared/domain `((^|[^.a-zA-Z_])fetch\(|import\.meta\.env|process\.env|localStorage|sessionStorage)`
- R3 Las implementaciones de data solo se montan en src/server (dentro de su feature, con `../data/`) · check: deny src/pages,src/layouts,src/components,src/actions,src/shared,src/features `from ['"][^'"]*features/[^/'"]+/data/`
- R4 El código de navegador de una feature solo lo usa esa feature · check: deny src `from ['"][^'"]*features/[^/'"]+/client/`
- R5 Fuera de la propia feature, imports con `@/` · check: deny src/features `from ['"]\.\./\.\./`
- R6 Páginas, layouts y componentes no hacen `fetch` (lo hacen data o client) · check: deny src/pages,src/layouts,src/components,src/features/*/components,src/actions `(^|[^.a-zA-Z_])fetch\(`
- R7 Entorno y bindings de Cloudflare solo en src/server · check: deny src/pages,src/layouts,src/components,src/actions,src/shared,src/features `(from ['"](cloudflare:workers|astro:env/server)['"]|import\(['"]cloudflare:workers|process\.env)`
- R8 Base de datos solo en data y server · check: deny src/pages,src/layouts,src/components,src/actions,src/shared/lib,src/shared/domain,src/features/*/domain,src/features/*/components,src/features/*/client `from ['"](drizzle-orm[^'"]*|kysely|@libsql/client|postgres|pg|@neondatabase/serverless)['"]`
- R9 Pagos solo en data y server · check: deny src/pages,src/layouts,src/components,src/actions,src/shared/lib,src/shared/domain,src/features/*/domain,src/features/*/components,src/features/*/client `from ['"](stripe|@stripe/[^'"]*|@revenuecat/purchases-js)['"]`
- R10 Los componentes de shadcn no importan la app · check: deny src/components/ui `from ['"]@/(features|server|shared/data)[/'"]`
- R11 Sin `any` explícito ni `@ts-ignore` · check: deny src `(:[[:space:]]*any[[:space:]]*([;,)=|>]|\[\])|as any([^a-zA-Z0-9_]|$)|@ts-ignore)`
- R12 Sin `index.ts` que reexporte una feature · check: deny src/features `export \* from`
- R13 Páginas finas: sin lógica de negocio ni más de ~150 líneas; lo que crece va a un componente o a domain · manual
- R14 Las islas (`.tsx` con `client:*`) no importan código de servidor (`@/server`, `data/`, `astro:env/server`) · manual (Astro falla en el build con `astro:env/server`)
- R15 Cada `client:load` lleva un comentario con su razón; el JS por página no pasa el presupuesto de `test.sh --build` · manual
- R16 Toda dependencia nueva tiene su decisión en `decisions.md` · manual

## Preguntas que el preset deja abiertas (haz solo las que apliquen)
1. ¿Qué es: web de contenido (landing, blog, docs), web con datos (fichas, buscador, directorio) o app con usuarios? Recomendación: contenido → casi todo en colecciones y `src/features` pequeño, quita R8 y R9; con datos → features con `domain`/`data` y endpoints `/api`; con usuarios → sesiones en KV (`SESSION`) y autorización en `src/server`.
2. ¿Datos propios? Recomendación: ninguno mientras no haga falta. En Cloudflare: D1 (SQL) para datos consultables, KV para caché y sesiones, R2 para archivos. Drizzle sobre D1 si hay más de un par de tablas.
3. ¿Idiomas? Recomendación: uno. Si hacen falta varios, `i18n` de Astro con `prefixDefaultLocale` decidido desde el principio (cambiarlo después rompe URLs y SEO).
4. ¿Identidad visual? Igual que en `web-next`: color de marca, tipografía y 2–3 webs de referencia; la skill `web`, guía `diseno` fija los tokens en la spec `diseno-base`.
5. ¿Proyecto existente con otra estructura (p. ej. `features/<x>/services`)? No muevas nada en `define`: adapta las reglas a sus carpetas actuales y crea specs para ir pasando cada feature a `domain`/`data` cuando se toque.
