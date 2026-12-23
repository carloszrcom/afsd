---
name: afsd-port
description: Use when the user says "afsd port <path to the source app>" in an AFSD project, to rebuild an app that already exists on another platform. Reads the source app (read-only), writes a platform-neutral design document with the port rules, asks the open questions at once, then hands over to "afsd build plan".
---

# afsd-port

Rehace en esta plataforma una app que ya existe en otra (el **origen**). El origen es la referencia de **comportamiento**, no de código: no se traduce línea a línea, ni se copian su arquitectura, sus errores o sus malas prácticas. Lo que sale es una app profesional de esta plataforma que hace lo mismo.
Esta skill **no escribe código de la app**: deja el documento de diseño, las reglas del port y las respuestas del usuario; después construye `afsd build plan` + `/afsd:build` (o `afsd feature` una a una).
**El origen es de solo lectura**: no edites, muevas, compiles ni hagas commits ahí.

## 0. Requisitos
- Lee `plataforma.md` de la raíz del plugin (dos carpetas por encima del *Base directory* de esta skill). Si no tiene sección **Port**, di que esta plataforma aún no admite `afsd port` y para.
- Si falta `02-DOCS/`, o las **Reglas** de `arquitectura.md` están pendientes, di que antes van, en orden y en chats nuevos: crear el proyecto en su IDE como dice la sección **Port** (versión mínima incluida), `afsd init` y `afsd arch define`. Para.
- Ruta del origen: la del mensaje. Si falta o no existe, pídela y para.
- Identifica la plataforma del origen y busca en la carpeta de esta skill `origen-<plataforma>.md` (la sección **Port** dice cuáles hay). Si no hay, dilo y para. Ese archivo dice **qué buscar** en el origen y **a qué equivale** aquí; léelo entero.
- Si ya existe `02-DOCS/wiki/port.md`, el port está hecho: di qué contiene y pregunta si se rehace (se sobrescribe) o se sigue con `afsd build plan`.

## 1. Inventario barato
Sin leer el código entero: con búsquedas y listados (como dice `origen-<plataforma>.md`), cuenta archivos y líneas de código, y localiza pantallas, modelos y persistencia, red, servicios del sistema, SDKs de terceros, textos e idiomas, recursos gráficos, configuración y entornos, y tests.
Con más de ~40 archivos de código o ~5.000 líneas, y si tienes la herramienta de subagentes, reparte la lectura en agentes `afsd-port-reader` (agente del plugin, `afsd:afsd-port-reader`) por bloques: pantallas, datos y red, servicios y SDKs, recursos y textos. Pásale a cada uno la ruta del origen, su bloque, sus `§` y la ruta de `origen-<plataforma>.md`. Lanza los bloques en paralelo. Papel `portReader` de `02-DOCS/modelos.json` si existe, y modo lowcost, como dice `afsd-plan`.
Devuelven sus secciones, defectos, dudas y mejoras del port. Juntar, decidir §11 y §12 y preparar las preguntas lo haces tú. Sin subagentes, o con un origen pequeño, lee aquí.

## 2. Documento de diseño
Escribe `docs/port/diseno.md` (ruta relativa a la raíz del proyecto, no a `02-DOCS`), neutral de plataforma, con estas secciones numeradas para que `afsd build plan` las cite con `§`:
```
# <App>: diseño funcional (port desde <plataforma origen>)
Origen: <ruta> · commit o fecha del origen: <git rev-parse --short HEAD o fecha> · <N> archivos, <L> líneas
§1 Concepto: qué es, para quién, funciones principales.
§2 Pantallas y navegación: una entrada por pantalla: propósito, contenido, acciones, estados (cargando, vacío, error, sin conexión), a dónde navega. Mapa de navegación (pestañas, pilas, modales). Origen: <archivos>.
§3 Datos: entidades con campos, tipos, relaciones y restricciones; qué se guarda en local y cómo (base de datos, preferencias, almacén seguro, archivos). Origen.
§4 Red: entornos y URL base, autenticación (flujo, tokens, renovación), endpoints (método, ruta, petición, respuesta, errores), paginación, caché. Origen.
§5 Reglas de negocio: validaciones, cálculos, valores exactos, límites, textos de error. Origen.
§6 Servicios del sistema: notificaciones (locales y push), ubicación, cámara y fotos, biometría, tareas en segundo plano, enlaces profundos, compartir, widgets, compras, analítica, errores. Origen.
§7 Textos e idiomas: idiomas, número de textos, plurales, formatos de fecha y número. Origen.
§8 Recursos: colores (claro/oscuro), tipografías, imágenes, iconos, icono de la app, animaciones. Origen.
§9 Seguridad y privacidad: datos personales que maneja, dónde se guardan, permisos que pide y por qué, secretos encontrados en el código (solo la ruta, nunca el valor).
§10 SDKs y dependencias del origen: cada una con su uso y su equivalente propuesto (de `origen-<plataforma>.md`), marcando las que exigen pregunta.
§11 No portable o distinto: lo que no tiene equivalente directo o se hace distinto en esta plataforma, con la propuesta.
§12 Defectos del origen que NO se copian: errores, cuelgues, prácticas inseguras o lentas, deuda. Cada uno con cómo se hace bien aquí.
§13 Features sugeridas en orden: primero la base (tema y recursos, textos, red, base de datos, seguridad, navegación), luego las funciones del usuario por dependencia, al final publicación.
```
Cada sección con su línea `Origen: <archivo>[:líneas]`: los agentes del build leerán ahí el comportamiento exacto. Sin código copiado del origen. Si pasa de ~400 líneas, mueve el detalle de §2–§4 a `docs/port/<seccion>.md` y deja en `diseno.md` el resumen y el enlace.

## 3. Reglas del port
Escribe `02-DOCS/wiki/port.md` (máx. 60 líneas): origen y su ruta, las decisiones de la sección **Port** de `plataforma.md` ya adaptadas a esta app (versión mínima, librerías permitidas, interfaz, seguridad, rendimiento, tienda) y las zonas de dificultad siempre `alta` (de la sección **Port**) y la tabla de equivalencias que aplica a esta app (solo las filas que usa, de `origen-<plataforma>.md`).
Añade al bloque `## AFSD` de `CLAUDE.md`, antes de la línea de Decisiones, la línea **Port** de la sección **Port** de `plataforma.md` con las rutas reales.
En `index.md`, una línea a `port.md` y a `docs/port/diseno.md`.

## 4. Preguntas (máximo 10, de una vez)
Solo lo que el origen no resuelve y cambia el resultado, cada una con tu recomendación y su porqué. Empieza por las obligatorias de la sección **Port** de `plataforma.md` que apliquen, y después:
- cada SDK o librería que no esté en la lista de permitidas (por qué hace falta, alternativa sin librería y su coste);
- lo de §11 que no tenga una única respuesta razonable;
- cada defecto de §12 que cambie lo que ve el usuario (corregir un error de cálculo, por ejemplo).
Con las respuestas: actualiza `diseno.md` y `port.md` y añade a `decisions.md` una línea `D-NN` por decisión, terminada en `[decidido]` (los agentes del build las tratan como órdenes). Después no habrá más preguntas: lo que quede abierto lo decidirá el build y lo marcará `[revisar]`, o `[bloqueante]` si cambia el comportamiento.

## 4b. Mejoras del convertidor
Lo que el plugin podría haber hecho mejor en este port va a `02-DOCS/wiki/port-mejoras.md`; las decisiones solo de esta app van a `decisions.md`, no aquí.
Cuenta como mejora: una equivalencia o una búsqueda que faltaba en `origen-<plataforma>.md`, una pregunta obligatoria que faltaba, una regla de seguridad o de rendimiento que no estaba, o un paso de esta skill que confundió o gastó de más.
Créalo si falta con la cabecera de abajo; solo se añade:
```
# Mejoras propuestas para afsd port
Son para el plugin, no para esta app. Estados: [propuesta] → [aceptada] o [descartada] (lo decide el usuario) → [aplicada <versión>] (en el repo del plugin).
- <fecha> · <fase: port, spec, plan, código, revisión o cierre> · <qué faltó o falló> · <mejora y dónde: afsd-port, origen-<plataforma>.md o sección Port> · <ejemplo de esta app> [propuesta]
```
Antes de la aprobación, enseña las `[propuesta]` (las tuyas y las de los `afsd-port-reader`) y pregunta cuáles acepta; márcalas `[aceptada]` o `[descartada]`. **Nunca cambies el plugin desde aquí**: se aplican en su repo.

## 5. Aprobación
Resumen de máx. 10 líneas (tamaño del origen, nº de pantallas y de features sugeridas, decisiones, librerías añadidas, lo que no se porta) y espera `apruebo el port`.
Al aprobar: `estado.md` con Fase: ninguna y Siguiente paso: `afsd build plan docs/port/diseno.md`. Si hay `[aceptada]` en `port-mejoras.md`, recuerda en una línea que se aplican en el repo del plugin con «aplica las mejoras de `<ruta absoluta de port-mejoras.md>`». Si hay git y el árbol estaba limpio al empezar, ofrece el commit solo de `docs/port/`, `02-DOCS/` y `CLAUDE.md`: `docs(port): diseño y reglas del port desde <plataforma origen>`. Sin push.

## Al terminar
Aplica la regla de cambio de chat de `CLAUDE.md`. **Si propones un chat nuevo, antes escribe la nota de sesión** (`02-DOCS/sessions/`, formato en `CLAUDE.md`) y actualiza `estado.md`; si sigues en este chat, no la escribas.
Termina con **Siguiente** y el prompt exacto.
Aquí: antes de aprobar, **en este chat**: `apruebo el port` (o qué cambiar). Después de aprobar, **en un chat nuevo**: `afsd build plan docs/port/diseno.md` (o, para ir feature a feature, `afsd feature <primera feature de §13>`).
