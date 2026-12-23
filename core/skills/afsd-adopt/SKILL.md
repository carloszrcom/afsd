---
name: afsd-adopt
description: Use when the user says "afsd adopt" to add AFSD to an app project that already has development (code, git history, docs). Builds a cheap project map without documenting every feature.
---

# afsd-adopt

Adapta un proyecto existente a AFSD gastando pocos tokens. **No documentes features ahora**: se documentan cuando se vayan a tocar (lo hace `afsd feature`).
No cambies código de la app. Nunca sobrescribas nada que ya exista.

## 0. Plataforma y proyecto
Lee `plataforma.md` de la raíz del plugin (dos carpetas por encima del *Base directory* de esta skill). Cumple su sección **Proyecto**: si no existe el proyecto, para con el mensaje que indica. **Nunca crees el proyecto de la app.**

## 1. Estructura
Crea solo lo que falte: `01-TOOLS/`, `02-DOCS/wiki/` (`index.md`, `estado.md`, `arquitectura.md`, `decisions.md`, `lessons.md` con el encabezado de `afsd-lessons`),
`02-DOCS/specs/`, `02-DOCS/sessions/` y `02-DOCS/archive/` (con `.gitkeep`) y `01-TOOLS/build/test.sh` (sección **test.sh** de `plataforma.md`; `chmod +x`). Haz la sección **Comprobaciones** de `plataforma.md`.
`.gitignore` solo si no existe, con la sección **gitignore** de `plataforma.md` (si existe, di qué falta y añádelo solo con permiso).
`estado.md` con este formato exacto:

```
# Estado
- Feature activa: <slug o ninguna>
- Spec activa: <NN-spec o ninguna>
- Fase: <spec | plan | implementación | cierre | ninguna>
- Siguiente paso: <prompt exacto del siguiente paso>
- Actualizado: <fecha>
```

Si ya hay `CLAUDE.md` o `AGENTS.md`, consérvalo y añade al final el bloque `## AFSD` de `afsd-init` paso 5 (`../afsd-init/SKILL.md` desde la carpeta de esta skill), con las líneas de plataforma de `plataforma.md` y, si tiene la sección «CLAUDE.md mínimo», repartido como dice ella (si ya hay un bloque `## AFSD` de una versión anterior del plug-in, sustitúyelo y muestra el cambio). Si no hay, crea `CLAUDE.md` igual.
Si el archivo supera 200 líneas, propón mover lo que sobre a `02-DOCS/wiki/` (solo con permiso).

## 2. Mapa barato
Invoca la skill `afsd-arch` en modo **sync**: crea `01-TOOLS/arch/check.sh`, escribe la sección **Actual** de `arquitectura.md` (zonas, dependencias, comandos, línea base de tests) y guarda la huella.
Si no puedes invocarla, dilo y para aquí: el siguiente paso será `afsd arch sync` en un chat nuevo.
**Objetivo** y **Reglas** quedan como `(pendiente: afsd arch define)`: son opcionales en un proyecto adoptado.

## 3. Completar
- `index.md`: el mapa de zonas, con enlaces a la documentación que ya existía (no la copies).
- `decisions.md`: `- D-00 · <fecha> · adopción · Decisiones anteriores a AFSD: ver git log · -`.
- `estado.md`: Siguiente paso `afsd arch define`.

## 4. Resumir
En cinco líneas: qué has creado, cuántas zonas detectaste, la línea base de tests y si hubo algo que no pudiste mapear.

## Commit del andamiaje (opcional)
Al final, si hay git, muestra `git status --short` limitado a lo creado/modificado por AFSD (`01-TOOLS/`, `02-DOCS/`, `CLAUDE.md`/`AGENTS.md`, `.gitignore`) y ofrece un commit solo con esos archivos: `chore: añade AFSD`. Hazlo solo tras confirmación; no hagas push ni incluyas otros cambios del usuario. Sin git, omite esto.

## Al terminar
Aplica la regla de cambio de chat de `CLAUDE.md`. **Si propones un chat nuevo, antes escribe la nota de sesión** (`02-DOCS/sessions/`, formato en `CLAUDE.md`) y actualiza `estado.md`; si sigues en este chat, no la escribas.
Termina con **Siguiente** y el prompt exacto.
Aquí:
- Mapa a medias o sin hacer → **en un chat nuevo**: `afsd arch sync`.
- Mapa terminado → **en un chat nuevo**: `afsd arch define`. Añade una línea: es opcional (fija las reglas); se puede ir directo a `afsd feature <idea>`.
