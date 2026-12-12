---
name: web-testing
description: Conventions for tests in this team's websites so AFSD can verify every acceptance criterion without a person - Vitest for domain, Testing Library for components, in-memory fakes, fake timers, Playwright e2e and screenshots at mobile and desktop sizes, how to avoid hanging tests, and how to run them cheaply with 01-TOOLS/build/test.sh. Use when writing or fixing any test, when a test hangs, or when a criterion needs a visual or end-to-end check.
---

# Tests (convenciones)

Ejecutar: en cada tarea `01-TOOLS/build/test.sh --tipos` y `01-TOOLS/build/test.sh <archivo o carpeta>`; suite completa al cerrar (ver bloque AFSD de `CLAUDE.md`). Un criterio sin test que fallaría si se rompe no está comprobado.
En Astro, lo propio (Container API para `.astro`, `getViteConfig`, D1 con `node:sqlite`, Playwright contra un *stub* local) está en la skill `web-astro`, sección Tests.

## Qué se prueba y dónde
| Qué | Tipo | Dónde | Navegador |
|---|---|---|---|
| Domain (reglas, cálculos, casos de uso) | Vitest puro | junto al código: `src/domain/**/x.test.ts` | no |
| Server Actions y servidor | Vitest con fakes del contenedor (`server-only` va simulado en `vitest.setup.ts`) | `src/server/**/x.test.ts` | no |
| Componentes (comportamiento) | Vitest + Testing Library (jsdom) | `src/components/**/X.test.tsx` | no |
| Recorridos clave, lo visual | Playwright | `e2e/*.spec.ts` | sí (Chromium) |
Por defecto, Vitest (rápido). Playwright para lo que exige navegador de verdad: navegación entre páginas, formularios completos, diseño a 390 y 1440 px.

## Domain con fakes
```ts
import { describe, it, expect } from 'vitest'
import { crearCasosProyectos } from './casos'
import { ProyectosMemoria } from '@/data/proyectos/proyectos-memoria'

describe('crearProyecto', () => {
  it('rechaza pasar del límite gratuito', async () => {   // C2
    const repo = new ProyectosMemoria().sembrar(tresProyectos('u1'))
    await expect(crearCasosProyectos(repo).crearProyecto('u1', 'Otro')).rejects.toMatchObject({ codigo: 'limite-proyectos' })
  })
})
```

## Componentes: comportamiento, no detalles
```tsx
import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'

it('muestra el error junto al campo si el nombre está vacío', async () => {
  const usuario = userEvent.setup()
  render(<FormProyecto accion={async () => ({ ok: false, error: 'Revisa', campos: { nombre: ['Pon un nombre'] } })} />)
  await usuario.click(screen.getByRole('button', { name: /crear/i }))
  expect(await screen.findByText('Pon un nombre')).toBeInTheDocument()
  expect(screen.getByLabelText(/nombre/i)).toHaveAttribute('aria-invalid', 'true')
})
```
- Busca como un usuario: `getByRole` (con `name`), `getByLabelText`, `getByText`; `data-testid` solo si no hay otra forma.
- Los Server Components `async` no se renderizan con Testing Library: prueba su lógica en `src/server` y su aspecto con Playwright; los componentes que pintan, por props.
- `vitest.setup.ts` lleva `vi.mock('server-only', () => ({}))`; si falta, los tests de `src/server` fallan con «This module cannot be imported from a Client Component module».
- Mocks de Next si hacen falta: `vi.mock('next/navigation', () => ({ useRouter: () => ({ push: vi.fn() }), usePathname: () => '/' }))`.

## Sin cuelgues
- `testTimeout` y `hookTimeout` en `vitest.config.mts` (10 s). Esperas solo con `findBy*`/`waitFor` (tienen límite). Nunca `while`, `setTimeout` o `sleep` para esperar.
- Tiempo: `vi.useFakeTimers()` y `vi.advanceTimersByTime()`; restaura con `vi.useRealTimers()` en `afterEach`. Con `userEvent` y temporizadores falsos: `userEvent.setup({ advanceTimers: vi.advanceTimersByTime })`.
- Nada de red real: fakes del repositorio o `msw` para `fetch`. Un test que llama a internet es lento, frágil y puede colgarse.
- Playwright: espera con `await expect(locator).toBeVisible()` (auto-espera con límite); nunca `page.waitForTimeout`.
- Si `test.sh` corta por tiempo (salida 124): ejecuta por archivo para encontrar el colgado y corrígelo con lo anterior.

## Playwright: recorridos y capturas
```ts
import { test, expect } from '@playwright/test'
test('alta de proyecto desde el panel', async ({ page }) => {   // C4
  await page.goto('/panel')
  await page.getByRole('button', { name: 'Nuevo proyecto' }).click()
  await page.getByLabel('Nombre').fill('Web de Ana')
  await page.getByRole('button', { name: 'Crear' }).click()
  await expect(page.getByRole('link', { name: 'Web de Ana' })).toBeVisible()
  await page.screenshot({ path: 'test-results/capturas/panel-con-proyecto.png' })   // test.sh --e2e la lista
})
```
- La config tiene proyectos `movil` (390×844) y `escritorio` (1440×900): cada test corre en los dos.
- `toHaveScreenshot()` (regresión visual) solo en pantallas estables y sin datos que cambien; la primera vez graba la referencia (`--update-snapshots`) y eso es una decisión.
- Datos de prueba: el modo `DATOS=memoria` del contenedor o una BD de pruebas que se siembra en `globalSetup`; nunca la BD real.
- Para mirar una página sin escribir un test: `01-TOOLS/build/captura.sh <ruta>`.

## Nombres
`describe` con la unidad (`crearProyecto`, `<FormProyecto>`), `it` con el comportamiento en frase («rechaza pasar del límite gratuito»); un comportamiento por test; el criterio de la spec en un comentario (`// C2`) cuando no sea obvio.
