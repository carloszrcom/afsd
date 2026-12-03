---
name: android-data-layer
description: Conventions for the data layer of this team's Android apps - repository interfaces in domain, Room entities and DAOs, DTOs and mappers, offline-first with Flow, DataStore for preferences, network with Ktor or Retrofit, and Hilt modules. Use when adding persistence, an API, a repository, a Room migration or wiring dependencies with Hilt.
---

# Capa de datos (convenciones)

## Tres modelos, tres sitios
| Tipo | Dónde | Ejemplo |
|---|---|---|
| Modelo de domain | `domain/model` | `data class Tarea(val id: String, val titulo: String, val hecha: Boolean)` |
| Entidad Room | `data/local` | `TareaEntity` con `@Entity` |
| DTO de red | `data/remote` | `TareaDto` con `@Serializable` |
Los mappers son funciones de extensión en `data/` (`TareaEntity.toDomain()`, `Tarea.toEntity()`, `TareaDto.toEntity()`). Domain nunca ve `Entity` ni `Dto`.

## Repositorio
- Interfaz en `domain/repository`, implementación en `data/repository`, enlace con `@Binds` en `di/`.
- Offline-first: la fuente de verdad es Room. Las pantallas observan el `Flow` de la BD; `refrescar()` descarga y escribe en la BD (no devuelve los datos).

```kotlin
interface TareasRepositorio {
    fun observar(): Flow<List<Tarea>>
    suspend fun refrescar()
    suspend fun completar(id: String)
}

class TareasRepositorioImpl @Inject constructor(
    private val dao: TareaDao,
    private val api: TareasApi,
    @IoDispatcher private val io: CoroutineDispatcher,
) : TareasRepositorio {
    override fun observar() = dao.observar().map { lista -> lista.map(TareaEntity::toDomain) }
    override suspend fun refrescar() = withContext(io) { dao.upsertTodas(api.tareas().map(TareaDto::toEntity)) }
    override suspend fun completar(id: String) = dao.marcarHecha(id)
}
```

## Room
- KSP (no kapt). Una `@Database` en `data/local`, con `exportSchema = true` y el directorio de esquemas en git (`room { schemaDirectory("$projectDir/schemas") }`).
- DAOs: lecturas observables devuelven `Flow`; escrituras son `suspend` (`@Upsert`, `@Query("UPDATE …")`).
- Cambiar una entidad **es una migración**: súbele la versión a la BD y escribe la `Migration` (o `AutoMigration`) con su test. Nunca `fallbackToDestructiveMigration()` en una app publicada sin decisión en `decisions.md`.

```kotlin
@Entity(tableName = "tareas")
data class TareaEntity(@PrimaryKey val id: String, val titulo: String, val hecha: Boolean)

@Dao
interface TareaDao {
    @Query("SELECT * FROM tareas ORDER BY titulo") fun observar(): Flow<List<TareaEntity>>
    @Upsert suspend fun upsertTodas(tareas: List<TareaEntity>)
    @Query("UPDATE tareas SET hecha = 1 WHERE id = :id") suspend fun marcarHecha(id: String)
}
```

## Preferencias
DataStore (Preferences, o Proto si hay estructura) envuelto en un repositorio que expone `Flow`. Nada de `SharedPreferences` nuevas.

## Red
- La librería que ya use el proyecto (Ktor o Retrofit) con kotlinx-serialization. URL base y claves fuera del código (`BuildConfig` desde `local.properties`, nunca en git).
- Las excepciones de red se traducen en data a errores de domain (`SinConexion`, `NoEncontrado`).

## Hilt
```kotlin
@Module @InstallIn(SingletonComponent::class)
abstract class RepositoriosModule {
    @Binds abstract fun tareas(impl: TareasRepositorioImpl): TareasRepositorio
}

@Module @InstallIn(SingletonComponent::class)
object BaseDeDatosModule {
    @Provides @Singleton
    fun bd(@ApplicationContext ctx: Context): AppDatabase =
        Room.databaseBuilder(ctx, AppDatabase::class.java, "app.db").build()
    @Provides fun tareaDao(bd: AppDatabase): TareaDao = bd.tareaDao()
}
```
- Casos de uso: clases pequeñas en `domain/usecase` con `operator fun invoke`, solo si añaden lógica; si solo reenvían al repositorio, el ViewModel usa el repositorio.
- Dependencia nueva: `gradle/libs.versions.toml` + `build.gradle.kts` del módulo + línea en `decisions.md`.
