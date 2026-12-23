# Preset: web-next
Web con Next.js (App Router), TypeScript estricto, Tailwind y shadcn/ui, con capas por carpetas dentro de `src/`.
`<src>` = `src` (o la raíz si el proyecto no usa `src/`: entonces quita `src/` de todas las rutas). Alias `@/` = `<src>/`.

## Objetivo (se copia adaptando rutas)
- Capas en carpetas:
  `src/app` (rutas: `page.tsx`, `layout.tsx`, `loading.tsx`, `error.tsx`, `not-found.tsx`, Route Handlers `route.ts`; **finas**: leen datos con funciones de `src/server` y pintan componentes),
  `src/components` (interfaz: `ui/` = componentes de shadcn sin lógica de negocio; el resto, componentes de la app agrupados por feature),
  `src/domain` (modelos, reglas, casos de uso, interfaces de repositorio y de servicios; TypeScript puro),
  `src/data` (implementaciones: base de datos, `fetch` a APIs, pagos, almacenamiento; mapean a modelos de domain),
  `src/server` (solo servidor, con `import 'server-only'`: Server Actions, composición en `container.ts`, sesión y auth),
  `src/config` (`env.ts`: variables de entorno validadas con Zod; el único sitio que lee `process.env`),
  `src/lib` (utilidades sin estado: formatos de fecha y moneda; `cn` lo trae shadcn).
- Server Components por defecto; `'use client'` solo en el componente hoja que necesita estado, efectos o eventos del navegador, nunca en `page.tsx` ni `layout.tsx`.
- Datos: se leen en el servidor (Server Components → `src/server` → domain → data); se escriben con Server Actions validadas con Zod que devuelven `{ ok, error, datos }`, nunca lanzan al cliente. Route Handlers solo para *webhooks*, APIs públicas o clientes externos.
- Cache Components (activado por `create-next-app`): los datos del momento (sesión, `cookies()`, BD sin caché) dentro de `<Suspense>` o con `loading.tsx`; los compartidos, con `'use cache'` + `cacheTag`. Cada ruta con datos tiene `loading.tsx` (esqueleto) y `error.tsx`; cada lista, su estado vacío.
- Autorización en `src/server` (cada lectura y acción protegida), nunca solo en un `layout.tsx`; `proxy.ts` solo para redirecciones optimistas.
- Diseño: tokens en `globals.css` (`@theme` de Tailwind v4 o `tailwind.config` en v3) y componentes de `src/components/ui`; skill `web`, guía `diseno`. Nada de valores sueltos (`#hex`, `[13px]`) en componentes.
- SEO y rendimiento: `metadata`/`generateMetadata` en cada página pública, `next/image` y `next/font`, HTML semántico; objetivo Lighthouse ≥ 90 en móvil.
- Tests: Vitest para domain (sin DOM) y para componentes con Testing Library (comportamiento, no detalles); repositorios *fake* en memoria antes que mocks; Playwright en `e2e/` para los recorridos clave y las capturas.
- Versiones de Next, React y Tailwind: las del proyecto (no las cambia el preset).

## Reglas (se copian adaptando `src/`)
- R1 Domain es TypeScript puro: sin React, Next, datos ni pagos · check: deny src/domain `from ['"](react|react-dom|next|next/[^'"]*|@/(data|server|components|app)[/'"]|stripe|@stripe/|@revenuecat/|@prisma/|drizzle-orm|@supabase/)`
- R2 La interfaz no conoce la capa de datos · check: deny src/components,src/app `from ['"]@/data[/'"]`
- R3 Base de datos solo en data · check: only src/data `from ['"](@prisma/client|drizzle-orm[^'"]*|@supabase/supabase-js|pg|postgres|mongodb|mongoose)['"]`
- R4 Pagos solo en data y servidor · check: only src/data,src/server `from ['"](@revenuecat/purchases-js|stripe|@stripe/[^'"]*)['"]`
- R5 Variables de entorno solo en config · check: only src/config `process\.env`
- R6 Los componentes de shadcn no importan lógica de la app · check: deny src/components/ui `from ['"]@/(domain|server|data)[/'"]`
- R7 Sin `any` explícito ni `@ts-ignore` · check: deny src `(:[[:space:]]*any[[:space:]]*([;,)=|>]|\[\])|as any([^a-zA-Z0-9_]|$)|@ts-ignore)`
- R8 `'use client'` solo en componentes hoja (nunca en `page.tsx` ni `layout.tsx`) · manual (el lint puede vigilarlo)
- R9 Toda dependencia nueva tiene su decisión en `decisions.md` · manual

## Preguntas que el preset deja abiertas (haz solo las que apliquen)
1. ¿Qué es: web de contenido (landing, blog, portfolio), app con usuarios (SaaS, panel) o juego? Recomendación: decide si hace falta `src/data` con base de datos; en una web de contenido sin usuarios, quita R3 y deja los textos en archivos (MDX o TS) dentro de `src/content`.
2. ¿Base de datos y auth? Recomendación: ninguna mientras no haga falta. Si hace falta: Postgres (Neon o Supabase) con Drizzle y Auth.js; si se elige Supabase, su auth también.
3. ¿Pagos? Recomendación: si hay app de iOS o Android hermana, RevenueCat Web Billing (comparte compras); si es solo web, Stripe Checkout. Si no hay pagos, quita R4.
4. ¿Identidad visual? Recomendación: pide al usuario 1 color de marca, una tipografía (o deja Geist/Inter) y 2–3 webs que le gusten; con eso, la skill `web`, guía `diseno` fija los tokens en la primera spec (`diseno-base`). Sin respuesta: neutro elegante (zinc) con un acento.
5. ¿Idiomas? Recomendación: uno; si hacen falta varios, `next-intl` con rutas `/[locale]` decidido desde el principio (cambiarlo después cuesta).
6. ¿Proyecto existente con otra estructura? Mantén sus carpetas: adapta las rutas de las reglas a ellas en lugar de mover código.
