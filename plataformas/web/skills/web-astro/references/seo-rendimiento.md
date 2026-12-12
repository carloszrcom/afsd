# SEO y rendimiento en Astro

## SEO en cada página
- `Base.astro` recibe `titulo` (≤ 60 caracteres, lo importante delante), `descripcion` (≤ 160) y, si hace falta, `imagen` y `noindex`. Pinta `<title>`, `<meta name="description">`, `<link rel="canonical" href={new URL(Astro.url.pathname, Astro.site)}>`, Open Graph (`og:title`, `og:description`, `og:image` absoluta, `og:url`) y `twitter:card`. `<meta name="robots" content="noindex">` en legales, buscador interno y resultados vacíos.
- Un `h1` por página; títulos en orden; enlaces internos con texto que diga a dónde van.
- `trailingSlash` decidido una vez (`'never'` o `'always'`) para que la canónica y los enlaces coincidan.

## JSON-LD
En las páginas que lo merecen (artículo, organización, ficha, migas), un `<script type="application/ld+json" set:html={JSON.stringify(datos)} />` con datos que también se ven en la página. Tipos útiles: `Organization` y `WebSite` en la portada, `Article` en artículos (`datePublished`, `dateModified`, `author`), `BreadcrumbList` en páginas profundas, `Place`/`Residence` o `Dataset` en fichas de datos. Con `security.csp`, el JSON-LD es un script en línea: compruébalo en la cabecera CSP del build.

## Sitemaps
- `npx astro add sitemap` (necesita `site`) lista las páginas prerenderizadas. Quita las que llevan `noindex` con `filter`.
- Rutas con `prerender = false` y muchas URLs (fichas, directorios): un endpoint propio (`src/pages/sitemap-<x>.xml.ts`) que lea de D1 por páginas (≤ 50 000 URLs por archivo) y añádelo al índice con `sitemap({ customSitemaps: ['https://…/sitemap-<x>.xml'] })`. Si no puede leer los datos, responde 503, nunca un 200 vacío (Google lo tomaría como «no hay páginas»).
- `public/robots.txt` con `Sitemap: https://…/sitemap-index.xml` (y los propios).

## Idiomas (i18n)
Decídelo al principio: `i18n: { locales: ['es', 'en'], defaultLocale: 'es', routing: { prefixDefaultLocale: false } }`, páginas en `src/pages/[lang]/…` o carpetas por idioma, `getRelativeLocaleUrl` para enlaces, `<link rel="alternate" hreflang>` en `Base.astro`, textos de la interfaz en `src/shared/i18n/<lang>.ts` y una colección por idioma o un campo `lang` en el esquema.

## Presupuesto de JavaScript
- `01-TOOLS/build/test.sh --build` mide el JS (gzip) que descarga cada página prerenderizada: scripts, islas y sus imports. Falla si una pasa `PRESUPUESTO_JS_KB` (100 KB por defecto). Las páginas de contenido deberían quedarse en lo que pesa `ClientRouter` (~5 KB).
- Si una página se pasa: ¿hace falta la isla? → `.astro` + `<script>`; ¿hace falta ya? → `client:visible`/`client:idle`; ¿hace falta React? → Preact o JS sin framework; ¿la isla importa de más? → importa por ruta, sin `index.ts` barril, y librerías grandes (mapas, gráficas) con `import()` dentro de la isla.
- Las páginas con `prerender = false` no están en `dist/`: mídelas con Playwright (tamaño de `/_astro/*.js` descargado) o con Lighthouse sobre `astro preview`.

## Web Vitals
- Objetivo (p75 de usuarios reales): LCP ≤ 2,5 s, INP ≤ 200 ms, CLS ≤ 0,1.
- LCP: la imagen principal con `<Image loading="eager" fetchpriority="high">` y tamaño adecuado; fuentes con `<Font preload>`; nada que bloquee el `<head>`; HTML en caché del borde.
- CLS: `width`/`height` en imágenes (Astro los pone), `fallback` de las islas de servidor con la misma altura, fuentes con `size-adjust` (la Fonts API lo genera).
- INP: islas pequeñas; trabajo pesado fuera del manejador (`requestIdleCallback`, `startTransition`); scripts de terceros (analítica, chat) diferidos o con `client:idle`.
- Medir en laboratorio: `npx lighthouse http://localhost:4321/<ruta> --preset=desktop --only-categories=performance,seo,accessibility --quiet --output=json` sobre `astro preview` (no sobre `astro dev`, que no está optimizado). En producción, la librería `web-vitals` enviando a un endpoint propio o el informe de Search Console.

## Imágenes
`<Image>` para una, `<Picture formats={['avif', 'webp']}>` para la principal si importa mucho, `widths` + `sizes` en imágenes que cambian con la pantalla. Las remotas necesitan `image.domains` o `image.remotePatterns` en la config. Las de `public/` no se optimizan: úsalas solo para favicon y archivos que deben conservar su URL.
