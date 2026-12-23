---
name: afsd-init
description: Use when the user says "afsd init" to set up AFSD (Feature-Spec Development) in a NEW or nearly empty app project already created in its IDE. For a project with existing development, use afsd-adopt.
---

# afsd-init

Prepara un proyecto recién creado (por el usuario en su IDE) para AFSD. Solo estructura: las decisiones de arquitectura las toma `afsd arch define` en el chat siguiente.
Nunca sobrescribas nada que ya exista: si un archivo existe, añade al final o salta.
Si el proyecto ya tiene bastante código, historial o documentación, di que lo adecuado es `afsd adopt` y para.

## 0. Plataforma y proyecto
Lee `plataforma.md` de la raíz del plugin (dos carpetas por encima del *Base directory* de esta skill). Es la única lectura del plugin que necesitas; de ahí salen las secciones **Proyecto**, **test.sh**, **Comprobaciones**, **gitignore** y **Bloque CLAUDE.md** que citan los pasos.
Cumple su sección **Proyecto**: si no existe el proyecto, para con el mensaje que indica. **Nunca crees el proyecto de la app.**

## Pasos

1. Crea en la raíz (solo lo que falte):
   - `01-TOOLS/` con un `README.md` de una línea
   - `02-DOCS/wiki/`: `index.md` (mapa), `estado.md`, `arquitectura.md`, `decisions.md` (solo se añade), `lessons.md` (solo se añade; con el encabezado de `afsd-lessons`)
   - `02-DOCS/specs/`, `02-DOCS/sessions/` y `02-DOCS/archive/`, cada una con un `.gitkeep`
   En `index.md`, las rutas son relativas a `02-DOCS/wiki/` (por ejemplo `../../01-TOOLS/`).

2. Escribe `arquitectura.md` solo como esqueleto (sin decidir nada):

```
# Arquitectura
Huella: pendiente · Actualizado: <fecha>

## Actual
| Zona | Carpeta | Capa | Para qué |
|------|---------|------|----------|
| App | <carpeta de la app> | - | plantilla del IDE |
Comandos: tests con `01-TOOLS/build/test.sh` · arquitectura con `bash 01-TOOLS/arch/check.sh` (lo crea `afsd arch define`)

## Objetivo
(pendiente: `afsd arch define`)

## Reglas
(pendiente: `afsd arch define`)
```

3. Crea `01-TOOLS/build/test.sh` como dice la sección **test.sh** de `plataforma.md` (incluida la línea que pide añadir a **Comandos**).
   Dale permiso de ejecución (`chmod +x`) y, si hay git, `git update-index --chmod=+x 01-TOOLS/build/test.sh`.

3b. Haz la sección **Comprobaciones** de `plataforma.md` (una sola vez; si fallan, para y dilo con el arreglo, sin seguir).

4. Si no existe `.gitignore`, créalo con las entradas de la sección **gitignore** de `plataforma.md`.
   Si ya existe, no lo modifiques: di qué de esas entradas falta y añádelas solo si el usuario dice que sí.

5. **Si `plataforma.md` tiene la sección «CLAUDE.md mínimo»**, reparte este bloque entre `02-DOCS/wiki/reglas.md` y `CLAUDE.md` como dice ella; si no, va entero en `CLAUDE.md`.
   Crea `CLAUDE.md` con este bloque (o añádelo al final si ya existe), sustituyendo `<líneas de plataforma>` por las de la sección **Bloque CLAUDE.md** de `plataforma.md`, tal cual. Si ya hay un bloque `## AFSD` de una versión anterior del plug-in, sustitúyelo por este y muestra el cambio:

```
## AFSD
- Al empezar: si no los tienes ya en contexto (en Claude Code los inyecta el hook de AFSD), lee `02-DOCS/wiki/estado.md` y la nota más reciente de `02-DOCS/sessions/`. Si responden lo que necesitas, no explores el proyecto.
- Mapa completo: `02-DOCS/wiki/index.md` (léelo solo si la tarea toca otra zona).
- Regla: no se escribe código de una feature nueva sin spec aprobada.
- Lectura (ahorra tokens): busca con `rg -n` acotado; de un archivo de más de 150 líneas lee solo el tramo que necesitas (offset y limit o `sed -n 'a,bp'`), nunca `cat` entero ni bucles `for…cat`; `02-DOCS/wiki/decisions.md` nunca entero (`rg -n` por feature o `[decidido]`, `tail -n 2` para numerar); capturas PNG solo las nuevas o cambiadas.
- Arquitectura: respeta las Reglas de `02-DOCS/wiki/arquitectura.md`. Si cambias la estructura (targets o módulos, carpetas, dependencias), ejecuta `bash 01-TOOLS/arch/check.sh`; la sección Actual y la huella las actualiza `afsd close` (fuera del flujo, `afsd arch sync`).
<líneas de plataforma>
- Decisiones: añade al final de `02-DOCS/wiki/decisions.md` `- D-NN · <fecha> · <spec> · <decisión> · <por qué>` (nunca se borra nada).
- Lecciones: si el usuario te corrige o algo falla dos veces, aplica `afsd-lessons` (se anota en `02-DOCS/wiki/lessons.md`; las repetidas pasan, con permiso, a `## Reglas aprendidas` de este archivo).
- Cambio de chat: al acabar una fase o una tarea, o si llevas varios archivos grandes leídos, salidas largas de build/tests o empiezas a repetirte, para y propón un chat nuevo.
- Solo si se cambia de chat: antes escribe `02-DOCS/sessions/<fecha>-<feature>-<NN-spec>.md` (si existe, reescríbela entera; máx. 10 líneas) y actualiza `estado.md`.
  Formato: `# Sesión <fecha> · <feature>/<NN-spec>` y las líneas `- Hecho:`, `- Pendiente:`, `- Archivos tocados:`, `- Siguiente: <prompt exacto>`.
- Al terminar cada paso, cierra siempre así, sin variaciones: `**Siguiente — <en este chat | en un chat nuevo>:**` y debajo el prompt exacto en un bloque de código.
```

6. Escribe `estado.md` con este formato exacto (las demás skills lo leen y lo reescriben):

```
# Estado
- Feature activa: <slug o ninguna>
- Spec activa: <NN-spec o ninguna>
- Fase: <spec | plan | implementación | cierre | ninguna>
- Siguiente paso: <prompt exacto del siguiente paso>
- Actualizado: <fecha>
```

   Con: Feature activa ninguna, Spec activa ninguna, Fase ninguna, Siguiente paso `afsd arch define`.

7. Resume en tres líneas qué has creado.

## Commit del andamiaje (opcional)
Al final, si hay git, muestra `git status --short` limitado a lo creado/modificado por AFSD (`01-TOOLS/`, `02-DOCS/`, `CLAUDE.md`/`AGENTS.md`, `.gitignore`) y ofrece un commit solo con esos archivos: `chore: añade AFSD`. Hazlo solo tras confirmación; no hagas push ni incluyas otros cambios del usuario. Sin git, omite esto.

## Al terminar
Aplica la regla de cambio de chat de `CLAUDE.md`. **Si propones un chat nuevo, antes escribe la nota de sesión** (`02-DOCS/sessions/`, formato en `CLAUDE.md`) y actualiza `estado.md`; si sigues en este chat, no la escribas.
Termina con **Siguiente** y el prompt exacto.
Aquí: **en un chat nuevo**: `afsd arch define`.
