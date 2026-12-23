---
name: web
description: This team's web conventions (Next.js, Astro, domain and data, visual design, tests). Use before creating or changing pages, components, styles, content, data access, server code or tests in a web project, and when judging a visual criterion. It says which guide to read.
---

# Convenciones web

Lee **solo** las guías de lo que vas a tocar, en `guias/` de la carpeta de esta skill, y una vez por chat:

| Vas a tocar | Guía |
|---|---|
| Rutas, páginas, Server Actions, caché, SEO en Next.js (`next` en `package.json`) | `guias/nextjs.md` |
| Cualquier cosa de un proyecto Astro (`astro` en `package.json`) | `guias/astro.md` |
| · bindings, D1, KV, caché, límites o despliegue en Cloudflare | además `guias/astro-cloudflare.md` |
| · SEO, sitemaps, i18n, presupuesto de JS o imágenes | además `guias/astro-seo.md` |
| Modelos, reglas de negocio, repositorios, BD, APIs externas, auth, pagos | `guias/datos.md` |
| Aspecto de una página o componente, tokens, estados, accesibilidad; juzgar una captura | `guias/diseno.md` |
| Escribir o arreglar tests, tests colgados, Playwright | `guias/tests.md` |

Un componente visual nuevo suele pedir dos: la del framework y `diseno.md`. Un arreglo de una línea, ninguna.
