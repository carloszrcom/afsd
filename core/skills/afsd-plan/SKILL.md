---
name: afsd-plan
description: Use when the user says "afsd plan" or wants to plan or continue implementing the active spec of an AFSD project. Writes the task plan to a file, stops for approval, then implements task by task.
---

# afsd-plan

## Reparto por agentes (Claude Code)
Si tienes la herramienta de subagentes, este chat solo orquesta: no lee código, pasa a cada agente la ruta de la spec y lo que toca, y muestra una línea de progreso por agente. Son agentes del plugin (`afsd:<nombre>`), cada uno con su modelo y effort.
- Pasos 1–2: `afsd-planner`. Con su resumen, haz aquí el paso 3. Si el usuario pide cambios pequeños, edítalos aquí en el plan; si son grandes, vuelve a lanzar `afsd-planner` con lo que pide.
- Paso 4: por tandas de como máximo 5 tareas `[ ]` consecutivas de la misma dificultad: `baja` → `afsd-coder`, `alta` → `afsd-coder-alta`. Una tanda detrás de otra, nunca en paralelo.
- Tras la última tanda, antes de la ejecución final de tests: `afsd-reviewer` con la spec (pide como máximo 8 líneas). Sus problemas se arreglan como una tanda más (`afsd-coder`, o `afsd-coder-alta` si tocan lógica no trivial) y se revisa otra vez. Al aprobar, añade bajo `Estado:` del plan `Revisado: APROBADO · <fecha>`: `afsd close` ya no lo repite si el código no cambia.
- Si una tanda falla, reintenta con el fallo exacto en el prompt: como máximo 3 intentos por tarea, el segundo y el tercero con `afsd-coder-alta` en effort `high`. Después para, deja `estado.md` en esa tarea y pásaselo al usuario.
Modelos por proyecto: si existe `02-DOCS/modelos.json` y nombra el papel del agente (`planner`, `coder`, `coderAlta`, `reviewer`, `closer`, `portReader`; formato en `afsd-build`), pásale al lanzarlo ese `model` y ese `effort`; si no, no pases ninguno (van en la definición del agente). **Modo lowcost** (existe `.claude/afsd-lowcost.json`): `model: "sonnet"` en todos, por encima de lo anterior; efforts en la skill `afsd-lowcost`.
Sin la herramienta de subagentes, o si tú eres uno de esos agentes, haz los pasos aquí mismo.

## 1. Leer lo mínimo
Lee `02-DOCS/wiki/estado.md`, la nota más reciente de `02-DOCS/sessions/` si es de esta spec, la spec activa y `arquitectura.md`.
Si la spec no está `aprobada`, dilo y para. Si ya existe su `.plan.md` aprobado, salta al paso 4 (continuar).

## 2. Escribir el plan en un archivo
`02-DOCS/specs/<feature>/<NN>-<spec>.plan.md` (máximo 40 líneas):
```
# Plan: <NN>-<spec>
Estado: borrador
## Tareas
- [ ] T1 <qué> · Dificultad: baja · Archivos: <rutas> · Comprobación: <test o paso concreto> · (cubre C1)
- [ ] T2 ...
## Riesgos
## Decisiones pendientes
```
Reglas:
- Cada tarea es pequeña y tiene una comprobación concreta.
- Dificultad `alta` si la tarea toca concurrencia, persistencia o modelo de datos, lógica no trivial (reglas del juego, cálculos, estados), más de 3 archivos, algo que la spec deja abierto, o una zona que `02-DOCS/wiki/port.md` marca como siempre `alta`; si no, `baja`. Ante la duda, `baja`: si falla, el reintento ya sube a `alta`. Una tarea sin dificultad (planes antiguos) cuenta como `baja`.
- Cada criterio de aceptación está cubierto por al menos una tarea.
- **Criterio visual o que se juzga mirando la app** (cómo se mueve, se ve o reacciona algo): nunca una tarea «revisa el usuario». Lleva (a) una tarea de **test de escenario** que monta cada situación que nombra el criterio y mide el resultado con cotas de comportamiento (tiempos, distancias, recuentos, ángulos), no solo la mecánica interna; y (b) una tarea de **escenario de depuración con captura autónoma**: una opción solo de depuración que monta esa situación y guarda fotogramas y telemetría en archivos (cómo, línea «Captura autónoma» de `CLAUDE.md`), y en esa misma tarea se miran las imágenes contra el criterio. Si no está ni en `CLAUDE.md` ni en `02-DOCS/wiki/reglas.md`, cópiala al bloque AFSD (en `reglas.md` si existe) desde el bloque CLAUDE.md de `plataforma.md` (en la raíz del plugin, dos carpetas encima de esta skill).
- **Cotas medidas:** mide el código actual (línea base) y el nuevo; la cota va entre las dos y el plan anota ambas cifras. Un test de criterio que pasaría con el código anterior no prueba nada.
- Primero tests o modelo, después vista, al final integración.
- Si la spec tiene `Modifica:`, incluye una tarea para actualizar los tests existentes que dejan de ser ciertos (y para añadir los nuevos).
- Sin tareas de documentación ni de cierre: eso es `afsd close`.

## 3. Parar
Resume el plan en cinco líneas y pide aprobación (el usuario puede editar el archivo del plan antes de aprobarlo).
Al aprobar: `Estado: aprobado` en el plan; en `estado.md`, Fase: implementación y Siguiente paso: `afsd plan` (T1).

## 4. Implementar
- Haz la primera tarea `[ ]`. Ejecuta su comprobación: build y **solo los tests de la tarea**, no todos, con las herramientas que dice el bloque AFSD de `CLAUDE.md` (línea «Compilar, tests…»). Cuenta los tests en la salida real (exige al menos uno ejecutado). Escribe los tests como dice la línea «Tests que no se cuelgan» de `CLAUDE.md`: un test sin límite puede colgar toda la ejecución.
- Solo si pasa, márcala `[x]` y actualiza "Siguiente paso" en `estado.md`.
- Al terminar la **última** tarea del plan, ejecuta lo que decide `bash 01-TOOLS/tests/tests-afectados.sh` (como dice `afsd-close` paso 2) y registra cada orden con `--registrar "<acción tal como sale en la lista, o todo>" "<N> pasados, <M> fallidos"`. Así `afsd close` ve `Decisión: registrada` y no repite los tests, salvo que algo cambie después.
- **Si algo no se comporta como esperas y no ves por qué:** primero las hipótesis baratas del estado (hora o fase del día, modo, datos de entrada, si el evento llegó de verdad); después telemetría a un archivo (en un test, `print` no llega al log: escribe a archivo; cómo sacar la salida de la app, en «Captura autónoma» de `CLAUDE.md`); y reprodúcelo en un test de escenario antes de tocar código.
- Decisión no obvia (dependencia, cambio de proyecto, desvío del plan): una línea en `decisions.md`
  con `- D-NN · <fecha> · <spec> · <decisión> · <por qué>`.
- Respeta las Reglas de `arquitectura.md`. Si cambias la estructura, ejecuta `bash 01-TOOLS/arch/check.sh` (si existe) y corrige las violaciones. No toques la sección Actual ni la huella: eso lo hace `afsd close`.
- Tareas pequeñas: puedes encadenar varias. Tras cada tarea, decide si cambiar de chat según la regla de `CLAUDE.md`.
- No marques la spec ni la feature como hechas.

## Al terminar
Aplica la regla de cambio de chat de `CLAUDE.md`. **Si propones un chat nuevo, antes escribe la nota de sesión** (`02-DOCS/sessions/`, formato en `CLAUDE.md`) y actualiza `estado.md`; si sigues en este chat, no la escribas.
Termina con **Siguiente** y el prompt exacto.
Aquí:
- Plan escrito, sin aprobar → **en este chat**: `apruebo el plan` (o qué cambiar).
- Plan aprobado y chat todavía corto → **en este chat**: `empieza por T1`.
- Plan aprobado y chat largo, o a mitad de la implementación → **en un chat nuevo**: `afsd plan — continúa por T<n> de <feature>/<NN-spec>`.
- Todas las tareas `[x]` → **en un chat nuevo**: `afsd close`.
