---
name: afsd-close
description: Use when the user says "afsd close" or all tasks of the active spec are done in an AFSD project. Verifies acceptance criteria with evidence, records decisions and lessons, updates docs and commits.
---

# afsd-close

## Reparto por agentes (Claude Code)
Si tienes la herramienta de subagentes, este chat orquesta y no lee código ni logs: pasa a cada agente la ruta de la spec (agentes del plugin, `afsd:<nombre>`).
- Paso 2: `afsd-closer` verifica y devuelve los criterios.
- Si todo pasa, `afsd-reviewer` revisa la spec contra los cambios. Si algo falla o no aprueba, `afsd-coder` arregla con los problemas exactos en el prompt (el último intento, con `afsd-coder-alta`) y se vuelve a verificar y revisar: como máximo 3 rondas, después para y pásaselo al usuario.
- Paso 3: aquí, sin esperar al usuario.
- Pasos 4–5: `afsd-closer`. Pásale las correcciones o sorpresas de esta conversación para las lecciones; si devuelve una regla para `CLAUDE.md`, pregúntala aquí.
- Paso 6: aquí, con confirmación del usuario.
Modelos por proyecto: si existe `02-DOCS/modelos.json` y nombra el papel del agente (`planner`, `coder`, `coderAlta`, `reviewer`, `closer`, `portReader`; formato en `afsd-build`), pásale al lanzarlo ese `model` y ese `effort`; si no, no pases ninguno (van en la definición del agente). **Modo lowcost** (existe `.claude/afsd-lowcost.json`): `model: "sonnet"` en todos, por encima de lo anterior; efforts en la skill `afsd-lowcost`.
Sin la herramienta de subagentes, o si tú eres uno de esos agentes, haz los pasos aquí mismo.
**Cierre pequeño, sin subagentes.** Antes de lanzar ninguno, ejecuta tú `bash 01-TOOLS/tests/tests-afectados.sh` (una línea de decisión, barato). Si dice `nada` o `registrada`, o el usuario pide cerrar sin ejecutar tests, y la spec tiene como mucho 8 criterios, haz los pasos 2 y 4–5 aquí mismo, sin `afsd-closer`: arrancar un agente sin contexto cuesta más que el trabajo. El `afsd-reviewer` se salta con `nada` (el diff no tiene código), o con `registrada` si el plan tiene la línea `Revisado: APROBADO` (la revisión se hizo al acabar la implementación y el código no ha cambiado desde el registro).
**Informes cortos.** En cada prompt a un agente pide: como máximo 8 líneas, sin tablas ni lista de lo que está bien; veredicto, cifras clave y `archivo:línea` de cada problema.

## 1. Leer lo mínimo
Lee `02-DOCS/wiki/estado.md`, la spec activa, su `.plan.md` y `_feature.md`.
Si quedan tareas `[ ]` en el plan, dilo y para. Si no hay plan, avísalo y sigue con los criterios de la spec.

## 2. Verificar con pruebas
- **Qué tests, según el diff.** Si no existe `01-TOOLS/tests/tests-afectados.sh` o difiere del `tests-afectados.sh` de la carpeta de esta skill (`cmp -s`), cópialo encima (el script no se adapta por proyecto: lo propio va en `mapa.txt`) y dale permiso de ejecución (si hay git, `git update-index --chmod=+x`). Ejecuta `bash 01-TOOLS/tests/tests-afectados.sh` (con `--todo` solo si el usuario pide la suite completa) y obedece su última línea, sin decidirlo tú ni leer código para ello:
  - `Decisión: nada`: no hay tests que ejecutar (solo cambiaron docs u otros archivos sin tests). Anótalo como prueba de esa línea: «sin tests: solo cambió <qué>».
  - `Decisión: registrada`: todas las órdenes ya pasaron con este mismo código (se registraron al implementar y nada de lo que piden tests ha cambiado desde entonces). No ejecutes nada: cita como prueba cada línea «ya verde» (fecha, acción y resultado).
  - `Decisión: selección`: ejecuta solo las órdenes o los tests que lista sin «ya verde» (lo que diga «compilar», compílalo). Nada más.
  - `Decisión: todo`: la **suite completa** y, además, las órdenes listadas que no formen parte de ella ni estén «ya verde». Si existe `01-TOOLS/tests/suite.sh`, la suite completa es `bash 01-TOOLS/tests/suite.sh`. Si no existe y la suite necesita algo más que una orden (trozos, suites aparte, varios destinos: reglas de `CLAUDE.md`), escríbelo la primera vez con esas reglas: ejecuta todo, cuenta en los logs y termina con dos líneas, `Resultado: <N> pasados, <M> fallidos` y `Rojos: <id>,…`; desde entonces, úsalo. Si no, las herramientas del bloque AFSD de `CLAUDE.md` (línea «Compilar, tests…»).
  Tras cada ejecución de una de esas órdenes (o de la suite completa), regístrala: `bash 01-TOOLS/tests/tests-afectados.sh --registrar "<acción tal como sale en la lista, o todo>" "<N> pasados, <M> fallidos"`, contados en el log real. Con fallos, añade `--rojos "<id>,…"`: si todos están en `01-TOOLS/tests/rojos-conocidos.txt` (fallos de la línea base), cuenta como verde; si alguno no está, es una regresión: criterio `[ ]`. Un test rojo de la línea base que pase a verde: quítalo de ese archivo. Si el archivo no existe y `arquitectura.md` da una línea base con fallos, créalo con esos ids.
  Si el script dice «sin mapa», propón en una línea crear `01-TOOLS/tests/mapa.txt` (formato en la cabecera del script) y sigue con lo que decida.
  Cuenta en la salida real (el log, no un resumen que puede salir vacío): al menos un test ejecutado y ninguno fallido. «0 tests» nunca cuenta como prueba (salvo con `Decisión: nada`, donde no se ejecuta ninguno). Si la ejecución no termina, hay un test colgado: localiza el que empezó y no terminó, arréglalo (línea «Tests que no se cuelgan» de `CLAUDE.md`) y repite.
- Si existe `01-TOOLS/arch/check.sh` y difiere del `check.sh` de la skill `afsd-arch` (`cmp -s`), cópialo encima; un `check.sh` viejo no conoce `--tocados` y lista todas las violaciones. Ejecútalo con `bash 01-TOOLS/arch/check.sh --tocados` (lista solo las violaciones en archivos cambiados desde el último commit y cuenta las anteriores; si el script no conoce `--tocados`, ejecútalo sin él). Una violación en archivos que tocó esta spec cuenta como criterio `[ ]`: explícala y para (o, si el usuario lo decide, regístrala como excepción en `decisions.md`).
  Las anteriores: menciona el número en una línea, no bloquean. No repitas el script para filtrarlas.
- **Criterios visuales o de comportamiento en pantalla: sin el usuario.** (1) Su test de escenario del plan, en verde. (2) La captura autónoma (línea «Captura autónoma» de `CLAUDE.md`): lanza el escenario de depuración del plan, guarda fotogramas y telemetría en archivos y míralos tú (lee las imágenes) contra el texto del criterio. Si no lo cumple, es `[ ]` con lo que se ve. Si no está ni en `CLAUDE.md` ni en `02-DOCS/wiki/reglas.md`, cópiala al bloque AFSD (en `reglas.md` si existe) desde el bloque CLAUDE.md de `plataforma.md` (en la raíz del plugin, dos carpetas encima de esta skill). Si el proyecto aún no tiene escenario o captura para ese criterio, créalo ahora (solo en depuración) antes de darlo por imposible.
- Cada criterio queda en uno de tres estados:
  - `[x]` comprobado: di con qué (test, build, preview, captura con su ruta).
  - `[ ]` falla: explica el fallo y para. No cierres.
  - `[~]` sin comprobar: solo lo que no se puede capturar en este entorno (p. ej. hardware que no hay). No bloquea el cierre (paso 3).
- Nunca marques `[x]` sin prueba.
- Si el comportamiento real difiere de lo que dice la spec (por ejemplo, un control del sistema que funciona distinto),
  corrige primero el texto de la spec y del criterio, avisa al usuario en una línea y después marca.

## 3. Revisión posterior (no bloquea)
Si hay `[~]`, añade una línea por cada uno a `02-DOCS/build/revision.md` (créalo con `# Revisión manual` si falta; solo se añade): `- <fecha> · <feature>/<NN-spec> · <criterio> · <qué mirar y cómo lanzarlo>`. Sigue sin esperar: el usuario lo revisa cuando quiera y, si algo falla, es un `afsd quick` o una spec nueva.
Si el usuario ya lo confirmó en esta conversación, pásalo a `[x]` con "(revisado por el usuario)" en lugar de anotarlo.

## 4. Registrar
- `decisions.md`: decisiones de esta spec que falten (`- D-NN · <fecha> · <spec> · <decisión> · <por qué>`).
- Lecciones: si algo falló o sorprendió, o el usuario te corrigió durante la spec y aún no quedó anotado, aplica `afsd-lessons` (causa raíz, hogar y recurrencia).
  Si la lección ya estaba, es una barrera pendiente: propón la regla de una línea para `CLAUDE.md` y espera el sí del usuario.
- Retro-specs: por cada `Retro-spec a revisar` que dio `check.sh --tocados` (o, sin ese modo, por cada `02-DOCS/specs/_actual/*.md` que mencione un archivo tocado: `grep -lF`), corrige solo las líneas que esta spec dejó falsas. Muéstralo en una línea.
- Si la spec tiene `Modifica: <feature>/<NN-spec>`: en esa spec anterior, reescribe los criterios afectados con el comportamiento nuevo (o márcalos `~~Cn~~ sustituido por <NN>/Cn`) y añade bajo `Estado:` la línea `Modificada por: <esta spec>`. Si existe su retro-spec en `_actual/`, actualízala. Muéstralo en una línea.
- `arquitectura.md`: si `check.sh` dijo *Huella: cambiada*, actualiza **Actual** (lo construido del **Objetivo** pasa a Actual) y guarda la huella nueva (`bash 01-TOOLS/arch/check.sh --huella`) y la fecha. No cambies las Reglas sin permiso.

## 5. Cerrar
- Spec `Estado: hecha`, plan `Estado: hecho`, fila de la spec en `_feature.md`: hecha.
- Si todas las specs están hechas: `_feature.md` `Estado: hecha`.
- Nota de sesión: tras el commit siempre se propone un chat nuevo, así que escríbela ya (formato y ruta en `CLAUDE.md`, máx. 10 líneas; si existe, reescríbela entera) para que entre en el mismo commit. «Siguiente» es el prompt del paso posterior al commit.
- Reescribe `estado.md` entero con este formato (sin otras líneas):

```
# Estado
- Feature activa: <slug o ninguna>
- Spec activa: <NN-spec o ninguna>
- Fase: <spec | plan | implementación | cierre | ninguna>
- Siguiente paso: <prompt exacto del siguiente paso>
- Actualizado: <fecha>
```

## 6. Commit
Si `02-DOCS/wiki/port-mejoras.md` tiene líneas `[propuesta]` de esta spec, enséñalas antes y pregunta cuáles se aceptan (`[aceptada]` o `[descartada]`); entran en el mismo commit.
Muestra los archivos cambiados (incluida la nota de sesión) y pide confirmación. Luego un commit:
`feat(<feature>): <spec> — <resumen en una línea>`. No hagas push.

## Al terminar
La nota de sesión y `estado.md` ya van en el commit (paso 5): no hagas otro commit para ellas.
Termina con **Siguiente** y el prompt exacto.
Aquí:
- Commit hecho y quedan specs en la feature → **en un chat nuevo**: `afsd feature` (escribe la spec <NN> de <feature>).
- Commit hecho y la feature está terminada → **en un chat nuevo**: `afsd feature <describe la siguiente feature en una frase>`.
