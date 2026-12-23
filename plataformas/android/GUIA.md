# AFSD Android · guía rápida

Arranca siempre con `caa` (Claude Code con AFSD Android) desde la carpeta del proyecto.
Cada paso termina con **Siguiente** y el prompt exacto: pégalo tal cual (en este chat o en uno nuevo).

## 1. App nueva
1. Android Studio → New Project → Empty Activity (Kotlin, Compose). `git init` y primer commit. AFSD **nunca** crea proyectos.
2. Arranca un emulador en Device Manager si vas a querer capturas o tests instrumentados (no hace falta para empezar).
3. `afsd init` → copia `test.sh` y `captura.sh`, ejecuta los tests una vez (si Gradle no admite el JDK, te propone uno) y ofrece el commit (`sí`).
4. Chat nuevo: `afsd arch define` → preset `android-clean` (Hilt, Roborazzi, pagos: responde o acepta las recomendaciones). Commit.
5. Sigue en 3.

## 2. App que ya estaba en desarrollo
`git switch -c afsd-adopt` → `afsd adopt` (mapa barato + línea base de tests) → opcional `afsd arch define` → revisa `02-DOCS/wiki/arquitectura.md` → commit.

## 3. Feature paso a paso
1. `afsd feature <idea>` → preguntas → `apruebo la spec`
2. Chat nuevo: `afsd plan` → `apruebo el plan` → `empieza por T1 y encadena las tareas de código; para si algo falla`
3. Lo visual: míralo en el emulador o en las capturas de Roborazzi que te enseñe.
4. Chat nuevo: `afsd close` → `confirmado, todo correcto` → `haz el commit`

## 4. Feature en automático
`afsd auto <idea>` (o `--plan`) → `apruebo la spec` → los subagentes hacen el resto (plan, revisión y tareas difíciles con Opus; código fácil, verificación y cierre con Sonnet) → pruebas lo visual → `confirmado` → `haz el commit`.

## 5. Cambio pequeño
`afsd quick <cambio>`: hasta ~3 archivos, tests + `check.sh` + commit con confirmación.

## 6. App entera desde el documento de diseño
1. Proyecto creado, documento en `docs/diseno.md`, commit. `afsd init` → `/clear` → `afsd arch define` → commit.
2. `/clear` → `afsd build plan docs/diseno.md` → preguntas → `apruebo el roadmap` → acepta los permisos (`./gradlew`, `adb`, `test.sh`…).
3. `/afsd:build` (prueba: `/afsd:build con maxSpecs 3`). Progreso en `/workflows`. Mac despierto: `caffeinate -dims` en otra terminal.
   Parar al acabar la spec: `/afsd:stop`; seguir: `/afsd:resume` y `/afsd:build`. Decisiones `[bloqueante]` en `decisions.md`: cámbialas a `[decidido]` y relanza.
4. `/clear` → `afsd build report` → prueba lo que diga → ajustes con `afsd quick` o `afsd feature`. Merge de `afsd/build` tú.

## 7. Pasar una app de iOS a Android
1. Android Studio → New Project → Empty Activity (Kotlin, Compose). *Package name*: el *bundle id* de iOS en minúsculas. *Minimum SDK*: en *Help me choose*, el más alto que llegue al 90 % de dispositivos. `git init` y commit.
2. `afsd init` → `/clear` → `afsd arch define` → commit.
3. `/clear` → `afsd port <ruta de la app iOS>`: lee la app de iOS sin tocarla, escribe `docs/port/diseno.md` y `02-DOCS/wiki/port.md` y te hace las preguntas de una vez (librerías fuera de la lista, push, analítica, *pinning*…) → `apruebo el port` → commit.
4. `/clear` → `afsd build plan docs/port/diseno.md` y sigue como en 6. Al final, `docs/port/play-store.md` es la lista de lo que pide Play Console.
5. Mejoras del convertidor: `afsd port`, `afsd close` y `afsd build report` te enseñan las `[propuesta]` de `02-DOCS/wiki/port-mejoras.md`. Las que aceptes, aplícalas en el repo del plugin (`cd ~/Repos/afsd-plugin && claude`): «aplica las mejoras de `<ruta del proyecto>/02-DOCS/wiki/port-mejoras.md`».
6. ¿Otros modelos en este proyecto? `02-DOCS/modelos.json`, p. ej. `{"coder": {"model": "opus"}}` (formato en `afsd-build`).

## Si algo va raro
- `afsd lowcost` → nada pasa de Sonnet en este proyecto (`afsd lowcost off` lo quita). Con una orden: `afsd lowcost auto <idea>`, `afsd lowcost build plan <doc.md>`. Solo un lanzamiento: `/afsd:build lowcost`.
- `afsd ping` → plataforma, versión, hooks y proyecto.
- `01-TOOLS/build/test.sh` sale con 124 → test colgado: ejecuta por clase (`test.sh :app '*NombreTest'`) para encontrarlo.
- «Gradle no admite el JDK» → pon en `JDK=` de `test.sh` uno compatible (`/usr/libexec/java_home -V`, `~/.gradle/jdks`).
- `bash 01-TOOLS/arch/check.sh` → huella y violaciones de arquitectura. `afsd arch sync` → rehace el mapa.
- Estado actual: `02-DOCS/wiki/estado.md`.
