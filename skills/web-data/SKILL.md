---
name: web-data
description: Conventions for the domain and data layers of this team's websites - pure TypeScript domain models and use cases, repository interfaces with in-memory fakes, data implementations (fetch to APIs, Drizzle/Prisma on Postgres), Zod at the boundaries, mapping, error results, auth checks, composition in src/server/container.ts. Use when adding models, business rules, repositories, database tables, external API calls, auth or payments plumbing.
---

# Domain y datos (convenciones)

## Domain: TypeScript puro (`src/domain/<feature>/`)
```ts
// src/domain/proyectos/proyecto.ts
export type ProyectoId = string & { readonly __marca: 'ProyectoId' }
export interface Proyecto { id: ProyectoId; nombre: string; creadoEn: Date; archivado: boolean }

// src/domain/proyectos/repositorio.ts
export interface ProyectosRepositorio {
  listarDe(usuarioId: string): Promise<Proyecto[]>
  crear(usuarioId: string, nombre: string): Promise<Proyecto>
}

// src/domain/proyectos/casos.ts
export function crearCasosProyectos(repo: ProyectosRepositorio) {
  return {
    async crearProyecto(usuarioId: string, nombre: string) {
      const existentes = await repo.listarDe(usuarioId)
      if (existentes.filter(p => !p.archivado).length >= LIMITE_GRATIS) throw new ErrorDominio('limite-proyectos')
      return repo.crear(usuarioId, nombre.trim())
    },
  }
}
```
- Sin React, Next, BD ni `fetch` (regla R1). Dependencias entrando por parámetros (interfaces), así se prueba con fakes.
- Reglas de negocio, cálculos (precios, impuestos, puntuaciones), validaciones de dominio y máquinas de estado van aquí, con tests.
- Errores esperables como valores o `ErrorDominio` con un código; la capa de servidor los traduce a mensajes.
- Fechas y dinero: dinero en céntimos enteros (`number`) o `bigint`, nunca coma flotante; formatea solo en la interfaz con `Intl.NumberFormat`/`Intl.DateTimeFormat`.

## Data: implementaciones (`src/data/<feature>/`)
- Un archivo por implementación: `proyectos-drizzle.ts`, `catalogo-api.ts`, `pagos-stub.ts`. Mapea filas o JSON externos a modelos de domain (`aModelo(fila)`); domain nunca ve tipos de la BD ni de la API.
- Todo lo que entra de fuera (respuestas de API, *webhooks*, JSON) se valida con Zod antes de mapear.
- `fetch` con `AbortSignal.timeout(10_000)`; reintentos solo en lecturas idempotentes.
- Base de datos (si el proyecto la tiene): Drizzle (o Prisma) sobre Postgres; esquema en `src/data/db/schema.ts`, migraciones generadas por la herramienta y versionadas en git; cada migración es una decisión en `decisions.md`. Nunca SQL concatenado con datos del usuario.

## Composición (`src/server/container.ts`)
```ts
import 'server-only'
import { crearCasosProyectos } from '@/domain/proyectos/casos'
import { ProyectosDrizzle } from '@/data/proyectos/proyectos-drizzle'
export const casos = { proyectos: crearCasosProyectos(new ProyectosDrizzle(db)) }
```
Único sitio que une domain con data. Para desarrollo sin BD, el contenedor puede usar los fakes en memoria si `env.DATOS === 'memoria'`.

## Fakes en memoria (`src/data/<feature>/<x>-memoria.ts`)
Uno por interfaz de repositorio, usado por los tests y por el modo sin BD: un `Map` dentro, métodos extra para sembrar datos (`sembrar([...])`) y forzar errores (`fallarEn('crear')`).

## Auth y permisos
- La sesión se comprueba en el servidor en cada acción y lectura protegida (`exigirSesion()` en `src/server/sesion.ts`, la capa de acceso a datos). No en `layout.tsx`: no se vuelve a ejecutar al navegar. `proxy.ts`, como mucho, redirige leyendo la cookie, sin consultar la BD. El cliente nunca decide permisos.
- Cada consulta filtra por el usuario (`where usuarioId = sesion.usuarioId`): nunca confíes en un id que llega del cliente sin comprobar que es suyo.

## Pagos
Interfaz `PurchaseService` en `src/domain/pagos/` y `StubPurchaseService` en `src/data/pagos/` (ver la spec `pagos-base` del roadmap). El SDK real (RevenueCat Web o Stripe) solo en `src/data`/`src/server` (regla R4). El derecho a contenido de pago se comprueba en el servidor.
