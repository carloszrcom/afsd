# Astro en Cloudflare Workers

Comprobado con `@astrojs/cloudflare` 14.4 y Wrangler 4. Es el despliegue por defecto del preset `web-astro`.

## Montaje
- `npx astro add cloudflare`: instala el adaptador y `wrangler`, crea `wrangler.jsonc` (`main: "@astrojs/cloudflare/entrypoints/server"`, `assets.directory: "./dist"`) y añade `worker-configuration.d.ts` al `tsconfig.json`.
- En `astro.config.mjs`: `adapter: process.env.VITEST ? undefined : cloudflare()` (si no, Vitest no arranca: el plugin de Cloudflare rompe su arranque).
- Scripts: `"deploy": "astro build && wrangler deploy"`, `"deploy:dry": "astro build && wrangler deploy --dry-run"`, `"tipos:cf": "wrangler types"`. Tras cambiar `wrangler.jsonc`, `npx wrangler types` (el tipo `Env` sale de ahí).
- `astro preview` sirve el build en workerd, el mismo motor que producción: úsalo para probar antes de desplegar (`ASTRO_PREVIEW_BACKGROUND=0` si lo lanza un script).

## Entorno y bindings
```jsonc
// wrangler.jsonc
"vars": { "EDIFICIOS_API_URL": "https://api.ejemplo.com" },                 // no secretas, por entorno
"d1_databases": [{ "binding": "DB", "database_name": "…", "database_id": "…", "migrations_dir": "migrations" }],
"kv_namespaces": [{ "binding": "CACHE_KV", "id": "…" }, { "binding": "SESSION", "id": "…" }]
```
- Se leen solo en `src/server/plataforma.ts` con `import { env } from 'cloudflare:workers'` (`Astro.locals.runtime.env` ya no existe). `container.ts` pasa a cada repositorio lo que necesita (URL, `env.DB`, `env.CACHE_KV`); ningún otro archivo toca `env`.
- Secretos: `npx wrangler secret put NOMBRE` (cifrados en Cloudflare); en local, `.dev.vars` (en `.gitignore`; los nombres, en `.dev.vars.example`). `astro dev` no hereda las variables de la terminal: lee `.dev.vars`.
- Sesiones: el adaptador usa el KV con binding `SESSION` (otro nombre: `sessionKVBindingName`). `Astro.session.get/set` en páginas con `prerender = false` y en Actions.

## Qué guardar dónde
| Dato | Usa |
|---|---|
| Consultable con SQL (fichas, índices, directorios) | D1 (`migrations/` + `wrangler d1 migrations apply`) |
| Caché de respuestas de APIs externas, configuración leída a menudo | KV (consistencia eventual: no para contadores) |
| Archivos (imágenes subidas, exportaciones) | R2 |
| Sesiones | KV `SESSION` |
| Trabajo largo o en lote | Queues (un consumidor aparte) |

## D1 en el código y en los tests
```ts
// src/shared/data/d1.ts: lo mínimo de D1 que usa la app; env.DB lo cumple tal cual
export interface D1Sentencia { bind(...v: unknown[]): D1Sentencia; first<T>(): Promise<T | null>; all<T>(): Promise<{ results: T[] }> }
export interface D1Like { prepare(sql: string): D1Sentencia }
```
```ts
// src/shared/data/d1-sqlite.ts: solo para tests, el mismo SQL sobre node:sqlite (sin mocks)
import { DatabaseSync, type SQLInputValue } from 'node:sqlite'
import type { D1Like, D1Sentencia } from './d1'
export function d1EnMemoria(sql: string): D1Like {
  const db = new DatabaseSync(':memory:'); db.exec(sql)
  const s = (q: string, a: unknown[] = []): D1Sentencia => ({
    bind: (...v) => s(q, v),
    first: async <T>() => (db.prepare(q).get(...(a as SQLInputValue[])) as T | undefined) ?? null,
    all: async <T>() => ({ results: db.prepare(q).all(...(a as SQLInputValue[])) as T[] }),
  })
  return { prepare: (q) => s(q) }
}
```
El repositorio (`features/<x>/data/<x>-d1.ts`) recibe un `D1Like`; el test le pasa `d1EnMemoria(<schema + datos>)` y comprueba con SQL real. Para el esquema, el mismo archivo de `migrations/`. Con más de un par de tablas, Drizzle (`drizzle-orm/d1`) dentro de `data`.

## Caché
- Páginas con `prerender = false`: cabecera `Cache-Control` / `CDN-Cache-Control` en la respuesta (`Astro.response.headers.set('Cache-Control', 'public, max-age=60, s-maxage=600, stale-while-revalidate=86400')`) solo si no depende del usuario.
- Workers Cache: `"cache": { "enabled": true, "cross_version_cache": false }` en `wrangler.jsonc` hace que el borde guarde lo que la respuesta pide en sus cabeceras; con `cross_version_cache: false` cada despliegue empieza en frío (nunca sirve contenido viejo tras un arreglo). Las *Cache Rules* de la zona no se aplican a un Worker.
- APIs externas lentas: caché en KV dentro de `data` (clave por petición, TTL) y respuesta degradada si el origen falla.
- `cache`/`routeRules` de Astro 7 son estables, pero el proveedor de Cloudflare (`@astrojs/cloudflare/cache`) aún es experimental: decisión en `decisions.md` antes de usarlo.

## Límites que cambian el diseño
- Subpeticiones por petición limitadas: no hagas decenas de `fetch` en una página; agrupa, cachea en KV o precalcula.
- Tiempo de CPU por petición limitado: cálculos pesados en build (`getStaticPaths`, *loaders*) o en una Queue.
- Sin sistema de archivos ni APIs de Node no soportadas en tiempo de ejecución: `node:sqlite`, `fs` y `sharp` solo en tests o en build.
- Imágenes: se optimizan en build (`imageService` por defecto, `compile`); en páginas con `prerender = false` se sirven sin transformar salvo que actives el binding de Cloudflare Images (`imageService: 'cloudflare-binding'`).
- Workers: `fetch` guardado en un campo y llamado como método da «Illegal invocation»: envuélvelo (`(i, o) => fetch(i, o)`).

## Despliegue
Primera vez: `npx wrangler login`, crear D1/KV (`wrangler d1 create`, `wrangler kv namespace create`) y copiar sus id a `wrangler.jsonc`, `wrangler secret put` de cada secreto. Cada versión: `01-TOOLS/build/test.sh --build`, `npm run deploy`, `git tag vX.Y.Z`. Volver atrás: `wrangler rollback`. Registros: `wrangler tail`.
