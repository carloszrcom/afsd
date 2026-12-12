---
name: web-astro
description: Conventions for Astro 7 websites of this team, from content sites to medium and large data-driven sites on Cloudflare Workers - checking the installed version first, the web-astro architecture (src/features/<x>/{domain,data,components,client}, composition in src/server/container.ts, thin pages), static by default with per-route prerender = false, islands and client directives with a per-page JS budget, server islands, content collections with loaders and Zod 4, Actions for forms, endpoints, Cloudflare bindings (D1, KV, sessions, vars and secrets), SEO, images, fonts, caching, CSP, Tailwind 4 and shadcn in React islands, and how to test (Vitest, Container API, Playwright against a local stub). Use when the project has astro in package.json and you create or change pages, layouts, features, components, content, forms, endpoints, config, or anything about rendering, data access, SEO or performance.
---

# Astro 7 (convenciones)

**Primero, la versión instalada.** Mira `astro` en `package.json`. Esta skill está comprobada con **Astro 7.4**, `@astrojs/cloudflare` 14, Vite 8, React 19, Tailwind 4.3 y Vitest 5. Astro no trae su documentación en `node_modules`: la referencia de configuración está en los comentarios `@docs` de `node_modules/astro/dist/types/public/config.d.ts` (`grep -n "@name <clave>"`) y las guías, en `docs.astro.build` (las enlaza el `AGENTS.md` que crea `create astro`). En Astro 6 o anterior, propón `npx @astrojs/upgrade` como spec; no mezcles consejos de versiones.
Más detalle: `references/cloudflare.md` (bindings, D1, KV, caché, límites, despliegue) y `references/seo-rendimiento.md` (SEO, JSON-LD, sitemaps grandes, i18n, presupuesto de JS, imágenes).

## La regla
**Cero JavaScript en el navegador salvo donde haga falta.** Un `.astro` se convierte en HTML. Cada isla con `client:*` es código que el visitante descarga. Si la página «no funciona», no le pongas `client:load`: lo estático ya funciona.

| Necesidad | Usa |
|---|---|
| Contenido sin interacción | componente `.astro` (0 KB de JS) |
| Un widget interactivo | isla `.tsx` + `client:visible` / `client:idle` / `client:media` |
| Un trozo por visitante en una página estática | isla de servidor `server:defer` |
| Toda la ruta depende de la petición (ficha con datos vivos, sesión, formulario) | `export const prerender = false` |
| Muchas páginas a partir de datos estables | `getStaticPaths()` + colección |

## Arquitectura (preset `web-astro`)
```
src/pages/                rutas finas (.astro) y endpoints api/*.ts
src/layouts/Base.astro    <html lang>, SEO, <Font>, <ClientRouter/>, global.css
src/features/<x>/domain/  TypeScript puro: modelos, reglas, crearCasos<X>(repo), interfaces de repositorio
src/features/<x>/data/    repositorios reales: fetch a APIs, D1, KV, CMS; Zod en el borde, mapean a domain
src/features/<x>/components/  .astro e islas .tsx de la feature
src/features/<x>/client/  (opcional) código del navegador para sus islas: llamadas a /api propias
src/shared/               lib/ (utilidades), domain/ (tipos comunes), data/ (cliente HTTP, caché)
src/components/           cabecera, pie; ui/ = shadcn
src/server/container.ts   casos(): crea data con el entorno y se lo da a domain
src/server/plataforma.ts  único sitio que lee cloudflare:workers / astro:env/server
src/actions/index.ts      formularios → casos()
```
```ts
// src/server/plataforma.ts
import { env } from 'cloudflare:workers'
export const plataforma = () => env               // tipos de wrangler types (worker-configuration.d.ts)

// src/server/container.ts
import { crearCasosEdificios } from '@/features/edificios/domain/edificio'
import { EdificiosApi } from '@/features/edificios/data/edificios-api'
import { plataforma } from './plataforma'
export function casos() {
  const env = plataforma()
  return { edificios: crearCasosEdificios(new EdificiosApi(env.EDIFICIOS_API_URL)) }
}
```
```astro
---
// src/pages/edificio/[id].astro: fina
import Base from '@/layouts/Base.astro'
import FichaEdificio from '@/features/edificios/components/FichaEdificio.astro'
import NoEncontrado from '@/features/edificios/components/NoEncontrado.astro'
import { casos } from '@/server/container'
export const prerender = false
const edificio = await casos().edificios.ficha(Astro.params.id ?? '')
if (!edificio) Astro.response.status = 404        // no Astro.rewrite('/404'): falla en Cloudflare si 404 es estática
---
<Base titulo={edificio?.direccion ?? 'No encontrado'} descripcion="…">
  {edificio ? <FichaEdificio edificio={edificio} /> : <NoEncontrado />}
</Base>
```
- Dentro de la feature, imports relativos; fuera, con `@/` (`paths` en `tsconfig.json`). **Sin `index.ts` que reexporte la feature**: al importar una isla desde él, Vite mete en el JS de la isla lo demás que exporta (comprobado). Importa cada archivo por su ruta.
- Una feature usa el `domain` y los `components` de otra, nunca su `data` ni su `client`.
- Repositorios en `data` con lo externo inyectado (URL base, binding, `fetch`), para probarlos sin red. En Workers, **no guardes `fetch` tal cual en un campo**: `this.f()` da «Illegal invocation». Usa `private f: typeof fetch = (input, init) => fetch(input, init)`.
- `data` pone *timeout* (`AbortSignal.timeout(4000)`), valida con Zod y lanza errores con sentido; la página decide qué pintar si el origen cae (estado degradado, no 500).

## Islas
`client:visible` (debajo del pliegue), `client:idle` (importante pero no urgente), `client:media="(max-width: 767px)"`, `client:load` solo para lo que debe responder ya y está arriba (con un comentario que diga por qué). `client:only="react"` solo si rompe en el servidor. Props serializables. Las islas solo llaman a `/api` propias, nunca a terceros. Una isla pequeña (un menú, un contador) no justifica React (~70 KB gzip): hazla con un `<script>` en el `.astro` o con Preact (`npx astro add preact`, ~5 KB). shadcn es React: sin directiva se pinta como HTML estático; con estado (diálogo, menú, `sonner`), dentro de una isla. `test.sh --build` mide el JS de cada página y falla si pasa `PRESUPUESTO_JS_KB`.

## Renderizado y rutas
- Todo se prerenderiza; `prerender = false` solo en la ruta que lo necesita (con `@astrojs/cloudflare` ya instalado). No pongas `output: 'server'` salvo que casi todo sea dinámico.
- Isla de servidor: `<Saludo server:defer><span slot="fallback">Hola</span></Saludo>`; la página sigue en caché y el trozo se pide después.
- `src/middleware.ts` (`defineMiddleware`) para cabeceras comunes, sesión en `context.locals` y redirecciones; sin lógica de negocio.
- `src/fetch.ts` es un nombre reservado en Astro 7 (enrutado avanzado).

## Colecciones de contenido
```ts
// src/content.config.ts
import { defineCollection, reference } from 'astro:content'
import { glob, file } from 'astro/loaders'
import { z } from 'astro/zod'                 // Zod 4; ya no sale de astro:content
const autores = defineCollection({ loader: file('./src/data/autores.json'), schema: z.object({ nombre: z.string(), web: z.url().optional() }) })
const blog = defineCollection({
  loader: glob({ pattern: '**/*.{md,mdx}', base: './src/content/blog' }),
  schema: ({ image }) => z.object({
    titulo: z.string(), descripcion: z.string().max(160), fecha: z.coerce.date(),
    portada: image().optional(), autor: reference('autores'), borrador: z.boolean().default(false),
  }),
})
export const collections = { blog, autores }
```
En la página: `getCollection('blog', ({ data }) => !data.borrador)`, ordena tú, `getEntry(articulo.data.autor)` y `const { Content, headings } = await render(articulo)` (`render` suelto). Siempre con esquema. CMS o API en build: un *loader* (`loader: async () => [...]`, cada objeto con `id`). Datos vivos sin rebuild: colecciones en vivo (`src/live.config.ts`). Markdown: Sätteri por defecto en Astro 7; plugins de remark/rehype solo con `@astrojs/markdown-remark` y `markdown.processor: unified()`.

## Formularios: Actions
```ts
// src/actions/index.ts
import { defineAction, ActionError } from 'astro:actions'
import { z } from 'astro/zod'
import { casos } from '@/server/container'
export const server = {
  contacto: defineAction({
    accept: 'form',
    input: z.object({ email: z.email('Email no válido'), mensaje: z.string().trim().min(10, 'Mínimo 10 caracteres') }),
    handler: async (datos, ctx) => {               // autoriza aquí (ctx.session, ctx.cookies)
      const r = await casos().contacto.enviar(datos)
      if (!r.ok) throw new ActionError({ code: 'BAD_REQUEST', message: r.error })
      return { recibido: true }
    },
  }),
}
```
En una página con `prerender = false`: `const resultado = Astro.getActionResult(actions.contacto)`, errores con `isInputError(resultado?.error) ? resultado.error.fields : {}`, `<form method="POST" action={actions.contacto}>` (funciona sin JS). Desde una isla: `const { data, error } = await actions.contacto(formData)`. Endpoints (`src/pages/api/*.ts`, `export const GET: APIRoute`, `prerender = false`) para lo que piden las islas, *webhooks* y APIs de terceros; llaman a `casos()`. Astro rechaza con 403 los POST de otro origen (`security.checkOrigin`): en tests usa `localhost`, no `127.0.0.1`.

## Configuración
- `site` siempre (canónicas y sitemap). Variables: en Cloudflare, `vars` de `wrangler.jsonc` y secretos con `wrangler secret put`, leídos en `src/server/plataforma.ts`; en local, `.dev.vars` (el servidor de desarrollo no hereda las variables de la terminal). Fuera de Cloudflare, `env.schema` con `envField` y `astro:env/server`. Nunca un secreto en `PUBLIC_*`.
- Fuentes con la Fonts API: `fonts: [{ provider: fontProviders.fontsource(), name: 'Inter', cssVariable: '--font-inter', weights: [400, 600] }]`, `<Font cssVariable="--font-inter" preload />` en el `<head>` y en `global.css` `@theme { --font-sans: var(--font-inter), ui-sans-serif, system-ui, sans-serif; }`. Si la captura sale en Times, falta esto.
- Imágenes de `src/assets` o de la colección: `<Image>`/`<Picture>` de `astro:assets` con `alt`; la principal, `loading="eager" fetchpriority="high"`.
- `security: { csp: true }`: el build avisa siempre de Shiki; si hay bloques de código, `markdown: { syntaxHighlight: 'prism' }`.
- `<ClientRouter />` de `astro:transitions` para navegación suave (eventos por nombre: `'astro:after-swap'`, `'astro:page-load'`). `prefetch` para precargar enlaces.
- Tailwind 4: `npx astro add tailwind` (`@tailwindcss/vite`). Tokens en `src/styles/global.css` (skill `web-design`). `@astrojs/db` ya no existe.

## Trampas de Astro 7
- **HTML estricto**: etiquetas sin cerrar rompen el build; los anidados inválidos (`<div>` en `<p>`) ya no se corrigen.
- **Espacios**: `compressHTML: 'jsx'` pega `<span>a</span>` y `<em>b</em>` aunque estén en líneas distintas. Pon `{' '}`.
- **Tipos**: `tsc` no mira los `.astro`; `astro check` sí (`test.sh --tipos` lo usa si está `@astrojs/check`). Tras cambiar `wrangler.jsonc`, `npx wrangler types`.
- **Servidor en segundo plano**: bajo un agente, `astro dev` se va a segundo plano y sale al momento (`astro dev status|logs|stop`). Solo puede haber uno a la vez. Los scripts que lo arrancan y paran necesitan `ASTRO_DEV_BACKGROUND=0` (las plantillas lo exportan). Puerto 4321.

## Tests
- `vitest.config.ts`: `export default getViteConfig({ test: { include: ['src/**/*.test.{ts,tsx}'], testTimeout: 10000, hookTimeout: 10000 } })` (`getViteConfig` de `astro/config`). Con Cloudflare, Vitest no arranca con el plugin del adaptador: en `astro.config.mjs`, `adapter: process.env.VITEST ? undefined : cloudflare()`.
- `domain`: tests con repositorios *fake* en memoria. `data`: con `fetch` inyectado que devuelve `Response.json(...)`; D1 con una interfaz mínima y `node:sqlite` en el test (ver `references/cloudflare.md`). Los tests no importan `src/server` (ahí vive `cloudflare:workers`).
- `.astro`: `const html = await (await AstroContainer.create()).renderToString(Componente, { props })` (`experimental_AstroContainer` de `astro/container`). Islas: Testing Library con `// @vitest-environment jsdom`.
- Playwright en `e2e/`: `baseURL: 'http://localhost:4321'`, `webServer.env: { ASTRO_DEV_BACKGROUND: '0' }`, y las APIs externas apuntando a un *stub* local (`e2e/stub.mjs`, URLs en `.dev.vars` de prueba), nunca a producción. Antes de tocar una isla, espera a que esté hidratada: `await expect(page.locator('astro-island')).not.toHaveAttribute('ssr')` (si no, Playwright escribe antes de hidratar y React borra lo escrito; comprobado). La primera petición tras arrancar puede llegar vacía: espera con `expect(page.getByRole(...))`, no con tiempos.
