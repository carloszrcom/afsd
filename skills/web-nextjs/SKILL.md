---
name: web-nextjs
description: Conventions for Next.js App Router (16+) in this team's websites - reading the bundled docs first, Server vs Client Components, Cache Components ('use cache', Suspense for request-time data), Server Actions with Zod and updateTag/revalidatePath, Route Handlers, proxy.ts, loading/error/not-found files, metadata and SEO, images and fonts, environment variables and performance. Use when creating or changing routes, pages, layouts, server actions, API routes, or anything about rendering, caching, auth checks or SEO.
---

# Next.js App Router (convenciones)

**Primero, la documentación instalada.** Next cambia mucho entre versiones. Trae su documentación en `node_modules/next/dist/docs/` y un `AGENTS.md` en la raíz del proyecto (lo escribe `next dev`; se commitea). Antes de usar una API de la que no estés seguro, busca su guía allí (`grep -rl <api> node_modules/next/dist/docs/app`) y respeta los avisos de obsoleto. Esta skill está comprobada con Next 16.5.

## Rutas y archivos
```
src/app/
  layout.tsx            <html lang="es">, fuentes (next/font), <Toaster/>, metadata base (title.template)
  page.tsx              inicio
  (marketing)/precios/page.tsx      grupos () para compartir layout sin cambiar la URL
  (app)/panel/page.tsx               zona con sesión: la sesión se comprueba en src/server, no en el layout
  (app)/panel/loading.tsx  error.tsx ('use client')  not-found.tsx
  api/webhooks/pagos/route.ts       Route Handler: solo webhooks y APIs para terceros
  sitemap.ts  robots.ts  opengraph-image.tsx
src/proxy.ts            (antes middleware.ts, obsoleto) solo redirecciones optimistas leyendo la cookie; nunca la BD
```
`page.tsx` y `layout.tsx` son **Server Components finos**: piden datos a `src/server` y pintan componentes. Nada de lógica de negocio en ellos.

## Server y Client Components
- Por defecto, Server Component (sin directiva). `'use client'` solo en la hoja que necesita `useState`, `useEffect`, eventos o APIs del navegador; pásale datos serializables por props.
- Un Server Component puede renderizar uno de cliente y pasarle Server Components como `children`; al revés, no se importa.
- Código solo de servidor (BD, secretos, SDK con clave privada) en `src/server`/`src/data` con `import 'server-only'` al principio (paquete `server-only`).

## Leer datos y caché (Cache Components)
`create-next-app` activa `cacheComponents: true` en `next.config.ts`. Con eso, la página se prerenderiza como una «carcasa estática» y:
- Los **datos del momento** (`cookies()`, `headers()`, la sesión, consultas a la BD o `fetch` sin caché) van **dentro de un `<Suspense>`** con un esqueleto como `fallback`. `loading.tsx` hace de `Suspense` para toda la página. Sin límite de `Suspense`, `next build` da error.
- Los **datos compartidos** que pueden servirse desde caché (catálogo, artículos) se cachean con `'use cache'` al principio de la función o del componente, más `cacheTag('productos')` para poder invalidarlos y, si hace falta, `cacheLife('hours')`.
- Lo que depende del usuario nunca va en caché compartida (`'use cache'` no puede leer `cookies()`). Si hace falta, `'use cache: private'`.
- Si el proyecto tiene `cacheComponents` desactivado, sigue `docs/app/guides/caching-without-cache-components.md`.
```tsx
// src/app/(app)/panel/page.tsx
import { Suspense } from 'react'
export default function PanelPage() {
  return (
    <main className="mx-auto max-w-6xl px-4 py-8">
      <h1 className="text-2xl font-semibold tracking-tight">Tus proyectos</h1>
      <Suspense fallback={<ListaProyectosEsqueleto />}>
        <ProyectosDelUsuario />
      </Suspense>
    </main>
  )
}
async function ProyectosDelUsuario() {
  const proyectos = await listarMisProyectos()   // src/server: comprueba la sesión → domain → data
  return proyectos.length ? <ListaProyectos proyectos={proyectos} /> : <PanelVacio />
}
```
- Peticiones independientes en paralelo (`Promise.all`), no en cascada.
- `params` y `searchParams` son promesas: `export default async function Page({ params }: PageProps<'/productos/[id]'>) { const { id } = await params }`. Los tipos `PageProps`/`LayoutProps` los genera Next (`next typegen`, que ya lanza `test.sh --tipos`).

## Escribir datos: Server Actions
```ts
// src/server/proyectos.ts
'use server'
import { z } from 'zod'
import { updateTag } from 'next/cache'
const Esquema = z.object({ nombre: z.string().trim().min(1, 'Pon un nombre').max(80) })
export type Resultado<T> = { ok: true; datos: T } | { ok: false; error: string; campos?: Record<string, string[] | undefined> }
export async function crearProyecto(_previo: Resultado<{ id: string }> | null, form: FormData): Promise<Resultado<{ id: string }>> {
  const sesion = await exigirSesion()                                   // autoriza SIEMPRE aquí, no en el layout
  const p = Esquema.safeParse({ nombre: form.get('nombre') })
  if (!p.success) return { ok: false, error: 'Revisa el formulario', campos: z.flattenError(p.error).fieldErrors }
  const r = await casos.proyectos.crearProyecto(sesion.usuarioId, p.data.nombre)   // domain
  updateTag(`proyectos-${sesion.usuarioId}`)                            // el usuario ve su cambio en seguida
  return { ok: true, datos: { id: r.id } }
}
```
- En el cliente: `const [estado, accion, pendiente] = useActionState(crearProyecto, null)` (de `react`), `<form action={accion}>`, errores junto a cada campo y el botón con `disabled={pendiente}`.
- Tras escribir: `updateTag(tag)` (solo en Server Actions; el usuario ve su cambio en seguida) o `revalidatePath('/panel')`. `revalidateTag(tag, 'max')` para contenido donde vale un poco de retraso; desde un *webhook* o un Route Handler, `revalidateTag(tag, { expire: 0 })`. `revalidateTag(tag)` con un solo argumento está obsoleto.
- Nunca confíes en validaciones del cliente: valida y autoriza en la acción. En Zod 4, `z.flattenError(error)` (`error.flatten()` está obsoleto).

## Autorización
La comprobación de verdad va en una capa de acceso a datos (`src/server`): cada lectura y cada acción protegidas llaman a `exigirSesion()`. No la pongas en `layout.tsx`, porque los layouts no se vuelven a ejecutar al navegar. `proxy.ts` es opcional y solo para redirecciones rápidas leyendo la cookie, sin consultar la BD. La sesión es un dato del momento: los componentes que la leen van dentro de `<Suspense>`.

## Metadatos y SEO
`export const metadata` (o `generateMetadata`) en cada página pública: `title` (con `template` en el layout raíz), `description`, `openGraph`, `alternates.canonical`. `app/sitemap.ts`, `app/robots.ts` y `app/opengraph-image.tsx` si la web es pública. Un `h1` por página.

## Imágenes, fuentes y rendimiento
- `next/image` con `width`/`height` o `fill` + `sizes`; `preload` solo en la imagen principal visible al cargar (`priority` está obsoleto desde Next 16).
- `next/font` en `layout.tsx`, con la variable CSS que usa el token `--font-sans` (ver `web-design`).
- Enlaces internos con `next/link`. Componentes pesados de cliente (gráficas, mapas, editores) con `next/dynamic`.
- Lo que va al navegador cuenta: no conviertas un árbol entero en cliente por un botón.

## Variables de entorno
Solo en `src/config/env.ts`, validadas con Zod al arrancar; el resto importa `env` de ahí. `NEXT_PUBLIC_*` llega al navegador: nunca secretos ahí. Los nombres (sin valores) en `.env.example`.

## Errores
`error.tsx` (`'use client'`) por zona, con mensaje humano y botón de reintentar que llama a `retry()` (la prop que recibe junto a `error`); `notFound()` cuando no existe el recurso. `unauthorized()`/`forbidden()` son experimentales (`experimental.authInterrupts`): úsalos solo si el proyecto los activa. No enseñes mensajes internos al usuario; regístralos en el servidor (`console.error` con contexto).
