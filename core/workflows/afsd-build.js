export const meta = {
  name: 'build',
  description: 'AFSD: construye la app entera desde el roadmap aprobado, una spec tras otra. Cada fase la hace un agente nuevo (contexto limpio), con verificación por pruebas, revisor independiente y un commit por spec. Pagos solo preparados.',
  phases: ['Preparar', 'Informe'],
}

// Opciones (opcionales): /afsd:build con maxSpecs 3  →  args = { maxSpecs: 3 }
// args puede llegar como objeto ({maxSpecs: 3}) o como texto ("con maxSpecs 3", "3", "maxSpecs=3", "max spec 1", "max 2", "1 spec")
const opts = (typeof args === 'object' && args !== null) ? args : {}
const texto = typeof args === 'string' ? args : ''
const delTexto = (texto.match(/max[\s_-]*(?:specs?)?\D{0,3}(\d+)/i) || texto.match(/(\d+)\s*specs?\b/i) || texto.match(/^\s*(\d+)\s*$/) || [])[1]
const pedido = Number.isInteger(opts.maxSpecs) ? opts.maxSpecs : parseInt(opts.maxSpecs ?? delTexto, 10)
const MAX_SPECS = Number.isInteger(pedido) && pedido > 0 ? pedido : Infinity
// Modo lowcost (Sonnet como máximo): /afsd:build lowcost (solo este lanzamiento) o la marca .claude/afsd-lowcost.json (skill afsd-lowcost)
let lowcost = opts.lowcost === true || opts.lowcost === 'true' || /low[\s_-]?cost/i.test(texto)
const MAX_RONDAS = 8    // rondas de implementación por spec (máx. TAREAS_POR_RONDA tareas por ronda)
const TAREAS_POR_RONDA = 5 // cada agente nuevo paga de nuevo su contexto base: menos rondas, menos tokens (datos: 4,6 agentes de código por spec con 3)
const MAX_ARREGLOS = 3  // intentos de arreglo cuando falla la verificación o la revisión; el effort sube en cada uno (ESCALERA)
// Modelo y effort de cada papel (plan Pro: ahorra cuota). Son los mismos que los agentes del plugin (agents/afsd-*.md).
// Opus piensa (spec, plan, revisión, tareas de dificultad alta y último arreglo); Sonnet hace (código fácil, verificar, cerrar).
// model null = el modelo de la sesión; effort null = el de la sesión. Para todo Opus: coder.model = 'opus'.
// Por proyecto, sin tocar el plugin: 02-DOCS/modelos.json cambia solo los papeles que nombra (lo lee el agente de preparación).
const PAPEL = {
// Effort adaptativo (0.14.0): todo empieza en medium y sube solo cuando hay señal (ESCALERA de arreglos). El revisor
// se queda en high: es el detector de calidad (en 24 specs medidas, sus 6 rechazos fueron todos fallos reales).
// Datos que lo justifican (FeedingSnake, 24 specs): Opus high era el 80 % del coste y hacía 34 turnos por agente de código frente a 19.
// 0.17.0: spec y plan los hace un solo agente (papel spec): lee el diseño una vez y paga un contexto base menos por spec.
  spec:      { model: 'opus',   effort: 'medium' },
  planner:   { model: 'opus',   effort: 'medium' }, // ya no lo usa el workflow (spec y plan van juntos); lo siguen usando afsd plan y afsd auto
  coder:     { model: 'sonnet', effort: 'medium' }, // tareas de dificultad baja, primer arreglo y preparar
  coderAlta: { model: 'opus',   effort: 'medium' }, // tareas de dificultad alta (sube a high en los arreglos)
  reviewer:  { model: 'opus',   effort: 'high' },
  closer:    { model: 'sonnet', effort: 'low' },    // verificar, cerrar, bloquear, aparcar
}
// Arreglo n: [papel, effort]. Cada intento fallido sube un peldaño; el último, Opus en high.
const ESCALERA = [null, ['coder', 'high'], ['coderAlta', 'high'], ['coderAlta', 'high']]
// Lowcost: Sonnet hace también lo que hacía Opus, con más effort para compensar. El tope manda sobre modelos.json (su effort sí vale).
const LOWCOST_EFFORT = { spec: 'high', planner: 'high', coderAlta: 'high', reviewer: 'high' }
const HASTA_SONNET = ['sonnet', 'haiku']
function limitarModelos() {
  const avisos = []
  for (const [papel, p] of Object.entries(PAPEL)) {
    if (HASTA_SONNET.includes(p.model)) continue
    if (p.model !== DE_SERIE[papel]) avisos.push(`${papel}.model ${p.model} pasa a sonnet (modo lowcost)`)
    p.model = 'sonnet'
  }
  return avisos
}
const DE_SERIE = Object.fromEntries(Object.entries(PAPEL).map(([k, p]) => [k, p.model]))
const MODELOS = ['opus', 'sonnet', 'haiku', 'fable']
const EFFORTS = ['low', 'medium', 'high', 'xhigh', 'max']
// Aplica 02-DOCS/modelos.json sobre PAPEL; devuelve los avisos de lo que no entiende (se ignora)
function aplicarModelos(texto) {
  const avisos = []
  if (!texto || !texto.trim()) return avisos
  let m
  try { m = JSON.parse(texto) } catch (e) { return ['02-DOCS/modelos.json no es JSON válido: se ignora'] }
  if (!m || typeof m !== 'object' || Array.isArray(m)) return ['02-DOCS/modelos.json debe ser un objeto: se ignora']
  for (const [papel, v] of Object.entries(m)) {
    if (!PAPEL[papel]) { if (papel !== 'portReader') avisos.push(`papel desconocido: ${papel}`); continue }
    if (papel === 'planner') avisos.push('planner no se usa en /afsd:build: el plan lo escribe el agente de la spec (papel spec)')
    if (!v || typeof v !== 'object') { avisos.push(`${papel}: debe ser {model, effort}`); continue }
    if (v.model !== undefined) { if (MODELOS.includes(v.model)) PAPEL[papel].model = v.model; else avisos.push(`${papel}.model no válido: ${v.model}`) }
    if (v.effort !== undefined) { if (EFFORTS.includes(v.effort)) PAPEL[papel].effort = v.effort; else avisos.push(`${papel}.effort no válido: ${v.effort}`) }
  }
  return avisos
}
const PARAR_SI_BLOQUEANTE = false // true: al aparcar una spec por una decisión bloqueante, el workflow se detiene en vez de seguir con las que no dependen de ella
const ahora = () => { try { return Date.now() } catch (e) { return 0 } }

const COMUN = `Eres un agente de AFSD en modo build: la app se construye sola a partir de 02-DOCS/specs/_roadmap.md. Trabajas en el directorio actual, que es la raíz del proyecto.
Reglas:
- No hay nadie a quien preguntar. Si algo es dudoso, decide lo más razonable y añádelo al final de 02-DOCS/wiki/decisions.md terminado en " [revisar]".
- Lee solo lo que necesites (el roadmap, wiki/juego.md, la spec y su plan, el código de la zona que tocas). No explores el proyecto entero. estado.md, solo si el paso te pide escribirlo. No releas un archivo que ya leíste en este paso.
- Tokens: cada resultado de herramienta se vuelve a pagar en cada turno siguiente. Busca con rg o grep acotados (rutas concretas, -n, -l o -m 20); de un archivo de más de 150 líneas lee solo el tramo que necesitas (rg -n para encontrarlo, después Read con offset y limit o sed -n 'a,bp'); nunca cat de archivos enteros ni bucles for…cat sobre varios archivos; filtra las salidas largas (tail, grep). Junta en un solo turno las llamadas que no dependen entre sí. Carga solo la skill que nombra el paso.
- 02-DOCS/wiki/decisions.md es muy grande: nunca lo leas entero. Para lo tuyo, rg -n "<feature>/|\\[decidido\\]|\\[bloqueante\\]" 02-DOCS/wiki/decisions.md; para numerar la siguiente, tail -n 2; para añadir, cat >> o echo >>.
- Capturas (PNG): ábrelas solo si el paso pide comprobar algo visual, solo las nuevas o cambiadas en esta spec (no las de otras pantallas), y cada una una sola vez.
- Compilar, tests, previews y capturas: como dice el bloque AFSD de CLAUDE.md (herramientas, dispositivo de pruebas, tests de una tarea frente a suite completa). No cambies el dispositivo de pruebas activo. Si las herramientas que nombra no están, usa 01-TOOLS/build/test.sh.
- Cuenta los tests en la salida real (el log), no en un resumen que puede salir vacío.
- Tests que no se cuelgan: aplica la línea "Tests que no se cuelgan" de CLAUDE.md. Si una ejecución no responde en unos minutos, párala y trata como colgado el test que empezó y no terminó; arréglalo antes de seguir.
- Nunca marques [x] sin prueba. Respeta las Reglas de 02-DOCS/wiki/arquitectura.md y lo que CLAUDE.md dice del proyecto del IDE (targets o módulos, versión mínima, firma, dependencias). Nunca hagas push. Nunca añadas 02-DOCS/build/STOP a un commit.
- Decisiones bloqueantes: si una decisión cambia lo que la spec tiene que cumplir (valores, reglas o comportamiento del diseño), sobre todo si no pudiste leer el diseño o es ambiguo, anótala en decisions.md terminada en " [bloqueante]" (no en " [revisar]"), devuélvela en \`bloqueantes\` y no implementes a ciegas esa parte. Lo que no cambia el resultado (detalles, nombres, orden) sigue siendo " [revisar]". Si devuelves bloqueantes en el paso SPEC, deja la spec en "Estado: borrador".
- Las líneas de decisions.md terminadas en " [decidido]" son órdenes del usuario y mandan sobre la spec y el diseño: lee las de tu spec y respétalas.`

// --- Esquemas de respuesta -------------------------------------------------
const STR = { type: 'string' }
const INT = { type: 'integer', minimum: 0 }
const BOOL = { type: 'boolean' }
const lista = items => ({ type: 'array', items })
const obj = props => ({ type: 'object', required: Object.keys(props), properties: props })

const E_PREPARAR = obj({ ok: BOOL, motivo: STR, mcp: BOOL, modelos: STR, lowcost: BOOL, featuresBloqueadas: lista(STR), specs: lista(obj({ feature: STR, spec: STR, dependeDe: lista(STR) })) })
const E_PASO = obj({ ok: BOOL, motivo: STR })
const E_FIN = obj({ ok: BOOL, motivo: STR, parar: BOOL })
const E_SPEC = obj({ ok: BOOL, motivo: STR, criterios: INT, bloqueantes: lista(STR) })
const DIFICULTAD = { type: 'string', enum: ['baja', 'alta', 'ninguna'] } // la de la primera tarea [ ] que queda
const E_PLAN = obj({ ok: BOOL, motivo: STR, tareas: INT, siguienteDificultad: DIFICULTAD, bloqueantes: lista(STR) })
const E_SPEC_PLAN = obj({ ok: BOOL, motivo: STR, criterios: INT, tareas: INT, siguienteDificultad: DIFICULTAD, bloqueantes: lista(STR) })
const E_IMPL = obj({ ok: BOOL, motivo: STR, hechasAhora: INT, pendientes: INT, siguienteDificultad: DIFICULTAD, bloqueantes: lista(STR) })
const E_VERIFICAR = obj({
  testsEjecutados: INT, testsFallidos: INT, violaciones: INT, tareasPendientes: INT,
  criterios: lista(obj({ id: STR, estado: { type: 'string', enum: ['ok', 'falla', 'manual'] }, prueba: STR })),
  fallos: lista(STR), colgados: lista(STR),
})
const E_REVISAR = obj({ aprobado: BOOL, problemas: lista(STR) })
const E_CERRAR = obj({ ok: BOOL, motivo: STR, commit: STR, revisar: lista(STR), parar: BOOL })

// stallMs: si un agente pasa 10 min sin ninguna salida (p. ej. una ejecución de tests colgada), Claude Code lo reinicia solo.
// En /workflows se ve como «(retry N)». Tras 6 intentos fallidos agent() devuelve null y se avisa como cuelgue.
const STALL_MS = 600000
// effort: sube el del papel para este paso (escalera); la etiqueta lo lleva entre corchetes para que coste.py compare efforts
function paso(papel, prompt, schema, label, effort) {
  const e = effort || PAPEL[papel].effort
  const o = { schema, label: e ? `${label} [${e}]` : label, stallMs: STALL_MS }
  if (PAPEL[papel].model) o.model = PAPEL[papel].model
  if (e) o.effort = e
  return agent(COMUN + '\n\n' + prompt, o)
}
const CUELGUE = 'sin respuesta tras varios reinicios: posible cuelgue (busca el test que empezó y no terminó, y para la ejecución)'
const fallo = (r, porDefecto) => ({ ok: false, motivo: (r && r.motivo) || porDefecto })

// Lo que tiene que estar bien para cerrar una spec. "0 tests" nunca cuenta como prueba.
function problemasDe(v) {
  const p = []
  if (v.testsEjecutados === 0) p.push('no se ejecutó ningún test (0 tests no cuenta como prueba)')
  if (v.testsFallidos > 0) p.push(`${v.testsFallidos} test(s) fallan`)
  if (v.violaciones > 0) p.push(`${v.violaciones} violación(es) de arquitectura en archivos de esta spec`)
  if (v.tareasPendientes > 0) p.push(`quedan ${v.tareasPendientes} tarea(s) [ ] en el plan`)
  if (v.criterios.length === 0) p.push('no se comprobó ningún criterio de aceptación')
  for (const c of v.criterios) if (c.estado === 'falla') p.push(`criterio ${c.id} falla: ${c.prueba}`)
  for (const t of v.colgados || []) p.push(`test colgado: ${t} (ponle límite de tiempo como dice CLAUDE.md y suscríbete antes de provocar el evento)`)
  return p.concat(v.fallos || [])
}

// Decisión bloqueante devuelta por un agente: la spec se aparca, no se da por fallida
const bloqueo = r => (r && r.bloqueantes && r.bloqueantes.length) ? { ok: false, decision: true, motivo: r.bloqueantes.slice(0, 3).join('; ') } : null

// completa=true: esta spec cierra su feature (o la tanda), así que se ejecuta la suite entera
async function construir(s, id, completa) {
  const rutaSpec = `02-DOCS/specs/${s.feature}/${s.spec}.md`
  const t0 = ahora()
  let rondas = 0
  let arreglos = 0
  const ambito = completa
    ? 'ejecuta TODOS los tests (la suite completa, como dice CLAUDE.md): esta spec cierra su feature'
    : 'ejecuta los tests que decide bash 01-TOOLS/tests/tests-afectados.sh (si no existe o difiere, cópialo de skills/afsd-close/tests-afectados.sh del plugin), obedece su línea Decisión como dice afsd-close paso 2 y registra cada orden que ejecutes con --registrar; sin mapa ni script, los tests de esta spec y de su zona (los archivos de test nuevos o modificados según git status, más los de las features cuyo código haya tocado). La suite completa se ejecuta al cerrar la feature. Si la herramienta disponible solo ejecuta todo, vale igual'

  // Spec y plan en un solo agente (0.17.0): lee el diseño una vez y se ahorra un contexto base por spec
  const plan = await paso('spec', `Paso SPEC Y PLAN de ${id}.
Primero la spec: carga la skill afsd-feature (herramienta Skill) y haz sus pasos 1, 4 y 5 para la spec ${s.spec} de la feature ${s.feature}, con estas reglas del modo build:
- usa 02-DOCS/wiki/juego.md y solo la sección § del documento de diseño (ruta en la línea "Fuente:" del roadmap; si es relativa a 02-DOCS/specs, resuélvela desde ahí; el archivo existe, no digas que no está disponible sin comprobarlo con Read) que cubre esta spec; búscala con rg -n y lee solo ese tramo;
- si ${rutaSpec} ya existe y está aprobada, no la reescribas;
- máximo 8 criterios, cada uno comprobable con un test o en el dispositivo de pruebas; la lógica del juego, en modelos puros (Domain, sin frameworks de interfaz) con tests;
- aprobación automática: "Estado: aprobada" en la spec y en su fila de _feature.md (créalo con "Estado: en curso" si la feature es nueva); fila del roadmap "en curso".
Si en la spec hay bloqueantes, déjala en "Estado: borrador", devuélvelos y no hagas el plan.
Después el plan: carga la skill afsd-plan y haz sus pasos 1 a 3 para ${rutaSpec}, con la dificultad de cada tarea (no releas lo que ya leíste para la spec). Si ya hay un plan aprobado, no lo reescribas. Aprobación automática: "Estado: aprobado" en el plan; estado.md con Feature activa ${s.feature}, Spec activa ${s.spec}, Fase: implementación y Siguiente paso: /afsd:build.
Devuelve criterios (los de la spec), tareas (las del plan) y en siguienteDificultad la de la primera tarea [ ].`, E_SPEC_PLAN, `${id} · spec y plan`)
  const bPlan = bloqueo(plan)
  if (bPlan) return bPlan
  if (!plan || !plan.ok) return fallo(plan, 'no se pudo escribir la spec o el plan')

  let dificultad = plan.siguienteDificultad === 'alta' ? 'alta' : 'baja'
  let huboAlta = dificultad === 'alta'
  for (let ronda = 1; ronda <= MAX_RONDAS; ronda++) {
    const imp = await paso(dificultad === 'alta' ? 'coderAlta' : 'coder', `Paso IMPLEMENTAR de ${id}, ronda ${ronda}. Carga la skill afsd-plan y sigue su paso 4: haz como máximo ${TAREAS_POR_RONDA} tareas [ ] consecutivas de dificultad ${dificultad} (una tarea sin dificultad cuenta como baja) de 02-DOCS/specs/${s.feature}/${s.spec}.plan.md, empezando por la primera [ ] y parando en la primera de otra dificultad. Si la tarea se comprueba con un test, escribe primero el test y comprueba que falla. Cada tarea con su comprobación (build y solo los tests de la tarea, como dice CLAUDE.md). Marca [x] en el plan justo después de comprobar cada tarea, no al final de la ronda (si te cancelan, lo hecho debe quedar anotado). Marca [x] solo lo comprobado. Las tareas que solo se pueden comprobar a mano en el dispositivo de pruebas pásalas a [~] sin intentarlas. Si un test falla y no lo resuelves en 2 intentos, para: ok=false y en motivo el fallo exacto. Devuelve hechasAhora (tareas que pasaste a [x] o [~] en esta ronda), pendientes (tareas [ ] que quedan) y siguienteDificultad (la de la primera [ ] que queda).`, E_IMPL, `${id} · código ${ronda} (${dificultad})`)
    rondas = ronda
    const bImp = bloqueo(imp)
    if (bImp) return bImp
    if (!imp || !imp.ok || imp.pendientes === 0 || imp.hechasAhora === 0) break // los fallos los recoge la verificación
    dificultad = imp.siguienteDificultad === 'alta' ? 'alta' : 'baja'
    if (dificultad === 'alta') huboAlta = true
  }

  let v = null
  let problemas = []
  let revisado = false
  for (let intento = 0; intento <= MAX_ARREGLOS; intento++) {
    if (intento > 0) {
      arreglos = intento
      const [papel, effort] = ESCALERA[intento]
      const arr = await paso(papel, `Paso ARREGLAR de ${id}, intento ${intento}. Arregla estos problemas:\n- ${problemas.join('\n- ')}\nSi quedan tareas [ ] en el plan, termínalas (afsd-plan paso 4). No cambies la spec salvo que el comportamiento real del sistema la contradiga (entonces corrige su texto como dice afsd-close). Ejecuta los tests afectados. Devuelve ok=false solo si no has podido arreglarlo, con el motivo.`, E_PASO, `${id} · arreglo ${intento}`, effort)
      if (!arr) return fallo(null, 'falló el agente de arreglo')
    }

    v = await paso('closer', `Paso VERIFICAR de ${id}. No edites código ni la spec. Carga la skill afsd-close y haz SOLO su paso 2 (verificar con pruebas), sin marcar casillas ni hacer commit:
- compila y ${ambito}; cuenta los tests ejecutados y fallidos en el log de consola, no en el resumen; si la ejecución no termina en unos 10 minutos, abandónala (párala) y devuelve en colgados los tests que empezaron sin resultado (testsEjecutados cuenta solo los que terminaron);
- ejecuta bash 01-TOOLS/arch/check.sh y cuenta solo las violaciones en archivos que tocó esta spec (git status y git diff --name-only HEAD);
- cuenta las tareas [ ] que quedan en el plan;
- para cada criterio de aceptación de ${rutaSpec}: "ok" con la prueba concreta (test, build, preview o captura, como dice CLAUDE.md), "falla" con el porqué, o "manual" si solo lo puede juzgar una persona (aspecto, sensación), diciendo qué probar.`, E_VERIFICAR, `${id} · verificar`)
    if (!v) { log(`⚠ CUELGUE en ${id}: la verificación no responde`); return fallo(null, 'verificación ' + CUELGUE) }
    if ((v.colgados || []).length) log(`⚠ CUELGUE en ${id}: ${v.colgados.join(', ')} (el agente lo abandonó y se intenta arreglar)`)

    problemas = problemasDe(v)
    // Revisión independiente solo si hay riesgo (0.17.0): alguna tarea de dificultad alta, algún arreglo o criterios manuales.
    // Una spec solo de tareas baja que pasa la verificación a la primera se cierra sin revisor (Opus high era el 15 % del coste).
    const sinRiesgo = !huboAlta && intento === 0 && !v.criterios.some(c => c.estado === 'manual')
    if (problemas.length === 0 && sinRiesgo) { revisado = false; break }
    if (problemas.length === 0) {
      revisado = true
      const rev = await paso('reviewer', `Paso REVISAR de ${id}. Eres un revisor independiente: no escribiste este código y no edites nada. Lee ${rutaSpec}, su plan y los cambios de esta spec (git status, git diff HEAD y los archivos nuevos). Comprueba que:
1. cada criterio de aceptación está implementado de verdad, no simulado ni escrito a medida para el test;
2. cada criterio con test tiene uno que fallaría si el comportamiento se rompe (nada de tests vacíos o triviales);
3. se cumplen las Reglas de 02-DOCS/wiki/arquitectura.md;
4. no hay cambios ajenos a la spec;
5. si existe 02-DOCS/wiki/port.md (la app es un port), el comportamiento coincide con el del origen: lee el "Origen:" de la § del documento de diseño que cubre la spec (las diferencias deben estar en una decisión o en §11–§12).
Aprueba (aprobado=true) si no hay problemas reales; no bloquees por estilo o gustos. Cada problema, en una frase concreta con su archivo.`, E_REVISAR, `${id} · revisión`)
      if (!rev) return fallo(null, 'falló el agente revisor')
      if (rev.aprobado) break
      problemas = rev.problemas.length ? rev.problemas.map(p => `revisor: ${p}`) : ['el revisor no aprobó (sin motivo)']
    }
    if (intento === MAX_ARREGLOS) return { ok: false, motivo: problemas.slice(0, 3).join('; ') }
  }

  const cierre = await paso('closer', `Paso CERRAR de ${id}. La verificación pasó${revisado ? ' y el revisor aprobó' : ' (spec solo de tareas de dificultad baja, sin arreglos: sin revisor)'}. Resultado por criterio: ${JSON.stringify(v.criterios)}.
Carga la skill afsd-close y haz sus pasos 3 a 5 con estas reglas del modo build:
- marca cada criterio según ese resultado: ok → [x] con su prueba; manual → [~] (no pidas revisión al usuario);
- añade a 02-DOCS/build/revision.md (créalo con "# Revisión manual" si falta; solo se añade) una línea por criterio manual y por decisión [revisar] de esta spec: "- <fecha> · ${id} · <qué revisar o probar>";
- lecciones con afsd-lessons, pero sin escribir reglas en CLAUDE.md: las reglas propuestas van también a revision.md;
- coste: añade al final de 02-DOCS/build/coste.md (créalo con "# Coste por spec" y la cabecera de tabla "| fecha | spec | minutos | rondas de código | arreglos | tests |" si falta) la línea "| <fecha> | ${id} | ${t0 ? Math.round((ahora() - t0) / 60000) : '-'} | ${rondas} | ${arreglos} | ${v.testsEjecutados} |" (los minutos no cuentan este cierre; "-" si el script no tiene reloj: los da coste.py de la skill afsd-build, con los tokens y el coste real); va en el mismo commit;
- orden obligatorio, para poder reanudar si te cancelan: primero todo lo demás (criterios, revision.md, lecciones, wiki); lo ÚLTIMO, justo antes del commit, el roadmap (✓ en la spec ${s.spec}; si era la última de ${s.feature}, la feature pasa a "hecha") y estado.md (sin spec activa, Siguiente paso: /afsd:build);
- no dejes pasar tiempo entre esos dos cambios y el commit: hazlos y commitea seguido.
Después haz un commit sin pedir confirmación, solo con los archivos de esta spec y de 02-DOCS: "feat(${s.feature}): ${s.spec} — <resumen en una línea>". Sin push. Devuelve el hash corto del commit y, en revisar, las líneas que añadiste a revision.md. Después del commit, comprueba con \`test -e 02-DOCS/build/STOP\` y devuelve parar=true si existe (false si no).`, E_CERRAR, `${id} · cerrar`)
  if (!cierre || !cierre.ok) return fallo(cierre, 'no se pudo cerrar ni hacer el commit')
  return { ok: true, commit: cierre.commit, revisar: cierre.revisar, parar: !!cierre.parar }
}

async function bloquear(id, motivo) {
  return await paso('closer', `Paso BLOQUEAR de ${id}. Esta spec no se pudo terminar: ${motivo}.
1. Guarda el trabajo a medias: git stash push -u -m "afsd-build ${id}".
2. En 02-DOCS/specs/_roadmap.md, marca la fila de su feature como "bloqueada (<motivo en 6 palabras>)".
3. En 02-DOCS/wiki/estado.md, sin spec activa y Siguiente paso: afsd build report.
4. Commit solo de esos dos archivos: "chore(build): ${id} bloqueada". Sin push.
5. Comprueba con \`test -e 02-DOCS/build/STOP\` y devuelve parar=true si existe (false si no).`, E_FIN, `${id} · bloquear`)
}

// Spec que espera una decisión del usuario (línea [bloqueante] en decisions.md): se guarda lo hecho y se sigue con lo que no depende de ella
async function aparcar(id, motivo) {
  return await paso('closer', `Paso APARCAR de ${id}. Esta spec espera una decisión del usuario: ${motivo}.
1. En 02-DOCS/specs/_roadmap.md, marca la fila de su feature como "pendiente de decisión (<motivo en 6 palabras>)".
2. En 02-DOCS/wiki/estado.md, sin spec activa y Siguiente paso: afsd build report.
3. Commit de todo lo que haya (código a medias, spec, plan, decisions.md, roadmap y estado, nunca 02-DOCS/build/STOP): "wip(build): ${id} pendiente de decisión". Sin push. Las casillas [x] del plan siguen valiendo al retomar.
4. Comprueba con \`test -e 02-DOCS/build/STOP\` y devuelve parar=true si existe (false si no).`, E_FIN, `${id} · aparcar`)
}

// --- Orquestación -----------------------------------------------------------
phase('Preparar')
const prep = await paso('coder', `Paso PREPARAR. No escribas código ni cambies archivos.
1. Git: comprueba que la rama es afsd/build (git rev-parse --abbrev-ref HEAD). Si hay cambios sin commit (git status --porcelain) y estado.md no tiene una spec activa a medias, ok=false con el motivo. Si la tiene, son su trabajo a medias: sigue. Ignora siempre el archivo 02-DOCS/build/STOP en git status. Si ese archivo existe, ok=false con el motivo "existe 02-DOCS/build/STOP: quítalo con /afsd:resume y vuelve a lanzar".
2. 02-DOCS/specs/_roadmap.md debe decir "Estado: aprobado"; si no, ok=false (hay que ejecutar afsd build plan).
3. Herramientas: comprueba que puedes compilar y ejecutar tests como dice el bloque AFSD de CLAUDE.md. Si nombra herramientas MCP (p. ej. las de Xcode) y las tienes, abre o localiza el proyecto con ellas: mcp=true; si no las nombra o no las tienes, mcp=false y comprueba que existe 01-TOOLS/build/test.sh. Si CLAUDE.md exige un dispositivo de pruebas activo (simulador, emulador o navegador) para los tests, compruébalo como dice; si no lo hay o no vale, ok=false pidiendo al usuario que lo prepare.
4. specs: las que faltan, en el orden del roadmap. De las features "pendiente" o "en curso", las specs sin ✓; excluye las features "aparcada" y "bloqueada"; una feature "pendiente de decisión" solo entra si en 02-DOCS/wiki/decisions.md ya no queda ninguna línea de esa feature (las que empiezan por "D-NN · fecha · <feature>/") terminada en [bloqueante]. Si estado.md tiene una spec activa sin cerrar, ponla la primera. Para cada una: feature (slug), spec ("NN-nombre") y dependeDe (slugs de las features de la columna "Depende de"; [] si es "-"; "todas" = todas las features anteriores).
5. featuresBloqueadas: los slugs de las features que el roadmap ya tiene como "bloqueada", o como "pendiente de decisión" con alguna línea [bloqueante] sin resolver ([] si ninguna).
6. modelos: el contenido exacto de 02-DOCS/modelos.json si existe ("" si no existe). No lo interpretes ni lo corrijas.
7. lowcost: true si existe .claude/afsd-lowcost.json (test -e), false si no.`, E_PREPARAR, 'preparar')

if (!prep || !prep.ok) {
  return { empezado: false, motivo: prep ? prep.motivo : 'falló el agente de preparación', siguiente: 'corrige el motivo y vuelve a lanzar /afsd:build' }
}
lowcost = lowcost || prep.lowcost === true
if (lowcost) {
  for (const [papel, effort] of Object.entries(LOWCOST_EFFORT)) PAPEL[papel].effort = effort
  ESCALERA[MAX_ARREGLOS] = ['coderAlta', 'xhigh'] // sin Opus, el último peldaño es más effort
}
for (const a of aplicarModelos(prep.modelos)) log(`⚠ modelos.json: ${a}`)
if (lowcost) for (const a of limitarModelos()) log(`⚠ modelos.json: ${a}`)
log(`${lowcost ? 'LOWCOST (Sonnet como máximo) · ' : ''}${prep.specs.length} spec(s) por hacer · herramientas MCP: ${prep.mcp ? 'sí' : 'no'} · modelos: ${Object.entries(PAPEL).map(([k, p]) => `${k} ${p.model || 'sesión'}/${p.effort || 'sesión'}`).join(', ')}`)

const hechas = []
const bloqueadas = []
const aparcadas = []
const revisar = []
const featuresBloqueadas = new Set(prep.featuresBloqueadas || [])
let intentadas = 0
let detenido = false

for (const [i, s] of prep.specs.entries()) {
  const id = `${s.feature}/${s.spec}`
  const dependeDeBloqueada = featuresBloqueadas.has(s.feature) || (s.dependeDe || []).some(f => featuresBloqueadas.has(f))
  if (dependeDeBloqueada) {
    bloqueadas.push({ id, motivo: 'depende de una feature bloqueada o pendiente de decisión' })
    featuresBloqueadas.add(s.feature)
    continue
  }
  // "todas" = todas las features anteriores; una spec no empieza si una feature de la que depende tiene specs sin hacer
  const deps = (s.dependeDe || []).includes('todas') ? prep.specs.slice(0, i).map(x => x.feature).filter(f => f !== s.feature) : (s.dependeDe || [])
  const faltan = prep.specs.slice(0, i).filter(x => deps.includes(x.feature) && !hechas.some(h => h.id === `${x.feature}/${x.spec}`))
  if (faltan.length) { log(`${id} espera a ${faltan.map(x => `${x.feature}/${x.spec}`).slice(0, 3).join(', ')}`); continue }
  if (intentadas >= MAX_SPECS) break
  intentadas++

  // La suite completa solo al cerrar la feature (o la tanda); en las demás specs, los tests de su zona
  const ultimaDeFeature = !prep.specs.slice(i + 1).some(x => x.feature === s.feature)
  const completa = ultimaDeFeature || intentadas === MAX_SPECS

  phase(id)
  const r = await construir(s, id, completa)
  if (r.ok) {
    hechas.push({ id, commit: r.commit })
    for (const x of r.revisar || []) revisar.push(x)
    if (r.parar) { detenido = true; break }
  } else if (r.decision) {
    aparcadas.push({ id, motivo: r.motivo })
    featuresBloqueadas.add(s.feature)
    const fin = await aparcar(id, r.motivo)
    if (fin && fin.parar) { detenido = true; break }
    if (PARAR_SI_BLOQUEANTE) break
  } else {
    bloqueadas.push({ id, motivo: r.motivo })
    featuresBloqueadas.add(s.feature)
    const fin = await bloquear(id, r.motivo)
    if (fin && fin.parar) { detenido = true; break }
  }
}

phase('Informe')
const tocadas = new Set(hechas.map(h => h.id).concat(bloqueadas.map(b => b.id), aparcadas.map(a => a.id)))
const sinEmpezar = prep.specs.map(s => `${s.feature}/${s.spec}`).filter(id => !tocadas.has(id))
log(`${hechas.length} hecha(s) · ${bloqueadas.length} bloqueada(s) · ${aparcadas.length} pendiente(s) de decisión · ${sinEmpezar.length} sin empezar${detenido ? ' · parado por STOP' : ''}`)
return {
  hechas,
  bloqueadas,
  aparcadas,
  sinEmpezar,
  revisar,
  detenido,
  siguiente: detenido
    ? 'parado por STOP: /afsd:resume y vuelve a lanzar /afsd:build'
    : aparcadas.length > 0
      ? 'decide lo pendiente (afsd build report): en decisions.md cambia [bloqueante] por [decidido] (puedes corregir el texto) y vuelve a lanzar /afsd:build'
      : sinEmpezar.length > 0
        ? 'vuelve a lanzar /afsd:build para seguir'
        : 'en un chat nuevo: afsd build report',
}
