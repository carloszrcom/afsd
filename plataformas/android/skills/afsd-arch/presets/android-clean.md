# Preset: android-clean
App Android con Jetpack Compose, flujo de datos unidireccional (UDF) y capas por paquetes en un módulo `app`.
`<src>` = carpeta del paquete raíz del código (p. ej. `app/src/main/java/com/empresa/app`, o `.../kotlin/...`), la que contiene la `Application` o el `MainActivity`. `<pkg>` = ese paquete con puntos y escapado para regex (p. ej. `com\.empresa\.app`).

## Objetivo (se copia adaptando rutas)
- Capas en paquetes: `<src>/ui` (pantallas Compose y ViewModels por feature, tema), `<src>/domain` (modelos, casos de uso, interfaces de repositorio; Kotlin puro),
  `<src>/data` (Room, red, DataStore, pagos, implementaciones de repositorio, mappers), `<src>/di` (módulos de inyección). Entrada: `MainActivity` y la `Application`.
- UDF: cada ViewModel expone un único `StateFlow<XUiState>` (data class inmutable) y recibe eventos como funciones; la pantalla se parte en `XRoute` (obtiene el ViewModel y recoge con `collectAsStateWithLifecycle()`) y `XScreen(state, onEvento)` sin estado, que es la que llevan las `@Preview` y los tests de interfaz.
- Inyección con Hilt (`@HiltViewModel`, `@Inject constructor`); interfaces de domain enlazadas en `<src>/di`.
- Persistencia con Room solo en data; domain usa sus propios modelos y data los mapea (entidad ↔ modelo). Preferencias con DataStore.
- Corrutinas y Flow; dispatchers inyectados (nada de `Dispatchers.IO` fijo en clases que se prueban); nada de `GlobalScope`, LiveData ni RxJava nuevos.
- Navegación con rutas tipadas (`@Serializable`) en un único grafo en `<src>/ui`.
- Tests: JUnit 4 + `kotlinx-coroutines-test` + Turbine para domain y ViewModels, con *fakes* antes que mocks; Roborazzi para capturas de `XScreen`; tests instrumentados solo para lo que lo exija.
- `minSdk`, `targetSdk` y `compileSdk`: los del proyecto (no los cambia el preset).

## Reglas (se copian adaptando `<src>` y `<pkg>`)
- R1 Domain es Kotlin puro: sin Android, Compose, Room, red ni pagos · check: deny <src>/domain `^import (android\.|androidx\.|com\.google\.android\.|dagger\.|retrofit2\.|io\.ktor\.|com\.revenuecat\.|com\.android\.billingclient\.)`
- R2 Room solo en data y en la inyección · check: only <src>/data,<src>/di `^import androidx\.room`
- R3 La interfaz no conoce la capa de datos · check: deny <src>/ui `^import <pkg>\.data\.`
- R4 Pagos solo en data · check: only <src>/data,<src>/di `^import com\.(revenuecat|android\.billingclient)`
- R5 Sin `GlobalScope` ni `runBlocking` en el código de la app · check: deny <src> `GlobalScope|runBlocking`
- R6 Los ViewModel no reciben `Context` ni importan Compose UI · manual (se puede automatizar con un test de Konsist si el proyecto lo añade)
- R7 Toda dependencia externa nueva tiene su decisión en `decisions.md` · manual

## Preguntas que el preset deja abiertas (haz solo las que apliquen)
1. ¿Hay pagos? Recomendación: RevenueCat si hay suscripciones; si no, quita R4.
2. ¿Inyección? Recomendación: Hilt (estándar de Google, errores en compilación). Koin si el equipo lo prefiere o se piensa en Kotlin Multiplatform: entonces `javax.inject`/`dagger` no aparecen y R1 sigue valiendo.
3. ¿Un módulo o varios? Recomendación: un módulo `app` con paquetes por capa mientras la app sea pequeña. Con varios módulos (`:core:domain`, `:core:data`, `:feature:x`), las dependencias entre módulos ya imponen las capas: adapta las rutas de R1–R5 a las carpetas de cada módulo.
4. ¿Capturas de pantalla en los tests? Recomendación: Roborazzi (corre en la JVM con Robolectric, sin emulador): es lo que permite a AFSD comprobar la interfaz sin una persona. Añadirlo es una decisión (D-NN) y su propia spec temprana.
5. ¿Navegación? Recomendación: la versión de Navigation para Compose que ya traiga el proyecto, con rutas `@Serializable`; en un proyecto nuevo, la recomendada en ese momento por la documentación de Android.
6. ¿Proyecto existente con otra estructura? Mantén sus paquetes: adapta las rutas de las reglas a ellos en lugar de mover código.
