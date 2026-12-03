---
name: android-testing
description: Conventions for tests in this team's Android apps so AFSD can verify every acceptance criterion without a person - JUnit with fakes, runTest and MainDispatcherRule, Turbine for Flow, Compose UI tests, Roborazzi screenshots on the JVM, Room tests, and how to run them cheaply with 01-TOOLS/build/test.sh. Use when writing or fixing any test, when a test hangs, or when a criterion needs a visual check.
---

# Tests (convenciones)

Ejecutar: `01-TOOLS/build/test.sh :app '<patrón>'` en cada tarea; suite completa al cerrar (ver bloque AFSD de `CLAUDE.md`). Un criterio sin test que fallaría si se rompe no está comprobado.

## Qué se prueba y dónde
| Qué | Tipo | Carpeta | Emulador |
|---|---|---|---|
| Domain (lógica, reglas del juego) | JUnit puro | `src/test` | no |
| ViewModels | JUnit + `runTest` + Turbine | `src/test` | no |
| Pantallas (`XScreen`) | Compose UI test con Robolectric, o Roborazzi | `src/test` | no |
| Room (DAOs, migraciones) | instrumentado | `src/androidTest` | sí |
Por defecto, todo en `src/test` (rápido, sin emulador). Instrumentados solo cuando hace falta Android de verdad.

## Fakes antes que mocks
Un fake en memoria por interfaz de repositorio (`src/test/.../fake/FakeTareasRepositorio.kt`), con `MutableStateFlow` dentro y métodos para forzar errores. Mocks (MockK) solo para verificar una interacción concreta que un fake no deja ver.

## Corrutinas sin cuelgues
```kotlin
class MainDispatcherRule(val dispatcher: TestDispatcher = UnconfinedTestDispatcher()) : TestWatcher() {
    override fun starting(description: Description) = Dispatchers.setMain(dispatcher)
    override fun finished(description: Description) = Dispatchers.resetMain()
}

class TareasViewModelTest {
    @get:Rule val mainRule = MainDispatcherRule()
    private val repo = FakeTareasRepositorio()

    @Test fun completar_marcaLaTareaComoHecha() = runTest {
        repo.emitir(listOf(Tarea("1", "Pan", hecha = false)))
        val vm = TareasViewModel(ObservarTareas(repo), CompletarTarea(repo))
        vm.uiState.test {                                   // Turbine: se suscribe ANTES de provocar el evento
            var estado = awaitItem()
            if (estado.cargando) estado = awaitItem()       // el valor inicial de stateIn puede llegar o no
            assertFalse(estado.tareas.single().hecha)
            vm.onCompletar("1")
            assertTrue(awaitItem().tareas.single().hecha)
            cancelAndIgnoreRemainingEvents()
        }
    }
}
```
- Siempre `runTest` (tiene límite de tiempo; se puede fijar `runTest(timeout = 30.seconds)`); nunca `runBlocking`, `Thread.sleep` ni `delay` real para esperar.
- Pasa el `testScheduler` a los dispatchers inyectados (`StandardTestDispatcher(testScheduler)`) para controlar el tiempo con `advanceTimeBy`/`advanceUntilIdle`; `advanceUntilIdle()` no termina si hay un bucle infinito con `delay`: ahí usa `advanceTimeBy`.
- Flows: Turbine (`test { awaitItem() }` falla si el evento no llega) o `first()`; nunca `collect` sin `take`/`first` o sin cancelar.
- Si `test.sh` corta por tiempo (salida 124): ejecuta por clase para aislar el colgado y corrige con lo anterior.

## Pantallas sin emulador
Requisito en `app/build.gradle.kts`: `testOptions { unitTests { isIncludeAndroidResources = true } }` y Robolectric en `testImplementation`.
```kotlin
@RunWith(AndroidJUnit4::class)
class TareasScreenTest {
    @get:Rule val compose = createComposeRule()

    @Test fun pulsarFila_abreLaTarea() {
        var abierta: String? = null
        compose.setContent { AppTheme { TareasScreen(estadoCon("1", "Pan"), onCompletar = {}, onAbrir = { abierta = it }) } }
        compose.onNodeWithText("Pan").performClick()
        assertEquals("1", abierta)
    }
}
```

## Capturas con Roborazzi (criterios visuales)
Si el proyecto lo tiene (plugin `io.github.takahirom.roborazzi` y `roborazzi`, `roborazzi-compose`, `roborazzi-junit-rule` en `testImplementation`), cada pantalla clave tiene su test de captura sobre `XScreen` con estados fijos (vacío, con datos, error):
```kotlin
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class TareasScreenCapturaTest {
    @get:Rule val compose = createComposeRule()
    @Test fun conDatos() {
        compose.setContent { AppTheme { TareasScreen(estadoCon("1", "Pan"), {}, {}) } }
        compose.onRoot().captureRoboImage()
    }
}
```
`01-TOOLS/build/test.sh --shots :app '*Captura*'` graba los PNG en `build/outputs/roborazzi/` y los lista: léelos con Read para juzgar el criterio. Lo que solo una persona puede juzgar (gusto, sensación) queda `[~]`.

## Room
Test instrumentado con `Room.inMemoryDatabaseBuilder(...)` para los DAOs y `MigrationTestHelper` para cada migración (necesitan el emulador: `test.sh --ui`).

## Nombres
`<accion>_<resultadoEsperado>` en minúsculas con guion bajo (`completar_marcaLaTareaComoHecha`); un comportamiento por test; los criterios de la spec citados en un comentario (`// C2`) cuando no sea obvio.
