---
name: afsd-build
description: Use when the user says "afsd build plan <design-doc.md>" or "afsd build report" in an AFSD project. Builds a whole app or game from its design document - plan turns the document into an approved roadmap; the /afsd:build workflow then builds, tests, reviews and commits every spec with a fresh subagent per phase; report lists what needs human review. Payments are only prepared (RevenueCat-ready stub).
---

# afsd-build

Construye una app (o un juego) entera a partir de su documento de diseño:
- `afsd build plan <doc.md>`: **interactivo, una sola vez**. Convierte el documento en `02-DOCS/specs/_roadmap.md` y el usuario lo aprueba.
- `/afsd:build`: el **workflow** del plugin (`workflows/afsd-build.js`). Recorre el roadmap spec a spec; cada fase (spec y plan juntos, código, verificación, revisión independiente, cierre y commit) la hace un agente nuevo con el contexto limpio, y los resultados quedan en variables del script, no en el chat. Lo lanza el usuario; esta skill no lo ejecuta.
- `afsd build report`: resumen de lo que necesita revisión humana.
- `/afsd:stop` y `/afsd:resume`: crean y quitan `02-DOCS/build/STOP`. Con ese archivo, el workflow para **al terminar la spec en curso** (tras su commit) y no arranca si existe. Para parar al instante, cancela (se retoma sin perder nada, pero puede repetir la tarea en curso).

Si falta `02-DOCS/`, di que antes hay que crear el proyecto en su IDE y ejecutar `afsd init` (o `afsd adopt`) y `afsd arch define`, y para.

## Modo plan
1. **Leer lo mínimo:** `estado.md`, `arquitectura.md` y el documento de diseño. Si el documento pasa de unas 300 líneas, que lo lea un subagente y te devuelva el resumen del paso 2.
   Si las **Reglas** de `arquitectura.md` están pendientes, di que primero va `afsd arch define` y para.
   Lee también `plataforma.md` de la raíz del plugin (dos carpetas por encima del *Base directory* de esta skill): sus secciones **Tecnología**, **Pagos** y **Permisos** se usan abajo.
   Si existe `02-DOCS/wiki/port.md`, el documento viene de `afsd port`: léelo; sus decisiones `[decidido]` ya están tomadas (no las preguntes otra vez) y §13 del documento es el orden de features de partida.
2. **Resumen del juego:** escribe `02-DOCS/wiki/juego.md` (máx. 60 líneas): concepto, bucle de juego, mecánicas, pantallas, economía (moneda del juego frente a compras con dinero real), contenido y fuera de alcance; en cada sección, la referencia `§` a la parte del documento que la detalla.
   Las vueltas de `next` leen este resumen y solo la `§` que necesitan, nunca el documento entero. Añade en `index.md` una línea a `juego.md` y al roadmap.
3. **Tecnología:** atente a lo que ya hay (proyecto, `arquitectura.md`, los frameworks de la sección **Tecnología** de `plataforma.md`).
   Si el documento pide algo que no encaja, o ves una mejora clara, **propónla** con su porqué y su coste; no la apliques sin un sí (queda como `D-NN`).
   Para que se pueda probar sin personas: como dice esa sección, la lógica va en modelos puros (Domain) con tests; el render y las vistas, finos por encima.
3b. **Proyecto de tests:** haz la sección **Comprobaciones** de `plataforma.md` (proyecto de tests y dispositivo de pruebas). Si falla, para aquí y explica el arreglo: no sigas con el roadmap hasta que se resuelva.
4. **Preguntas:** máximo 8, de una vez, cada una con tu recomendación. Solo lo que el documento no resuelve y cambia el resultado.
   Después no habrá más preguntas: lo que quede abierto lo decidirá `next` y lo marcará `[revisar]`.
5. **Roadmap:** `02-DOCS/specs/_roadmap.md`, features en orden de dependencias; cada una con 1–4 specs pequeñas (máx. 8 criterios, comprobables con test o en el dispositivo de pruebas):
```
# Roadmap
Fuente: <ruta del documento, relativa a la raíz del proyecto (ej. docs/diseno.md), no a 02-DOCS> · Resumen: ../wiki/juego.md · Estado: borrador · Rama: afsd/build
| # | Feature | Specs | Estado | Depende de |
|---|---------|-------|--------|------------|
| 01 | pagos-base | 01-servicio-compras-stub | pendiente | - |
| 02 | <feature> | 01-<spec>, 02-<spec> | pendiente | 01 |
| 99 | pagos-revenuecat | 01-revenuecat | aparcada | todas |
## Notas
```
   Estados de fila: `pendiente`, `en curso`, `hecha`, `bloqueada (<motivo>)` y `aparcada` (`next` nunca la toca). En `Specs`, las hechas llevan ✓ (`01-<spec> ✓`).
6. **Pagos: preparados, no implementados** (si el juego tiene compras):
   - `pagos-base`, temprana. En Domain, la interfaz de pagos (nombre en la sección **Pagos** de `plataforma.md`) con los conceptos de RevenueCat: ofertas (*offerings*), productos (id, título, precio, tipo: consumible, no consumible o suscripción), comprar con resultado (`completada`, `cancelada`, `pendiente`), restaurar, y derechos activos (*entitlements*) con un flujo de cambios.
     En Data, el stub configurable (todo desbloqueado, sin compras o fallo simulado) y el catálogo de IDs de producto como datos. Se compone en la capa de composición; las pantallas de tienda llaman a la interfaz a través de su ViewModel.
     La moneda del juego es lógica del juego, no pagos: una compra consumible solo la abona a través del servicio.
   - Asegura la Regla de pagos en `arquitectura.md` (la de la sección **Pagos** de `plataforma.md`); si falta, propónla.
   - `pagos-revenuecat`, **aparcada**: escribe ya `02-DOCS/specs/pagos-revenuecat/_feature.md` (`Estado: aparcada`) y `01-revenuecat.md` (`Estado: borrador`) con el contenido que indica la sección **Pagos** de `plataforma.md`.
7. **Aprobación:** resumen de máx. 8 líneas y espera `apruebo el roadmap`. Al aprobar:
   - Roadmap `Estado: aprobado`. Si hay git y el árbol está limpio, `git switch -c afsd/build` (si no está limpio, pide un commit antes). Commit solo de `02-DOCS/`: `chore(build): roadmap`. Sin push.
   - `estado.md`: Fase: ninguna · Siguiente paso: `/afsd:build`.
   - **Permisos**, para que los agentes del workflow no se paren a preguntar: propón añadir a `.claude/settings.local.json` (créalo, o mézclalo sin borrar nada) en `permissions.allow`:
     `"Edit"`, `"Write"`, `"Bash(git status)"`, `"Bash(git status *)"`, `"Bash(git diff *)"`, `"Bash(git add *)"`, `"Bash(git commit *)"`, `"Bash(git stash *)"`, `"Bash(git log *)"`, `"Bash(git rev-parse *)"`, `"Bash(bash 01-TOOLS/*)"`, `"Bash(zsh 01-TOOLS/*)"`, `"Bash(mkdir *)"`, `"Bash(touch *)"`, `"Bash(rm -f 02-DOCS/build/STOP)"`, `"Workflow(afsd:build)"`, más los de la sección **Permisos** de `plataforma.md`.
     Muéstralo y escríbelo solo con un sí. Si git no lo ignora (`git check-ignore .claude/settings.local.json`), añádelo a `.git/info/exclude` (no a `.gitignore`), porque el workflow exige el árbol limpio.
   - Termina con **Siguiente — en este chat o en uno nuevo abierto con AFSD:** `/afsd:build` (para probar con pocas: `/afsd:build con maxSpecs 3`).
     Añade en una línea: deja Claude Code abierto y el Mac despierto (`caffeinate -dims` en otra terminal); el progreso se ve con `/workflows` (`p` pausa, `x` para).

## Decisiones bloqueantes
Si un agente toma una decisión que cambia lo que la spec tiene que cumplir (valores, reglas o comportamiento del diseño, o no pudo leer el diseño), la anota en `decisions.md` terminada en `[bloqueante]` en lugar de `[revisar]`. El workflow aparca esa spec (commit `wip(build): … pendiente de decisión`, fila del roadmap `pendiente de decisión`) y sigue con las specs que no dependen de ella. Las que dependen quedan sin hacer.
Para resolverla: en `decisions.md` cambia `[bloqueante]` por `[decidido]` (puedes corregir el texto de la decisión) y vuelve a lanzar `/afsd:build`; los agentes tratan las líneas `[decidido]` como órdenes tuyas. Si prefieres que el workflow pare del todo en vez de seguir con otras specs, pon `PARAR_SI_BLOQUEANTE = true` al principio de `workflows/afsd-build.js`.

## Tests y coste
Cada spec ejecuta solo los tests de su zona; la **suite completa** se ejecuta en la última spec de cada feature (y en la última de la tanda si usas `maxSpecs`). Si una ejecución no termina, el verificador la abandona y devuelve los tests colgados (empezados sin resultado) para que el agente de arreglo les ponga límite de tiempo.
**Modelos y effort:** Cada fase la hace un agente con su modelo y effort: Opus para la spec, el plan, la revisión y las tareas de dificultad alta; Sonnet para el código fácil, verificar y cerrar. **Effort adaptativo:** todo empieza en `medium` (verificar y cerrar en `low`) y solo sube con una señal: cada arreglo tras una verificación o revisión fallida sube un peldaño (Sonnet `high`, después Opus `high`). El revisor va en Opus `high`: es el control de calidad que permite bajar el resto. **Ahorro (0.17.0):** la spec y su plan los escribe un solo agente (papel `spec`; `planner` solo lo usan `afsd plan` y `afsd auto`); el revisor se salta en las specs solo de tareas de dificultad baja que pasan la verificación a la primera y sin criterios manuales; los agentes leen por tramos (nunca `cat` entero ni `decisions.md` completo). Límite de specs: `/afsd:build maxSpecs 1` (también vale `max spec 1`, `max 1`, `1 spec` o `1`). Cada agente de código hace hasta 5 tareas seguidas (menos agentes, menos contexto repetido). Se cambia para todos los proyectos en `PAPEL`, al principio de `workflows/afsd-build.js` (en `core/` del repo del plugin, nunca en `dist/`); `afsd plan`, `close`, `quick`, `auto` y `port` usan los mismos agentes (`agents/afsd-*.md`).
**Modelos por proyecto:** `02-DOCS/modelos.json` (opcional) cambia solo los papeles que nombra, en el workflow y en las skills: `{"coder": {"model": "opus", "effort": "high"}, "reviewer": {"effort": "xhigh"}}`. Papeles: `spec`, `planner`, `coder`, `coderAlta`, `reviewer`, `closer`, `portReader`. Modelos: `opus`, `sonnet`, `haiku`, `fable`. Effort: `low`, `medium`, `high`, `xhigh`, `max`. El workflow avisa en su primera línea de los valores que no entiende y los ignora.
**Modo lowcost:** `/afsd:build lowcost` (solo ese lanzamiento; se combina: `/afsd:build lowcost maxSpecs 3`) o `afsd lowcost` (queda activo en el proyecto): ningún papel pasa de Sonnet, tampoco los que `modelos.json` pone en Opus o Fable. Spec, revisión y dificultad alta van en Sonnet `high`; el último arreglo, en Sonnet `xhigh`.
Tras cada spec se añade una línea a `02-DOCS/build/coste.md` (rondas de código, arreglos, tests). **Coste real** (US$ de API aproximados, minutos, agentes y turnos por spec, y por papel·modelo/effort): `python3 <carpeta de esta skill>/coste.py` desde la raíz del proyecto (`--md` para tabla, `--ultimas N`). Solo lee los registros de los agentes; sirve para comparar efforts con `modelos.json` en specs parecidas: coste por spec terminada, no por agente, y fíjate en los arreglos y los rechazos del revisor.

## Modo report
Lee `_roadmap.md`, `02-DOCS/build/revision.md`, las líneas `[revisar]` de `decisions.md` y `git stash list` (solo `afsd-build`). Máximo 25 líneas:
- progreso (features hechas / total) y bloqueadas, con su motivo y su stash;
- qué probar en el dispositivo de pruebas (de `revision.md`), agrupado por pantalla;
- specs pendientes de decisión (líneas `[bloqueante]` de `decisions.md`) y cómo resolverlas (`[decidido]`);
- coste: ejecuta `python3 <carpeta de esta skill>/coste.py --ultimas 10` y resume en 2 líneas (coste medio por spec, el papel más caro, specs con más arreglos);
- decisiones a revisar y reglas propuestas para `CLAUDE.md` (se aplican con `afsd lessons review`);
- pagos: `pagos-revenuecat` está escrita y aparcada → cuando quieras, `afsd feature pagos-revenuecat`;
- si existe `02-DOCS/wiki/port-mejoras.md`: sus líneas `[propuesta]`; pregunta cuáles se aceptan, márcalas `[aceptada]` o `[descartada]` y, si hay aceptadas, di que se aplican en el repo del plugin con «aplica las mejoras de `<ruta absoluta de port-mejoras.md>`».
Termina con **Siguiente** y el prompt exacto (normalmente: probar en el dispositivo de pruebas (simulador, emulador o navegador) y luego `afsd quick <ajuste>` o `afsd feature <cambio>`).
