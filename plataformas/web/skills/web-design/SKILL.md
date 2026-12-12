---
name: web-design
description: Visual design system and review checklist for this team's websites so they look professional, not generic - design tokens in globals.css (color, type scale, spacing, radius, shadows), shadcn/ui components, layout and responsive rules, required states, accessibility, motion, imagery, and how to verify the result with captura.sh screenshots at 390 and 1440 px. Use when creating or changing any page, component, layout or style, when defining the visual identity of a project (spec diseno-base), and when judging a visual acceptance criterion.
---

# Diseño web (sistema y revisión)

Objetivo: que cada pantalla parezca hecha por un buen diseñador, con coherencia en toda la web. Lo que decide la calidad no es el adorno: es **jerarquía, espaciado, tipografía y consistencia**.

## 1. Tokens primero (spec `diseno-base`, la primera del proyecto)
Todo valor visual sale de un token en `src/app/globals.css` (en Astro, `src/styles/global.css`; las fuentes, con la Fonts API: skill `web-astro`); los componentes solo usan clases de Tailwind que apuntan a tokens. Nunca `#hex`, `rgb()`, `text-[13px]` ni `shadow-[...]` sueltos en un componente.
- **Punto de partida:** `npx shadcn@latest init` (Tailwind v4). Escribe en `globals.css` los tokens con los nombres de shadcn (`--background`, `--foreground`, `--primary`, `--muted`, `--border`, `--ring`, `--destructive`…) en `:root` y `.dark`, en `oklch`, los conecta a Tailwind con `@theme inline` (`--color-primary: var(--primary)` → clases `bg-primary`) y deriva la escala de radios de `--radius`. No escribas otro sistema al lado: **la marca se pone cambiando esos valores** (sobre todo `--primary`, `--primary-foreground` y `--ring`, y el tono de los neutros).
- **Fuentes (comprueba siempre tras `shadcn init`):** en `@theme inline`, `--font-sans` y `--font-heading` deben apuntar a la variable que crea `next/font` en `layout.tsx` (p. ej. `Geist({ variable: '--font-sans' })`, o `--font-sans: var(--font-geist-sans)`). Si queda `--font-sans: var(--font-sans)` sin que el layout la defina, la web sale en Times: compruébalo en la primera captura.
- **Modo oscuro:** `.dark` con los mismos nombres (variante `dark` por clase; `next-themes` si hay selector). Nunca negro puro (`#000`) de fondo ni blanco puro de texto.
- **Color:** 1 color de marca + neutros con un toque de su tono + 1 color de error. El color de marca, escaso: acciones principales y acentos (≈10 % de la pantalla). Contraste AA: texto normal ≥ 4.5:1, grande y bordes de controles ≥ 3:1.
- **Tipografía:** una familia (dos como mucho: titulares y texto). Escala fija: `text-sm` (14) · `text-base` (16, mínimo para texto corrido) · `text-lg` · `text-xl` · `text-2xl` · `text-4xl` · `text-5xl/6xl` (héroe). Titulares con `tracking-tight` y `text-balance`; párrafos `text-pretty`, `leading-relaxed`, ancho máximo `max-w-prose` (~65 caracteres). Pesos: 400 texto, 500–600 énfasis y botones, 700 solo titulares.
- **Espaciado:** múltiplos de 4 px (escala de Tailwind). Dentro de un grupo, poco (`gap-2`–`gap-4`); entre grupos, mucho más (`gap-8`–`gap-12`); entre secciones de una landing, `py-16 md:py-24`. El espacio en blanco separa mejor que las líneas y las cajas.
- **Forma:** un radio (`rounded-md`/`rounded-lg` desde `--radius`), sombras suaves y pocas (`shadow-sm` en tarjetas, `shadow-lg` solo en lo que flota: menús, diálogos). Bordes de 1 px con `border-border`.

## 2. Componentes
- Usa los de shadcn/ui (`npx shadcn@latest add button card input field dialog sheet sonner skeleton …`) en `src/components/ui`: accesibles y coherentes. Están hechos sobre Base UI o Radix (lo dice `style` en `components.json`): no mezcles las dos librerías. Personaliza por tokens o con variantes (`cva`) en el propio componente, no con clases distintas en cada uso.
- Un componente de la app por idea (`TarjetaProducto`, `CabeceraPrecios`), en `src/components/<feature>/`. Props tipadas; sin datos de red dentro.
- Iconos: `lucide-react`, un tamaño por contexto (`size-4` en botones, `size-5` en navegación), con `aria-hidden` si acompañan a un texto y `aria-label` en el botón si van solos.
- Botones: un solo botón principal por vista; los demás `variant="outline"`/`"ghost"`. Texto con verbo («Crear cuenta», no «Enviar»).

## 3. Diseño de página
- Contenedor: `mx-auto w-full max-w-6xl px-4 sm:px-6 lg:px-8` (texto largo: `max-w-3xl`). Rejillas con `grid` y `gap`, no márgenes sueltos.
- **Móvil primero:** escribe las clases para 390 px y añade `sm:`/`md:`/`lg:`. Nada desborda en horizontal; objetivos táctiles ≥ 44 px; navegación en `Sheet` en móvil.
- Jerarquía visible en 3 segundos: qué es, qué puedo hacer y la acción principal. Un titular por pantalla (`h1`), alineaciones consistentes (casi siempre a la izquierda; centrado solo en héroes y bloques cortos).
- Landing típica: héroe (titular de beneficio + subtítulo + CTA + imagen real del producto) → prueba social → 3–6 beneficios → cómo funciona → precios → preguntas → CTA final → pie. No hace falta todo; sí el orden.

## 4. Estados (obligatorios en todo lo que carga datos o recibe acciones)
Vacío (explica y ofrece la acción) · cargando (`loading.tsx` con `Skeleton` de la forma del contenido, no un spinner a pantalla completa) · error (mensaje humano + reintentar con `retry()` en `error.tsx`) · éxito (`toast` de `sonner`) · deshabilitado y enviando en formularios (botón con `disabled` y texto «Guardando…»). Errores de formulario junto al campo, con `aria-invalid`.

## 5. Accesibilidad (parte del diseño, no extra)
HTML semántico (`header`, `nav`, `main`, `section` con titular, `footer`, `button` para acciones y `a` para navegar), `alt` en imágenes con contenido (`alt=""` si son decorativas), `label` en cada campo, foco visible (`focus-visible:ring-2 ring-ring`), orden lógico con teclado, `lang` en `<html>`, sin depender solo del color para dar información. Respeta `prefers-reduced-motion`.

## 6. Movimiento e imágenes
- Transiciones cortas (150–250 ms, `ease-out`) en `hover`, `focus` y apariciones; nada de animaciones largas o en bucle que distraigan.
- `next/image` siempre (con `sizes`, y `preload` en la imagen del héroe; `priority` está obsoleto), imágenes reales o ilustraciones coherentes. Nada de texto de relleno (*lorem ipsum*) en algo que se entrega: escribe textos plausibles y concretos.

## 7. Lo que delata una web «hecha con IA» (evítalo)
Degradados morados por defecto, todo centrado, emojis como iconos, tarjetas idénticas con sombras grandes, demasiados colores o pesos, titulares vagos («Revoluciona tu flujo de trabajo»), secciones sin aire, iconos de tamaños distintos, textos en gris claro ilegibles. Mejor: sobrio, un acento, mucho espacio, textos concretos.

## 8. Comprobar (cada criterio visual, antes de marcarlo)
1. `01-TOOLS/build/captura.sh <ruta>` → lee los dos PNG (390 y 1440 px). Si dice «desborda en horizontal» o hay errores de consola, arréglalo antes de juzgar. Si el texto sale con serifa (Times), las fuentes no están conectadas (sección 1).
2. Revisa con esta lista, de una vez: jerarquía clara · alineaciones · espaciado consistente (grupos y secciones) · contraste · un solo botón principal · estados (fuerza vacío y error si el criterio lo pide, p. ej. con datos *fake*) · nada cortado ni solapado en móvil.
3. Textos, enlaces y botones sin imagen: `captura.sh --ui <ruta>` (árbol de accesibilidad; si algo no tiene nombre, falta `label`/`aria-label`/`alt`).
4. Interacciones (abrir menú, enviar formulario): test de Playwright en `e2e/` con `expect(page).toHaveScreenshot()` solo en pantallas estables.
Lo que solo una persona puede juzgar (gusto, marca, sensación) queda `[~]` con qué mirar en una línea.
