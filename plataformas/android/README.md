# AFSD Android — Feature-Spec Development para Android

Plugin de **Claude Code** para hacer apps Android con **Kotlin + Jetpack Compose** (Gradle, Android Studio) con el método AFSD:
features divididas en specs pequeñas, cada una pasa por **spec → plan → implementación → cierre**, y la memoria del proyecto vive en `02-DOCS`
para que un chat nuevo no gaste tokens en volver a investigar.
Autor: Carlos. Estado: versión 0.2.0 (núcleo de AFSD 0.19.0), en pruebas.

Es el mismo método que AFSD para iOS y web: el núcleo vive una sola vez en `core/` del monorepo `afsd-plugin` (ver el `README.md` de la raíz). Lo propio de Android está en esta carpeta (`plataformas/android/`):

| Archivo | Qué es |
|---|---|
| `plataforma.md` | El adaptador: comandos de Gradle, emulador, líneas del bloque AFSD de `CLAUDE.md`, comprobaciones, mapa, pagos y permisos |
| `plantillas/test.sh` | Tests con salida corta: lee los XML de JUnit y escribe «Tests: N ejecutados, F fallidos» y los fallos. Corta a los 15 min si un test se cuelga. Elige el JDK sola (el de Android Studio) y explica si Gradle no lo admite |
| `plantillas/captura.sh` | Captura del emulador (PNG) y árbol de la interfaz resumido (texto, id, coordenadas), en vez del XML de `uiautomator` |
| `skills/afsd-arch/presets/android-clean.md` | Preset de arquitectura: UDF con `StateFlow<UiState>`, Route/Screen, Hilt, Room solo en data y reglas comprobables con `check.sh` |
| `skills/afsd-port/origen-ios.md` | Port desde iOS: qué buscar en la app de iOS y a qué equivale en Android (la sección **Port** de `plataforma.md` fija versión mínima, librerías permitidas, interfaz, seguridad, rendimiento, Google Play y las zonas que siempre son de dificultad `alta`) |
| `skills/android-*` | Convenciones del equipo: `android-compose-ui`, `android-coroutines-flow`, `android-data-layer`, `android-testing` |

## Cómo se usa
En `~/.zshrc`:
```
caa() { bash ~/Repos/afsd-plugin/tools/build.sh -q android && claude --plugin-dir ~/Repos/afsd-plugin/dist/android "$@"; }
```
Abre `caa` desde la carpeta del proyecto Android. Los plugins de todas las plataformas se llaman `afsd` (mismos comandos: `afsd init`, `/afsd:build`…): **no cargues los dos a la vez** (`cxa` Apple, `caa` Android, `cwa` web).
Opcional: el plugin de Claude Code para JetBrains funciona en Android Studio (diffs en el editor y diagnósticos); no hace falta para AFSD, que trabaja con Gradle y `adb` desde la terminal.

**Requisitos.** Android Studio instalado (su JDK y su SDK; `test.sh` los encuentra solos), un proyecto creado con Android Studio y, para tests instrumentados y capturas, un emulador arrancado. `python3` del Mac.

## Flujo
Igual que en Apple. Nuevo: crea el proyecto en Android Studio (Empty Activity, Kotlin, Compose), primer commit → `afsd init` → `afsd arch define`. Existente: `afsd adopt`.
Por cada feature: `afsd feature <idea>` → aprobar spec → `afsd plan` → aprobar plan → implementar → `afsd close`. Atajos: `afsd auto <idea>`, `afsd quick <cambio>`. Solo con Sonnet: `afsd lowcost [<orden>|off]` o `/afsd:build lowcost`.
App de iOS a Android: `afsd port <ruta de la app iOS>` → preguntas → `apruebo el port` → `afsd build plan docs/port/diseno.md` (GUIA, paso 7).
App entera desde el documento de diseño: `afsd build plan docs/diseno.md` → `apruebo el roadmap` → `/afsd:build` (prueba corta: `/afsd:build con maxSpecs 3`). Guía paso a paso: `GUIA.md`.

## Cómo verifica sin Xcode
| Para | Usa | Emulador |
|---|---|---|
| Tests de una tarea | `01-TOOLS/build/test.sh :app '<patrón>'` | no |
| Suite completa | `01-TOOLS/build/test.sh` (y `--ui` si hay instrumentados) | solo `--ui` |
| Previews | Roborazzi: `test.sh --shots` graba PNG de las pantallas en la JVM y el agente los lee | no |
| Probar la app | `installDebug` + `captura.sh` / `captura.sh --ui` + `adb shell input` | sí |
| Arquitectura | `bash 01-TOOLS/arch/check.sh` (reglas `deny`/`only` sobre los `import` de Kotlin; huella con módulos y dependencias de Gradle) | no |
Roborazzi no viene en la plantilla de Android Studio: el preset pregunta si se añade (recomendado: es lo que deja comprobar la interfaz sin una persona).

## Modelos (plan Pro)
Cada fase la hace un agente con su modelo y effort: Opus para la spec, el plan, la revisión, las tareas de dificultad alta y el último arreglo; Sonnet para el código fácil, verificar y cerrar. Se cambia en `PAPEL`, al principio de `workflows/afsd-build.js` (para todos los proyectos), o por proyecto en `02-DOCS/modelos.json` (ver `afsd-build`). En los ports, `afsd-port-reader` (Sonnet · high) lee la app de iOS; `afsd plan`, `close`, `quick` y `auto` usan los mismos agentes (`agents/afsd-*.md`).

## Núcleo
El núcleo está en `core/` del monorepo y se edita solo allí; `tools/build.sh` monta `dist/android`. Ver el `README.md` de la raíz.

## Estructura que crea en cada proyecto
```
CLAUDE.md                   bloque "AFSD" con las líneas de Android (Gradle, emulador, tests sin cuelgues, dependencias)
01-TOOLS/build/test.sh      tests con salida corta
01-TOOLS/build/captura.sh   captura y árbol de la interfaz del emulador
01-TOOLS/arch/check.sh      huella del proyecto + reglas de arquitectura
02-DOCS/wiki/  estado.md  arquitectura.md  index.md  decisions.md  lessons.md
02-DOCS/specs/ sessions/ archive/ build/
```

## Qué se ha probado (0.1.0)
- `test.sh` con un proyecto real de Android Studio (copia de `AhhhAndroid`, Gradle 8.10.2): tests que pasan, test que falla (sale el mensaje del assert), filtro por clase, filtro sin coincidencias (0 tests, no cuenta), tarea al día (avisa de que son los resultados anteriores), error de compilación (sale la línea `e:` de Kotlin), test colgado (corta y para el daemon, sin procesos sueltos) y JDK no admitido (Gradle 8.10 con el JBR 25 de Android Studio: lo explica; con `JDK=` a un JDK 21, OK).
- `check.sh` con Kotlin: las reglas R1–R5 de `android-clean` detectan sus violaciones; la huella cambia con módulos y dependencias, no con versiones.
- Hook de edición: pregunta con `.kt` fuera de implementación y deniega en modo build; no salta con `.swift`.
- Workflow con agentes simulados: modelos por fase (Opus/Sonnet; el último arreglo con Opus).
- `captura.sh --ui`: el resumen del árbol, con un volcado de ejemplo.

**Sin probar en real:** `afsd port` (0.2.0), `afsd init`/`adopt` en un proyecto Android, `afsd build` entero, `test.sh --ui` y `--shots` (Roborazzi), `captura.sh` con un emulador, y los agentes del workflow con Sonnet.

## Pendiente
- Probar lo anterior en un proyecto nuevo de Android Studio.
- Skill o spec de arranque para añadir Roborazzi y Hilt a la plantilla vacía de Android Studio.
- Preset multimódulo (`:core:domain`, `:core:data`, `:feature:*`).
