---
name: afsd-auto
description: Use when the user says "afsd auto <idea>" in an AFSD project, in Claude Code. Runs a whole feature (spec, plan, implementation, close) with one subagent per phase, stopping only for spec approval and the commit (visual checks are captured and judged autonomously).
---

# afsd-auto

Hace una feature entera con subagentes: cada fase arranca con el contexto vacío y devuelve un resumen corto, así este chat apenas crece (ahorro de tokens).
Solo para Claude Code (necesita la herramienta de subagentes). Si no la tienes, di que no está disponible y propone el flujo manual (`afsd feature`).
Opción `afsd auto --plan <idea>`: además se para a que apruebes el plan antes de implementar.

## Reglas del orquestador (este chat)
- **No leas código ni archivos del proyecto**: solo `estado.md` al empezar y los resúmenes de los subagentes. Todo lo demás lo hace un subagente.
- Entre fases, una sola línea de progreso para el usuario.
- Nunca propongas "un chat nuevo" salvo fallo (ver abajo); si lo haces, antes escribe la nota de sesión (formato de `CLAUDE.md`).
- Si falta `02-DOCS/`, di que hay que ejecutar `afsd init` o `afsd adopt` y para.

## Fases
1. **Spec (aquí, con el usuario).** Carga la skill `afsd-feature` con la herramienta Skill y sigue sus pasos: preguntas, spec, **parar hasta que el usuario apruebe**. Esta es la única decisión que no se automatiza. Con "apruebo la spec", sigue.
2. **Plan (`afsd-planner`).** Pásale la spec para `afsd-plan` pasos 1–2. En automático el plan se da por aprobado: dile que deje `Estado: aprobado` y, en `estado.md`, Fase: implementación. Con `--plan`: muestra su resumen y espera "apruebo el plan".
3. **Implementar (en bucle).** Cada agente hace como máximo **5 tareas** `[ ]` consecutivas de la misma dificultad: `baja` → `afsd-coder`, `alta` → `afsd-coder-alta`. Uno detrás de otro, nunca en paralelo. Repite hasta que no queden tareas de código. Lo visual se comprueba sin el usuario (test de escenario y captura autónoma, reglas de `afsd-plan` paso 2); `[~]` solo lo que no se puede capturar en este entorno. Al acabar, la revisión de `afsd-plan` paso 4 (`afsd-reviewer`, y si aprueba, `Revisado: APROBADO` en el plan).
4. **Verificar (`afsd-closer`).** `afsd-close` paso 2 (tests, `check.sh`, criterios). Sin commit. Devuelve criterios `[x]` con su prueba, los `[~]` pendientes y los archivos cambiados.
5. **Revisar (`afsd-reviewer`).** Si la verificación pasó y el plan no tiene `Revisado: APROBADO` o el código cambió después, revisa la spec contra los cambios (solo lee).
   Si la verificación o la revisión fallan, `afsd-coder` arregla con los problemas exactos y se repiten 4 y 5: como máximo **3 rondas**, la última con `afsd-coder-alta`. Después, ver «Si un subagente falla».
6. **Revisión posterior (sin parar).** Los `[~]` van a `02-DOCS/build/revision.md` como dice `afsd-close` paso 3; no se espera al usuario.
7. **Cerrar (`afsd-closer`).** `afsd-close` pasos 4–5 (marcar, decisiones, lecciones, Actual y huella, estado). Después **pide confirmación del commit** mostrando los archivos (no incluyas cambios ajenos a la feature, p. ej. archivos del proyecto del IDE que no tocó la spec). Con el sí, haz el commit.

## Agentes, modelos y effort (plan Pro: ahorra cuota)
Son agentes del plugin (en la herramienta de subagentes, `afsd:<nombre>`); su modelo y effort van en su definición. Si existe `02-DOCS/modelos.json` y nombra el papel del agente (`planner`, `coder`, `coderAlta`, `reviewer`, `closer`, `portReader`; formato en `afsd-build`), pásale al lanzarlo ese `model` y ese `effort`; si no, no los pases. **Modo lowcost** (existe `.claude/afsd-lowcost.json`): `model: "sonnet"` en todos, por encima de lo anterior; efforts en la skill `afsd-lowcost`.

| Agente | Modelo · effort | Fase |
|---|---|---|
| `afsd-planner` | Opus · high | plan, con la dificultad de cada tarea |
| `afsd-coder` | Sonnet · medium | tareas `baja` y primeros arreglos |
| `afsd-coder-alta` | Opus · high | tareas `alta` y último intento de arreglo |
| `afsd-reviewer` | Opus · high | revisión independiente, solo lectura |
| `afsd-closer` | Sonnet · low | verificar y cerrar |

La spec la escribe este chat con el modelo de la sesión (en lowcost, Sonnet como máximo). Si un agente de implementación falla en una tarea, el reintento lleva el fallo exacto; el tercero va con `afsd-coder-alta` y, si tampoco, para.

## Plantilla del prompt
```
Modo automático. Proyecto: <ruta>. Feature: <feature>/<NN-spec>.
1. Lee solo `02-DOCS/wiki/estado.md`, la spec y su `.plan.md`.
2. Haz solo: <pasos o tareas> (skill `afsd-<fase>`).
3. En automático no hay parada de aprobación; no hagas preguntas. Nunca marques `[x]` sin prueba. No hagas push ni commit (salvo que se indique).
4. Para y devuelve el fallo si: un test falla, `bash 01-TOOLS/arch/check.sh --tocados` da una violación en archivos de esta spec, algo obliga a cambiar la spec o no se resuelve tras 2 intentos.
5. Actualiza `estado.md` y las casillas del plan.
Devuelve como máximo 8 líneas: hecho, tareas marcadas, fallos, siguiente.
```

## Si un subagente falla
No reintentes más allá de los 3 intentos. Escribe la nota de sesión, deja `estado.md` en la tarea que falló y dile al usuario qué falló y cómo seguir:

**Siguiente — en un chat nuevo:**
```
afsd plan — continúa por T<n> de <feature>/<NN-spec>
```
