---
name: android-compose-ui
description: Conventions for Jetpack Compose screens in this team's Android apps - unidirectional data flow with one StateFlow<UiState> per ViewModel, Route/Screen split, previews, navigation with type-safe routes, side effects, images with Coil and testTag for tests. Use when creating or changing a Compose screen, ViewModel, navigation graph or UI state.
---

# Pantallas Compose (convenciones)

Solo fija **nuestras decisiones**; el resto, Compose estándar. Arquitectura y reglas: `02-DOCS/wiki/arquitectura.md`.

## Estado y ViewModel (UDF)
- Un `StateFlow<XUiState>` por ViewModel; `XUiState` es una `data class` inmutable con valores por defecto. Nada de varios flows sueltos para la misma pantalla.
- Los eventos de la interfaz son funciones del ViewModel (`onGuardar()`, `onTextoCambiado(t)`), no un `Channel` de eventos genérico.
- Efectos de una sola vez (navegar tras guardar, un snackbar): un campo en el estado (`guardado = true`) que la pantalla consume y el ViewModel limpia (`onNavegacionHecha()`).
- El ViewModel no recibe `Context`, ni `NavController`, ni tipos de Compose UI. Textos visibles: recursos (`R.string`) resueltos en la pantalla.

```kotlin
data class TareasUiState(
    val cargando: Boolean = true,
    val tareas: List<Tarea> = emptyList(),
    val error: String? = null,
)

@HiltViewModel
class TareasViewModel @Inject constructor(
    private val observarTareas: ObservarTareas,
    private val completarTarea: CompletarTarea,
) : ViewModel() {
    private val error = MutableStateFlow<String?>(null)

    val uiState: StateFlow<TareasUiState> = combine(observarTareas(), error) { tareas, err ->
        TareasUiState(cargando = false, tareas = tareas, error = err)
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), TareasUiState())

    fun onCompletar(id: String) {
        viewModelScope.launch {
            runCatching { completarTarea(id) }.onFailure { error.value = it.message }
        }
    }
}
```

## Route y Screen
- `XRoute`: obtiene el ViewModel (`hiltViewModel()`), recoge el estado con `collectAsStateWithLifecycle()` y conecta la navegación.
- `XScreen(state, on…)`: **sin estado ni ViewModel**; es la que llevan las `@Preview`, los tests de interfaz y las capturas de Roborazzi.
- El `Modifier` es el primer parámetro opcional de todo composable reutilizable.

```kotlin
@Composable
fun TareasRoute(onAbrirTarea: (String) -> Unit, viewModel: TareasViewModel = hiltViewModel()) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    TareasScreen(state = state, onCompletar = viewModel::onCompletar, onAbrir = onAbrirTarea)
}

@Composable
fun TareasScreen(state: TareasUiState, onCompletar: (String) -> Unit, onAbrir: (String) -> Unit, modifier: Modifier = Modifier) {
    when {
        state.cargando -> CircularProgressIndicator(modifier.testTag("cargando"))
        else -> LazyColumn(modifier.testTag("lista_tareas")) {
            items(state.tareas, key = { it.id }) { tarea ->
                TareaFila(tarea, onCompletar = { onCompletar(tarea.id) }, modifier = Modifier.clickable { onAbrir(tarea.id) })
            }
        }
    }
}

@Preview(showBackground = true)
@Composable
private fun TareasScreenPreview() = AppTheme {
    TareasScreen(TareasUiState(cargando = false, tareas = listOf(Tarea("1", "Comprar pan", false))), {}, {})
}
```

## Navegación
- Rutas tipadas con `@Serializable` (plugin de kotlinx-serialization) en un archivo `ui/navigation/Rutas.kt`; un único grafo en `ui/navigation/`.
- Solo IDs en las rutas (nunca objetos enteros); el destino carga sus datos por el ID.
- La navegación se pasa a las pantallas como lambdas (`onAbrirTarea: (String) -> Unit`); solo el grafo conoce el `NavController`.

```kotlin
@Serializable data object TareasRuta
@Serializable data class DetalleRuta(val id: String)

NavHost(navController, startDestination = TareasRuta) {
    composable<TareasRuta> { TareasRoute(onAbrirTarea = { navController.navigate(DetalleRuta(it)) }) }
    composable<DetalleRuta> { entry -> DetalleRoute(id = entry.toRoute<DetalleRuta>().id, onVolver = navController::navigateUp) }
}
```
(En un `@HiltViewModel` el ID también llega por `SavedStateHandle.toRoute<DetalleRuta>()`.)

## Detalles que evitan fallos
- Listas: `key = { it.id }` siempre; nada de índices como clave.
- `remember`/`rememberSaveable` solo para estado puramente visual (scroll, campo abierto); el estado de negocio vive en el ViewModel.
- `LaunchedEffect(clave)` con claves reales; nunca `LaunchedEffect(Unit)` para algo que depende del estado.
- Imágenes remotas con Coil (`AsyncImage(model = url, contentDescription = …)`); nada de cachés propias.
- Accesibilidad y tests: `contentDescription` en iconos con acción y `Modifier.testTag("…")` en lo que un test o `captura.sh --ui` tenga que encontrar. Para que el tag se vea como `resource-id` en el emulador, en la raíz: `Modifier.semantics { testTagsAsResourceId = true }`.
- Tema: colores y tipografía de `MaterialTheme`; nada de colores ni tamaños sueltos en las pantallas.
