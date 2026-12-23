# AFSD — Apple Feature-Spec Development

Plug-in para **Claude Code** (uso principal, conectado a Xcode por MCP) y para el agente de Claude de Xcode. Es la misma carpeta para los dos.
Autor: Carlos. Estado: versión 0.20.1, en pruebas.
Hay versiones para Android y web con el mismo núcleo, en este mismo monorepo (ver el `README.md` de la raíz).

## Cómo se usa
- **Claude Code:** en `~/.zshrc`, junto a `cx` (que carga el plugin oficial de Xcode):
  `cxa() { bash ~/Repos/afsd-plugin/tools/build.sh -q ios && cx --plugin-dir ~/Repos/afsd-plugin/dist/ios "$@"; }` → `cx` sin AFSD, `cxa` con AFSD.
  El alias regenera `dist/ios` (unos milisegundos) y lo carga: los cambios en las skills se notan al abrir una sesión nueva, sin reinstalar.
  Las skills se invocan escribiendo `afsd init`, `afsd plan`… o como `/afsd:afsd-plan`.
- **Xcode (opcional):** Settings → Intelligence → Plug-ins → Add Plug-in… Elige la carpeta `dist/ios` (tras `bash tools/build.sh ios`). Xcode guarda su propia copia: quitar y volver a añadir tras cada cambio. Los hooks probablemente no se ejecutan ahí.

## Hooks (Claude Code)
`hooks/hooks.json` + `hooks/afsd_hook.py` (python3 de macOS). Solo actúan en proyectos con `02-DOCS/wiki/estado.md`; ante cualquier error no bloquean nada.
| Evento | Qué hace |
|---|---|
| SessionStart | Inyecta `estado.md`, las 5 últimas lecciones sin promover y la nota de sesión más reciente: el chat nuevo no gasta lecturas en orientarse. |
| PreToolUse (editar `.swift`) | Si la fase no es *implementación*, pide confirmación: sin spec aprobada solo se admiten cambios de una línea. |
| Stop | Si la respuesta propone *un chat nuevo* y no hay nota de sesión de los últimos 20 min, obliga a escribirla antes de terminar. |

## Para qué sirve
Método ligero de desarrollo guiado por specs, inspirado en rsc-harness pero reducido a lo que ahorra tokens:
**una feature se divide en specs pequeñas; cada spec pasa por spec → plan → implementación → cierre**, y todo el conocimiento
queda en archivos del proyecto (`02-DOCS`) para que un chat nuevo no tenga que investigar el proyecto otra vez.
Base: el enfoque de Apple (spec primero, `/plan`, tests, cierre) más features con varias specs y memoria entre chats.

## Skills
| Se invoca | Qué hace | Cuándo |
|---|---|---|
| `afsd init` | Crea `CLAUDE.md`, `01-TOOLS`, `02-DOCS`, `test.sh`, `.gitignore` y el esqueleto de `arquitectura.md`. No decide arquitectura | Proyecto de Xcode recién creado por ti (nunca crea proyectos) |
| `afsd adopt` | Lo mismo, y ejecuta `afsd arch sync` para mapear el proyecto (sin documentar features) | Proyecto que ya existe (exige proyecto de Xcode) |
| `afsd arch define` | Fija **Objetivo** y **Reglas** de la arquitectura a partir de un preset (`ios-clean`) con 1–3 preguntas | Tras `init`, o al cambiar de rumbo |
| `afsd arch sync` | Ejecuta `check.sh`; si la huella cambió, re-mapea solo lo cambiado y actualiza **Actual** | Proyecto adoptado o cambios hechos fuera del flujo |
| `afsd feature [idea]` | Crea la feature y su spec (o la siguiente spec pendiente). Para hasta que se aprueba | Empezar una feature |
| `afsd plan` | Escribe el plan de tareas en un archivo, para hasta aprobarlo, luego implementa tarea a tarea | Spec aprobada |
| `afsd close` | Verifica criterios con pruebas, registra decisiones y lecciones, cierra y hace commit | Tareas terminadas |
| `afsd auto [--plan] <idea>` | Feature completa con un subagente por fase: solo se para a aprobar la spec (y el plan con `--plan`), en lo visual y en el commit. Solo Claude Code | Features que no quieres llevar paso a paso |
| `afsd quick <cambio>` | Cambio pequeño sin spec ni plan (≤3 archivos): tests + `check.sh` + commit con confirmación. Si no cabe, deriva a `afsd feature` (sin probar) | Arreglos y ajustes triviales |
| `afsd lessons [review]` | Anota una lección en `lessons.md` (causa raíz sin culpas, hogar, recurrencia); la 2.ª vez propone una regla de una línea para `CLAUDE.md` (con tu sí). `review` agrupa, fusiona y archiva. Solo dentro del proyecto. Se activa sola al corregirte | Cuando corriges al agente, algo falla dos veces o quieres repasar |
| `afsd build plan <doc.md>` · `/afsd:build` · `afsd build report` | Construye la app o el juego entero desde su documento de diseño: `plan` crea el roadmap (una tanda de preguntas y tu aprobación); el workflow `/afsd:build` hace cada spec con agentes nuevos (spec, plan, código, verificación, revisor independiente, commit); `report` lista lo que debes revisar. Pagos solo preparados (RevenueCat) | App nueva con documento de diseño completo |
| `/afsd:stop` · `/afsd:resume` | Crean y quitan `02-DOCS/build/STOP`: el workflow para al terminar la spec en curso y no arranca mientras exista | Parar `/afsd:build` sin cortar a mitad de spec |
| `afsd lowcost [<orden> \| off \| estado]` | Ningún modelo superior a Sonnet (sesión, agentes y `/afsd:build`) hasta `afsd lowcost off`; con una orden, la ejecuta así: `afsd lowcost auto <idea>` | Gastar menos, a cambio de algo de calidad en lo difícil |
| `afsd ping` | Responde `>>> AFSD trabajando correctamente <<<` con la versión, y si el proyecto y los hooks están detectados | Comprobar que el plugin carga |

## Flujo
Nuevo: `init` → `arch define`. Existente: `adopt` (incluye `arch sync`) → `arch define` opcional. Después, por cada feature: `feature` → aprobar spec → `plan` → aprobar plan → implementar → `close`.
Cada skill termina con **Siguiente — en este chat / en un chat nuevo** y el prompt exacto que hay que escribir.

## Crear una app o un juego entero desde su documento de diseño (`afsd build`)
Le das el documento de diseño (`.md`) y AFSD construye la app entera con el **workflow** `/afsd:build`: recorre el roadmap spec a spec y cada fase la hace un **agente nuevo**, con el contexto limpio.
Lo que devuelve cada agente (un JSON validado) se queda en variables del script, no en tu chat: la conversación no crece aunque el juego tenga 50 specs. Los pagos quedan **preparados** (un stub con la forma de RevenueCat), sin implementar.

**Modelos y effort (plan Pro).** Cada fase la hace un agente con su modelo y effort: Opus para la spec, el plan, la revisión, las tareas de dificultad alta y el último arreglo; Sonnet para el código fácil, verificar y cerrar. Se cambia en `PAPEL`, al principio de `workflows/afsd-build.js`; `afsd plan`, `close`, `quick` y `auto` usan los mismos agentes (`agents/afsd-*.md`).

**Requisitos.** Workflows dinámicos de Claude Code (en el plan Pro, actívalos en `/config` → Dynamic workflows). MCP de Xcode activo (Settings → Intelligence). En Xcode, elige el **simulador** con el que quieres probar.

**Pasos**
1. En Xcode, crea el proyecto con target de tests (y comprueba que el scheme los ejecuta). En la terminal: `git init`, `git add -A`, `git commit -m "Proyecto inicial"`.
2. Copia el documento de diseño al proyecto (p. ej. `docs/diseno.md`) y haz commit.
3. `cxa` → `afsd init` → `/clear` → `afsd arch define` (si hay compras: «sí, pagos con RevenueCat»). Commit.
4. `/clear` → `afsd build plan docs/diseno.md` → responde la única tanda de preguntas → `apruebo el roadmap`. Crea la rama `afsd/build` y propone los permisos para que los agentes no se paren a preguntar: acéptalos.
5. `/afsd:build` (para una prueba corta: `/afsd:build con maxSpecs 3`) y aprueba el lanzamiento del workflow.
6. Mientras trabaja: `/workflows` muestra cada spec, sus agentes, qué hace cada uno y sus tokens (`p` pausa, `x` para). Deja Claude Code abierto y el Mac despierto (`caffeinate -dims` en otra terminal).
7. Al terminar te da un resumen (hechas, bloqueadas, qué revisar). Luego `/clear` → `afsd build report` → prueba en el simulador lo que indique → ajustes con `afsd quick` o `afsd feature`.
8. Haz tú el merge (`git switch main && git merge afsd/build`); AFSD nunca hace push. Pagos reales, cuando quieras: `afsd feature pagos-revenuecat`.

**Qué hace por cada spec**
| Agente | Qué hace | Devuelve |
|---|---|---|
| spec | escribe la spec desde `wiki/juego.md` y su § del documento; aprobación automática | nº de criterios |
| plan | plan de tareas, aprobado en automático | nº de tareas |
| código (hasta 12 rondas) | máx. 3 tareas por ronda, cada una con su comprobación | hechas y pendientes |
| verificar | todos los tests, `check.sh` y cada criterio con su prueba | tests ejecutados y fallidos, criterios |
| revisor | independiente (no vio cómo se hizo): criterios simulados, tests vacíos, reglas rotas, cambios ajenos | aprobado o problemas |
| arreglo (máx. 2) | corrige lo que digan la verificación o el revisor | — |
| cerrar | marca criterios, wiki, `build/revision.md` y commit | hash del commit |

**Quién decide si una spec pasa: el script, no el modelo.** Hacen falta tests ejecutados (**0 tests no cuenta**), ninguno fallido, ninguna violación de arquitectura, ninguna tarea pendiente, ningún criterio fallido y el visto bueno del revisor.
Si tras 2 arreglos sigue fallando, guarda el trabajo en `git stash`, marca la feature `bloqueada`, salta las que dependen de ella y sigue con las demás.

**Por qué no pierde el hilo ni gasta tokens repasando.** Cada agente empieza vacío y solo lee la wiki (`estado.md`, roadmap, `juego.md`, la spec y su plan). La verdad está en disco (roadmap con ✓ y commits):
si paras o se cae, relanzar `/afsd:build` en la misma sesión reutiliza los agentes ya terminados; en una sesión nueva, el agente de preparación lee el roadmap y sigue por la primera spec pendiente.

**Parar y retomar.** `/afsd:stop` (o `touch 02-DOCS/build/STOP`) → el workflow termina la spec en curso, hace su commit y se detiene. `/afsd:resume` (o `rm 02-DOCS/build/STOP`) y `/afsd:build` para seguir. La comprobación la hace un agente que ya estaba trabajando al cerrar la spec: no gasta tokens extra. Cancelar sigue valiendo para parar al instante, a costa de que pueda repetir la tarea que estaba en curso.

**Decisiones bloqueantes.** Las decisiones que cambian lo que la spec debe cumplir se anotan como `[bloqueante]` (no `[revisar]`). La spec se aparca (commit `wip(build)`, fila `pendiente de decisión`) y el workflow sigue con las que no dependen de ella. Para resolverla, cambia `[bloqueante]` por `[decidido]` en `decisions.md` (puedes corregir el texto) y relanza `/afsd:build`. `PARAR_SI_BLOQUEANTE = true` en `workflows/afsd-build.js` hace que pare del todo.

**Tests y coste.** Cada spec ejecuta los tests de su zona; la suite completa, al cerrar cada feature. Los tests colgados se detectan en la verificación (`started` sin resultado) y se corrigen con un arreglo. `02-DOCS/build/coste.md` recibe una línea por spec (minutos, rondas, arreglos, tests); los tokens se ven en `/workflows`.

**Límites.** Prueba la lógica y la interfaz; no sabe si el juego es divertido o está equilibrado: eso queda en `02-DOCS/build/revision.md` para ti.
Todo va en serie (un proyecto de Xcode y un simulador): no hace specs en paralelo, para no pisar `project.pbxproj`. No hay preguntas a mitad: la única aprobación es la del roadmap.

## Núcleo común y plataformas
Desde 0.11.0, AFSD tiene un **núcleo** igual para todas las plataformas y un **adaptador** por plataforma:
- **Núcleo** (`core/` del monorepo, una sola copia para todas las plataformas): skills `afsd-*`, `skills/afsd-arch/check.sh`, `hooks/`, `commands/` y `workflows/afsd-build.js`. No nombra herramientas ni plataforma.
- **Adaptador**: `plataforma.md` (proyecto, `test.sh`, comprobaciones, `.gitignore`, líneas del bloque AFSD de `CLAUDE.md`, mapa, tecnología, pagos, permisos y extensiones de código para el hook), el preset de `afsd-arch/presets/` y las skills de código.
- **Coste en tokens:** `plataforma.md` solo lo leen `init`/`adopt` (una vez por proyecto), `arch` y `build plan`. En el día a día las skills remiten al bloque AFSD de `CLAUDE.md`, que ya está en contexto: ninguna lectura extra.
- **Montaje:** `bash tools/build.sh [plataforma]` copia `core/` + `plataformas/<p>/` a `dist/<p>` (no versionado). Falla si una plataforma repite un archivo del núcleo.
- Todos los plugins se llaman `afsd`: no cargues dos a la vez (`cxa` Apple, `caa` Android, `cwa` web).

## Estructura que crea en cada proyecto
```
CLAUDE.md                 bloque "AFSD" (reglas cortas, se carga en cada chat)
01-TOOLS/build/test.sh    respaldo de tests sin MCP, con el simulador seleccionado en Xcode al hacer init (por id); salida filtrada
01-TOOLS/arch/check.sh    huella del proyecto + reglas de arquitectura (sin tokens)
02-DOCS/
  wiki/  estado.md  arquitectura.md  index.md  decisions.md  lessons.md  juego.md (solo con afsd build)
  specs/<feature>/  _feature.md  <NN>-<spec>.md  <NN>-<spec>.plan.md
  specs/_actual/<zona>.md   retro-specs de código existente, solo de lo que se toca
  specs/_roadmap.md         features y specs en orden (afsd build)
  build/revision.md         lo que afsd build deja para revisión manual
  sessions/                 notas de sesión para cambiar de chat
  archive/
```
- `estado.md` es lo primero que lee cualquier chat: feature activa, spec activa, fase, siguiente paso (prompt exacto).
- `decisions.md` y `lessons.md` solo se añaden. Las decisiones llevan ID (`D-NN`). Una lección repetida pasa a regla en `CLAUDE.md` (`## Reglas aprendidas`, máx. 10, con tu permiso) vía `afsd-lessons`; las lecciones nunca salen del proyecto.

## Arquitectura como contrato
`arquitectura.md` (máx. 60 líneas) tiene tres secciones: **Actual** (verificado en el código), **Objetivo** (decidido, sin construir) y **Reglas** (invariantes).
Una regla es comprobable si acaba en `· check: deny <carpetas> \`<regex>\`` (el patrón no puede aparecer ahí) o `· check: only <carpetas> \`<regex>\`` (solo puede aparecer ahí); si no, es manual.
`check.sh` calcula una **huella** (carpetas a 2 niveles, targets, paquetes) y busca violaciones con `grep`: el modelo solo lee su salida, unas pocas líneas.
Si la huella no cambió, no se re-mapea nada. `afsd close` ejecuta `check.sh`: una violación en archivos que tocó la spec bloquea el cierre.
El script y el preset viven en `skills/afsd-arch/`; la skill copia `check.sh` al proyecto.

## Reglas de diseño (por qué es así)
1. **Ahorrar tokens:** leer lo mínimo; skills cortas; subagentes para exploraciones grandes; un chat por tarea.
2. **Cambio de chat:** al acabar fase o tarea, o con muchos archivos leídos, salidas largas o repeticiones. Solo si se cambia de chat se escribe la nota de sesión y se actualiza `estado.md`.
   La regla completa vive en el bloque AFSD de `CLAUDE.md`; cada skill solo lleva un recordatorio y sus casos de **Siguiente**.
3. **Sin código de una feature nueva sin spec aprobada** (salvo cambios de una línea).
4. **Nunca `[x]` sin prueba.** Criterios: `[x]` comprobado, `[ ]` falla, `[~]` pendiente de revisión manual del usuario.
5. Si el comportamiento real difiere de la spec, se corrige la spec antes de marcar.
6. Documentación progresiva en proyectos existentes: solo se documenta una zona cuando se va a tocar.
7. Nunca sobrescribir lo que ya existe (`CLAUDE.md`, `.gitignore`…); nunca hacer push.

## Qué se ha probado (proyecto `PruebaCrearPluginAFSD`)
- Instalación del plug-in en Xcode 27.1 y carga de skills: OK.
- `init`, `feature`, `plan`, `close` con dos features (contador, ajustes con 2 specs) y cambios de chat con prompt de continuación: OK.
- Memoria entre chats vía `estado.md` y notas de sesión: OK.
- `check.sh` (0.2.0): probado con un proyecto de ejemplo (huella igual/cambiada, reglas deny y only, carpetas inexistentes, rutas con espacios), en bash de Linux; falta probarlo en el Mac.
- **Probado en Claude Code (`cxa`):** el plugin carga, `afsd ping`, y los hooks SessionStart y PreToolUse. Stop solo con entradas simuladas.
- **Sin probar:** `afsd adopt` en un proyecto real; `afsd auto`; `afsd quick`; hooks en Xcode; proyectos grandes.

## Cambios en 0.20.1 (núcleo): el aviso de MCP deja de repetirse
- El aviso de contexto fijo salía en cada chat nuevo. Ahora sale una vez por proyecto y solo vuelve si aparece un servidor MCP nuevo (marca en `~/.claude/afsd/`). También aclara que esos servidores no los carga AFSD.

## Cambios en 0.20.0 (núcleo): órdenes bajo demanda (solo donde la plataforma las activa)
- Una plataforma puede sacar las skills `afsd-*` del contexto con `"hooks": "./hooks/bajo-demanda.json"` en su `plugin.json`, y dejar en `CLAUDE.md` un bloque mínimo con la sección «CLAUDE.md mínimo» de `plataforma.md`. De momento solo web. En iOS no cambia nada: el agente de Xcode no ejecuta hooks y necesita las skills normales.

## Cambios en 0.19.0 (núcleo): modo lowcost
- **`afsd lowcost`** (skill nueva, con `lowcost.py on|off|estado`): ningún modelo superior a Sonnet en el proyecto hasta `afsd lowcost off`. `afsd lowcost <orden>` lo activa y ejecuta esa orden. `/afsd:build lowcost` lo usa solo en ese lanzamiento.
- **Cómo se asegura:** `model` y `availableModels` en `.claude/settings.local.json` (sesiones nuevas; si se abren a propósito con `--model opus`, avisa y no ejecuta órdenes afsd), los papeles del workflow limitados a Sonnet aunque `modelos.json` diga otra cosa, y un hook que rechaza los subagentes con un modelo superior.
- **Para compensar:** spec, plan, revisión y dificultad alta en Sonnet `high`; último arreglo en Sonnet `xhigh`.
- Probado: `lowcost.py`, el hook, el workflow con agentes simulados y, en Claude Code real, el modelo de la sesión y el del revisor. Sin probar en real: `/afsd:build lowcost` entero.

## Cambios en 0.16.0 (núcleo): no repetir tests, cierres pequeños sin agentes, contexto fijo a la vista
- **Registro de resultados:** `tests-afectados.sh --registrar "<acción>" "<N> pasados, <M> fallidos"` anota cada orden ejecutada con la huella del código que pide tests (local, en `.git/afsd-tests.txt`). Si ese código no cambia, la orden sale «ya verde» y, si lo están todas, `Decisión: registrada`: `afsd close` cita el registro y no repite los tests. Cambiar specs o docs no lo invalida; cambiar código sí. `afsd plan` ejecuta y registra las órdenes al acabar la última tarea.
- **Cierre pequeño en el mismo chat:** con `nada` o `registrada` (o cierre sin tests pedido por el usuario) y ≤ 8 criterios, `afsd close` no lanza `afsd-closer`. El revisor solo se salta con `nada`.
- **`check.sh` ignora `.claude/worktrees/`** (copias de trabajo de Claude Code: daban violaciones ajenas y cambiaban la huella). La primera vez puede decir *Huella: cambiada* en proyectos con worktrees: guárdala de nuevo.
- **Scripts al día:** `check.sh` y `tests-afectados.sh` se vuelven a copiar al proyecto si difieren de los del plugin (antes, solo si no existían, y un `check.sh` viejo ignoraba `--tocados`).
- **Aviso de contexto fijo:** el hook Stop, una vez por sesión, avisa al usuario (sin gastar contexto) si hay 5 o más servidores MCP cargados, con cuántas herramientas trae cada uno.

## Cambios en 0.15.0 (núcleo): tests según el diff
- **`tests-afectados.sh`** (skill `afsd-close`, se copia a `01-TOOLS/tests/`): mira `git diff` contra `HEAD` (más los archivos nuevos) y decide `nada`, `selección` o `todo` con el mapa del proyecto `01-TOOLS/tests/mapa.txt` (`<regex> => nada | todo | <orden>`, gana la primera regla; lo que no encaja cuenta como `todo`). Sin mapa: docs → nada, lo demás → todo. `--todo` fuerza la suite completa; `--desde <ref>` cambia la base.
- **`afsd close` ya no pasa siempre la suite completa:** obedece la decisión del script, sin razonarla ni leer código. También `afsd quick`, el agente `afsd-closer` y las specs intermedias de `/afsd:build` (la última de cada feature sigue con la suite completa).
- En `01-TOOLS/tests/` y no en `01-TOOLS/build/`: el `build/` del `.gitignore` de Xcode ignora esa carpeta.

## Cambios en 0.14.0 (núcleo): menos tokens con la misma calidad
Medido en un port Android real (24 specs, unos 8,5 US$ de API por spec): Opus en `high` era el 80 % del coste y cada agente nuevo vuelve a pagar su contexto base.
- **Effort adaptativo:** spec, plan y código de dificultad alta pasan a Opus `medium`; cada arreglo sube un peldaño (Sonnet `high`, luego Opus `high`). El revisor sigue en Opus `high` como control de calidad. Se vuelve a lo anterior por proyecto con `02-DOCS/modelos.json`.
- **Hasta 5 tareas por agente de código** (antes 3): menos agentes por spec.
- **Higiene de tokens** en todos los agentes del build: no releer, búsquedas acotadas, archivos grandes por partes, capturas una sola vez, `estado.md` solo para escribirlo.
- **`coste.py`** (skill `afsd-build`): coste real por spec y por papel·modelo/effort desde los registros de los agentes; lo usa `afsd build report`. El effort de cada agente va en su etiqueta (`[medium]`) para poder comparar.
- **Dependencias del roadmap en el script:** una spec no empieza si una feature de la que depende (o "todas") tiene specs sin hacer.

## Cambios en 0.13.0 (núcleo)
- **`afsd port <ruta del origen>`** (skill nueva): rehace en esta plataforma una app de otra. Lee el origen (solo lectura), escribe `docs/port/diseno.md` (diseño funcional con `Origen:` por sección, defectos que no se copian y features en orden) y `02-DOCS/wiki/port.md`, hace las preguntas de una vez y deja `afsd build plan docs/port/diseno.md`. Lo propio de cada plataforma va en la sección **Port** de `plataforma.md` y en `skills/afsd-port/origen-<plataforma>.md`; de momento solo Android (origen iOS). En iOS y web dice que no está disponible.
- `afsd build plan` lee `port.md` si existe y no repite sus preguntas.
- **Agente `afsd-port-reader`** (Sonnet · high, solo lectura): lee los bloques de un origen grande en paralelo; juntar, los defectos y las preguntas siguen en la sesión.
- **Dificultad mínima en ports:** las zonas que `port.md` marca como siempre `alta` (las fija la sección **Port** de cada plataforma) van con Opus aunque parezcan mecánicas.
- **Revisor de ports:** además de la spec, compara el comportamiento con el `Origen:` de su § (en `agents/afsd-reviewer.md` y en el workflow).
- **Mejoras del convertidor:** lo que el plugin pudo hacer mejor se anota como `[propuesta]` en `02-DOCS/wiki/port-mejoras.md` del proyecto; `afsd port`, `afsd close` y `afsd build report` preguntan cuáles se aceptan, y se aplican en este repo con «aplica las mejoras de `<ruta>`» (ver `CLAUDE.md` de la raíz). Nunca se cambia el plugin desde un proyecto.
- **Modelos por proyecto:** `02-DOCS/modelos.json` (opcional) cambia modelo y effort de los papeles que nombra, en `/afsd:build` (lo lee el agente de preparación; avisa de lo que no entiende) y en `plan`, `close`, `quick`, `auto` y `port`. Formato en `afsd-build`.
- Probado: sintaxis del workflow y la función que aplica `modelos.json` (válido, inválido, papel o effort desconocido). Sin probar en real: `afsd port` y los agentes.

## Cambios en 0.12.0 (núcleo)
- **Agentes por fase** (`agents/`), cada uno con su modelo y effort: `afsd-planner` (Opus · high), `afsd-coder` (Sonnet · medium), `afsd-coder-alta` (Opus · high), `afsd-reviewer` (Opus · high, solo lectura) y `afsd-closer` (Sonnet · low). La sesión no cambia de modelo, así que no pierde la caché; los agentes reciben rutas de archivos, no la conversación.
- **Dificultad por tarea** en el plan (`Dificultad: baja | alta`): las `alta` las hace Opus. Planes antiguos sin dificultad: cuentan como `baja`.
- **`afsd plan`, `close`, `quick` y `auto` delegan en los agentes** en Claude Code (sin herramienta de subagentes, todo sigue en el chat). `afsd close` y `afsd auto` añaden la revisión independiente. Reintentos: como máximo 3, el último con Opus; después, al usuario.
- **`/afsd:build`:** `PAPEL` (modelo y effort por papel) sustituye a `MODELO_PENSAR`/`MODELO_HACER`; elige el agente según la dificultad de la tarea; hasta 3 arreglos.
- **Hook `PreCompact`:** antes de compactar pide al resumen que conserve la tarea en curso, las decisiones y correcciones sin anotar y el siguiente paso.
- Probado: workflow con agentes simulados (papeles, dificultad y arreglos) y el hook con entradas simuladas. Sin probar en real: los agentes del plugin.

## Cambios en 0.11.2 (núcleo)
- **`check.sh --tocados`:** lista solo las violaciones en archivos cambiados desde el último commit (incluidos los nuevos), cuenta las anteriores y avisa de las retro-specs de `02-DOCS/specs/_actual/` que mencionan esos archivos. Lo usan `afsd-close` y `afsd auto`. **Proyectos ya creados:** vuelve a copiar `check.sh` de la skill `afsd-arch` a `01-TOOLS/arch/` para tenerlo; sin él, `afsd-close` usa el modo normal.
- **`afsd-close`:** escribe la nota de sesión antes del commit (entra en el mismo commit) y corrige las retro-specs que la spec dejó falsas.
- **Hook stop:** acepta una nota de sesión incluida en el último commit, aunque tenga más de 20 minutos.

## Cambios en 0.11.0
- **Núcleo común + `plataforma.md`** (ver la sección de arriba). Las skills ya no nombran Xcode ni Swift: lo leen de `plataforma.md` o del bloque AFSD de `CLAUDE.md`. `afsd-adopt` usa el bloque de `afsd-init` en vez de llevar una copia.
- El bloque AFSD de `CLAUDE.md` gana dos cosas en Apple: herramientas por uso (`RunSomeTests` para una tarea, `RunAllTests` para la suite, `RenderPreview`, skill `device-interaction`) y la línea «Proyecto de Xcode» (no tocar `project.pbxproj`; un paquete SPM nuevo se pide al usuario). **Proyectos ya creados:** funcionan con su bloque actual; para tener el nuevo, sustituye el bloque `## AFSD` por el de `afsd-init` paso 5 con las líneas de `plataforma.md`.
- **Modelos por fase** en `/afsd:build` (Opus piensa, Sonnet hace; el último arreglo sube a Opus) y en `afsd auto`.
- `check.sh` mira también `.kt` y añade a la huella los módulos y dependencias de Gradle **solo si hay Gradle**: la huella de los proyectos de Apple no cambia (comprobado con FeedingSnakeTracker, Hootara y HootaraSplashAquarium).
- El hook de edición lee las extensiones de `plataforma.md` (aquí `.swift`).
- `afsd ping` dice la plataforma. Nuevo `tools/sync-core.sh`.
- Probado: hook, huellas sin cambios, workflow con agentes simulados (modelos por fase) y sincronización con `afsd-android`. Sin probar en real: `init`/`adopt` con las skills nuevas.
- Copia de la 0.10.0 en `_backup-0.10.0.tar.gz`.

## Cambios en 0.10.0
- **Suite completa solo al cerrar cada feature.** Antes, cada spec ejecutaba todos los tests; ahora solo los de su zona (y la suite entera en la última spec de la feature o de la tanda). Es el mayor ahorro de tokens y tiempo.
- **`/afsd:stop` y `/afsd:resume`** (carpeta nueva `commands/`): archivo `02-DOCS/build/STOP`; el workflow lo comprueba al cerrar cada spec (dentro del agente de cierre, sin llamadas extra) y se detiene tras el commit. Si existe al lanzar, no arranca.
- **Decisiones `[bloqueante]` / `[decidido]`**: la spec afectada se aparca (`wip(build)`), el build sigue con lo que no depende de ella y el informe lo lista. Opción `PARAR_SI_BLOQUEANTE`.
- **Registro de coste** en `02-DOCS/build/coste.md` (una línea por spec).
- **Tests colgados**: la verificación abandona una ejecución que no termina en ~10 minutos y devuelve los tests `started` sin resultado; el agente de arreglo los corrige. No hay temporizador en el script (no se ha verificado que el runtime lo permita).
- Permiso nuevo propuesto por `afsd build plan`: `Bash(rm -f 02-DOCS/build/STOP)`. En proyectos ya planificados, añádelo a mano en `.claude/settings.local.json`.
- Probado: el script con agentes simulados (suite completa solo en la última de cada feature, STOP tras una spec, spec aparcada con sus dependientes saltadas, coste y STOP en el prompt de cierre). Sin probar en real: `/afsd:stop` y `/afsd:resume` con el workflow en marcha (si se pueden ejecutar desde la misma sesión), y el formato de `commands/` en Claude Code.
- Copia de la 0.9.1 en `_backup-0.9.1.tar.gz`.

## Cambios en 0.9.1
- Aviso de cuelgues: cada agente tiene `stallMs` de 10 min (Claude Code lo reinicia solo; en `/workflows` se ve «(retry N)»). Si un test se cuelga, el workflow escribe `⚠ CUELGUE en <spec>` encima de las fases y lo cuenta como fallo de la spec con el motivo. Si ves «(retry N)», mira en Xcode el test «started» sin resultado y páralo con ⌘.
- `afsd init`, `afsd adopt` y `afsd build plan` comprueban una vez que el scheme es testable y que el simulador activo cumple la iOS mínima de los targets (paso 3b de `afsd-init`).
- Tests que no se cuelgan: los tests con async o streams llevan `.timeLimit(.minutes(1))`, `test.sh` usa los límites de tiempo de `xcodebuild`, y las skills y el workflow indican qué hacer si una ejecución no termina (buscar el test `started` sin resultado).

## Cambios en 0.9.0
- `afsd build` pasa a ser un **workflow dinámico** de Claude Code (`workflows/afsd-build.js`, se lanza con `/afsd:build`): un agente nuevo por fase, respuestas en JSON validado, la decisión de si una spec pasa la toma el código (0 tests nunca pasa), revisor independiente, bloqueo con `git stash` y salto de las dependientes, y opción `maxSpecs`.
- Retirados `bin/afsd-run.sh` y el modo `afsd build next` (sesiones `claude -p` en bucle): sus señales eran débiles (una línea de texto y cambios en git), pedía el permiso de Xcode por proceso y fallaba al llegar al límite de uso.
- `afsd build plan` propone los permisos en `.claude/settings.local.json` (ignorado con `.git/info/exclude`).
- Probado: el script con un simulador del runtime y agentes falsos (spec que pasa, 0 tests, revisor que rechaza, bloqueo con dependientes, bloqueos de ejecuciones anteriores, `maxSpecs`, agente caído). Pendiente en real: que los agentes del workflow tengan el MCP de Xcode y las skills, y que los permisos eviten preguntas.
- Copia de la 0.8.1 en `_backup-0.8.1.tar.gz`.

## Cambios en 0.8.1
- **Simulador de pruebas: el que tengas seleccionado en Xcode** (destino activo). Sustituye a la regla de la iOS mínima y a cambiar el destino por MCP de la 0.8.0: los tests por MCP usan ese destino y AFSD no lo toca. Si el destino activo no es un simulador (dispositivo físico o `Any iOS …`), avisa y para.
- `test.sh` (respaldo sin MCP) usa el identificador del simulador (`id=`) y, si falla antes de ejecutar tests, enseña el principio de la salida completa en vez de solo las líneas filtradas.
- Proyectos creados con 0.8.0: pide «regenera `01-TOOLS/build/test.sh` según `afsd-init` paso 3» y sustituye el bloque `## AFSD` de `CLAUDE.md`.
- Copia de la 0.8.0 en `_backup-0.8.0.tar.gz`.

## Cambios en 0.8.0 (la parte del simulador la sustituye la 0.8.1)
- Simulador de pruebas: **un iPhone con la versión mínima de iOS que soporta la app** (`IPHONEOS_DEPLOYMENT_TARGET`), salvo que pidas otro. Solo uno, para no multiplicar tiempo ni tokens.
  `init` y `adopt` lo eligen solos; si falta ese runtime, dicen cómo instalarlo y usan mientras el más bajo disponible (`PROVISIONAL`). `build plan` avisa si el `test.sh` no cumple la regla.
- Con MCP, los tests van por MCP (`RunSomeTests` en cada tarea, `RunAllTests` al cerrar) tras fijar el destino del proyecto con `XcodeSwitchRunDestination`, porque esas herramientas no aceptan destino y usan el activo en Xcode. `test.sh` es la definición del simulador y el respaldo sin MCP; filtra la salida (máx. 60 líneas).
- Proyectos ya creados: su `test.sh` no cambia. Para aplicarlo, pide «regenera `01-TOOLS/build/test.sh` según `afsd-init` paso 3» y sustituye el bloque `## AFSD` de `CLAUDE.md`.
- Visto en real: con Swift Testing, `RunAllTests` devuelve `total: 0` aunque el test pase. Las skills mandan leer el log de consola y exigir al menos un test ejecutado.
- Copia de la 0.7.0 en `_backup-0.7.0.tar.gz`.

## Cambios en 0.7.0
- Nueva skill `afsd-build` (`plan`, `next`, `report`) y script `bin/afsd-run.sh`: construye una app o un juego entero desde su documento de diseño, una spec por sesión de Claude Code (`claude -p`), con subagentes, tests y commit por spec, hasta terminar el roadmap.
- Pagos preparados: feature `pagos-base` con `PurchaseService` (conceptos de RevenueCat) y un stub; `pagos-revenuecat` queda escrita y aparcada. `afsd feature` activa features aparcadas.
- Hook PreToolUse: con `AFSD_BUILD=1` deniega (no pregunta) editar `.swift` fuera de implementación.
- Corregida la ruta de `cxa` (`~/Repos/afsd-plugin`).
- Probado: el bucle con `claude` y `xcrun` simulados (fin, atasco, errores, sin MCP) y el hook. Pendiente en real: todo `afsd build`. Copia de la 0.6.0 en `_backup-0.6.0.tar.gz`.

## Cambios en 0.6.0
- Nueva skill `afsd-lessons`: captura lecciones al corregirte (no solo al cerrar), con causa raíz sin culpas, hogar (`lessons.md`, `CLAUDE.md`, regla `check:` propuesta o spec) y regla de recurrencia (1.ª nota, 2.ª barrera, 3.ª la barrera falló). `afsd lessons review` para repasar y archivar.
- El hook SessionStart inyecta las 5 últimas lecciones sin promover (unos 300 tokens como máximo); sin ellas, `lessons.md` no se leía nunca.
- `close`, `quick` e `init` usan `afsd-lessons`; el bloque `## AFSD` de `CLAUDE.md` gana una línea (en proyectos anteriores: sustituir el bloque como en 0.1.0, paso 5 de `afsd-init`).
- Sin promoción entre proyectos: nada escribe fuera del proyecto ni en el plugin. Las Reglas de `arquitectura.md` solo se proponen.
- Copia de la 0.5.0 en `_backup-0.5.0.tar.gz`. Pendiente de probar en real: todo lo anterior.

## Cambios en 0.5.0
- `init` y `adopt` exigen un proyecto de Xcode existente (nunca lo crean) y ofrecen al final el commit del andamiaje.
- Modificar features: `afsd feature` genera spec con `Modifica:`; `plan` actualiza tests afectados; `close` reescribe la spec antigua.
- Nueva skill `afsd-quick`; el hook de edición no pregunta si existe `02-DOCS/.quick` de menos de 30 min.
- Pendiente de probar en real: todo lo anterior.

## Cambios en 0.4.0
- Nueva skill `afsd-auto`: modo automático con subagentes (sin probar).
- Incluidas cinco skills de código Swift de terceros (ver `THIRD_PARTY_NOTICES.md`); preset `ios-clean` con iOS 26.

## Cambios en 0.3.0
- Uso principal en Claude Code con `--plugin-dir`; hooks SessionStart, PreToolUse y Stop.
- Las skills piden usar las herramientas MCP de Xcode para compilar, tests y previews (si no hay, `test.sh`).
- La sección Actual y la huella de `arquitectura.md` solo las actualiza `afsd close` (o `afsd arch sync`); `afsd plan` ya no las toca.
- Recordatorio explícito: si se propone un chat nuevo, antes se escribe la nota de sesión.
- `afsd ping` reescrita: comprueba versión, proyecto y hooks. Copia de la 0.2.0 en `_backup-0.2.0.tar.gz`.

## Cambios en 0.2.0
- Nueva skill `afsd-arch` (define, sync), `check.sh` y preset `ios-clean`.
- `init` ya no decide arquitectura; su siguiente paso es `afsd arch define`. `adopt` delega el mapa en `afsd arch sync`.
- Bloque AFSD de `CLAUDE.md` ampliado (arquitectura, decisiones `D-NN`, regla completa de cambio de chat). Las skills llevan solo un recordatorio corto.
- `afsd close` ejecuta `check.sh` y actualiza Actual y la huella. `afsd feature` avisa si no hay Reglas.
- Copia de la 0.1.0 en `_backup-0.1.0.tar.gz`.

**Proyectos creados con 0.1.0** (p. ej. `PruebaCrearPluginAFSD`): ejecutar `afsd arch sync`, que migra `arquitectura.md` al formato nuevo;
y sustituir a mano el bloque `## AFSD` de su `CLAUDE.md` por el de `skills/afsd-init/SKILL.md` (paso 5).

## Pendiente
- Probar en real `afsd init` y `afsd adopt` con el núcleo de 0.11.0 (leen `plataforma.md`).
- Probar en real las novedades de 0.10.0 (ver sus cambios).
- Probar `/afsd:build` en real: que los agentes del workflow tienen el MCP de Xcode y las skills de AFSD, que `Workflow(afsd:build)` y los demás permisos evitan preguntas, y cuánto gasta una spec.
- Probar el hook Stop en real.
- Comprobar el nombre real de las herramientas MCP de Xcode en Claude Code (el hook de edición reconoce `mcp__…XcodeWrite/XcodeUpdate`).
- Los minutos de `02-DOCS/build/coste.md` salen siempre 0: el runtime de workflows no permite `Date.now()` (lo captura `ahora()`). Habría que medirlos de otra forma.
- Fase 2: modo `afsd arch check`; comprobación de Reglas en `afsd plan`; lista de deuda (Objetivo frente a Actual) en `index.md`; tamaños S/M/L; paquetes Swift locales como opción del preset.
- Skill propia de código Swift (convenciones de Carlos) dentro del plugin.
- Probar `afsd adopt`, `afsd auto` y `afsd quick` en proyectos reales.
- Sustituir «Carlos» por tu nombre completo en el copyright de `THIRD_PARTY_NOTICES.md` y decidir la licencia del resto del plugin (no hay `LICENSE` en la raíz).
## Notas para quien (o el agente que) continúe
- El plug-in usa el mismo formato que los de Claude Code: `.claude-plugin/plugin.json` + `skills/<nombre>/SKILL.md`.
- Editar las skills en esta carpeta; en Xcode, quitar y volver a añadir el plug-in para que cargue los cambios.
- Los chats del agente de Xcode no son visibles desde fuera: para revisar un paso, mirar los archivos de `02-DOCS` y `git log` del proyecto.
# afsd
