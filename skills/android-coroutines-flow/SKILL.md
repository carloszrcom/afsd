---
name: android-coroutines-flow
description: Conventions for Kotlin coroutines and Flow in this team's Android apps - scopes, injected dispatchers, StateFlow vs SharedFlow, stateIn, cancellation, error handling and no GlobalScope/runBlocking. Use when writing any asynchronous Kotlin code, repositories that expose Flow, ViewModels that collect, or when migrating callbacks, LiveData or RxJava.
---

# Corrutinas y Flow (convenciones)

## Ámbitos
- ViewModel: `viewModelScope`. Pantalla: `LaunchedEffect`/`rememberCoroutineScope`. Trabajo que sobrevive a la pantalla: WorkManager o un `CoroutineScope` de aplicación inyectado (`@ApplicationScope`), nunca `GlobalScope`.
- `runBlocking` no existe en el código de la app (regla R5 de arquitectura). En tests se usa `runTest`.
- Funciones `suspend` **seguras para el hilo principal**: quien hace trabajo bloqueante cambia él mismo de dispatcher con `withContext(io)`. El llamante nunca envuelve.

## Dispatchers inyectados
Nunca `Dispatchers.IO` escrito a fuego en una clase que se prueba: se inyecta para poder usar un `TestDispatcher`.

```kotlin
@Qualifier @Retention(AnnotationRetention.BINARY) annotation class IoDispatcher

@Module @InstallIn(SingletonComponent::class)
object DispatchersModule {
    @Provides @IoDispatcher fun io(): CoroutineDispatcher = Dispatchers.IO
}

class ArchivoRepositorio @Inject constructor(@IoDispatcher private val io: CoroutineDispatcher) {
    suspend fun leer(ruta: String): String = withContext(io) { File(ruta).readText() }
}
```

## Flow
- Datos que cambian (BD, preferencias): el repositorio expone `Flow<T>` frío (Room y DataStore ya lo dan).
- Estado de pantalla: `StateFlow` con `stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), inicial)`.
- `MutableStateFlow` privado y expuesto como `StateFlow` (`asStateFlow()`); se actualiza con `update { it.copy(…) }`, nunca leyendo y escribiendo `value` en dos pasos.
- `SharedFlow` solo para eventos de verdad sin estado (pocas veces: ver efectos de una vez en `android-compose-ui`).
- Combinar: `combine`, `flatMapLatest` (búsquedas que cancelan la anterior), `distinctUntilChanged`, `debounce` para texto.
- Nada de `collect` dentro de `collect`. Nada de `LiveData` ni RxJava nuevos.

## Cancelación y errores
- No captures `CancellationException`: `runCatching` la captura, así que en código `suspend` usa `try/catch` por tipos concretos, o vuelve a lanzarla.
- Errores esperables (sin red, no encontrado) como resultado tipado en domain (`sealed interface ResultadoX`) o excepción de domain; los mappers de data traducen las excepciones de librerías.
- Bucles largos: comprueba `ensureActive()`; los `delay` ya cooperan con la cancelación.
- `supervisorScope` cuando un hijo que falla no debe cancelar a sus hermanos (cargar varias secciones independientes).

```kotlin
suspend fun sincronizar() {
    try {
        api.descargar().forEach { dao.upsert(it.toEntity()) }
    } catch (e: IOException) {
        throw SinConexion(e)          // de domain
    }                                  // CancellationException no se captura: sigue su camino
}
```

## Callbacks antiguos
`callbackFlow` con `awaitClose { quitarListener() }` para fuentes continuas; `suspendCancellableCoroutine` con `invokeOnCancellation` para una sola respuesta.

## Tests
Ver `android-testing`: `runTest`, `MainDispatcherRule`, Turbine, y nunca esperas sin límite.
