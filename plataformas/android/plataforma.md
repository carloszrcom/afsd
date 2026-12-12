# Plataforma: Android (Kotlin · Jetpack Compose · Gradle · Android Studio)
Adaptador de plataforma de AFSD. Las skills del núcleo son iguales en todos los plugins de AFSD; lo propio de cada plataforma vive solo aquí.
Lo leen `afsd init`/`afsd adopt` (una vez por proyecto), `afsd arch` y `afsd build plan`. En el día a día no se lee: lo necesario queda copiado en el bloque AFSD de `CLAUDE.md`.

- Extensiones de código: .kt
- IDE: Android Studio
- Dispositivo de pruebas: el emulador que esté arrancado (`adb devices`); solo lo necesitan los tests instrumentados, las capturas y probar la app a mano
- Preset de arquitectura: android-clean

## Proyecto
Debe existir ya un proyecto creado en Android Studio: `settings.gradle.kts` (o `settings.gradle`) y `gradlew` en la raíz.
Si no existe: «Crea primero el proyecto en Android Studio (plantilla Empty Activity, Kotlin, Compose) y vuelve a lanzar `afsd <init|adopt>`». **Nunca crees el proyecto ni cambies su configuración** (`applicationId`, `minSdk`, `targetSdk`, `compileSdk`, firma, lista de módulos) desde `init` o `adopt`.

## test.sh
Copia desde la carpeta `plantillas/` de la raíz del plugin, sin reescribirlos: `test.sh` → `01-TOOLS/build/test.sh` y `captura.sh` → `01-TOOLS/build/captura.sh` (`chmod +x` a los dos y, si hay git, `git update-index --chmod=+x`).
- Variante: `VARIANTE="Debug"` salvo que el proyecto tenga *flavors* (mira `productFlavors` en `app/build.gradle.kts`); entonces pon la variante completa (p. ej. `DevDebug`) y dilo.
- JDK: déjalo automático. Si la primera ejecución dice que Gradle no admite el JDK, enseña los candidatos (`/usr/libexec/java_home -V` y `ls -d ~/.gradle/jdks/*/*/Contents/Home`), recomienda el más nuevo que admita su versión de Gradle (Gradle 8.x: JDK 17 o 21) y escríbelo en `JDK=` solo con su sí.
- Ejecuta `01-TOOLS/build/test.sh` una vez: es la línea base de tests.
Línea **Comandos** de Actual en `arquitectura.md`: `Comandos: tests con 01-TOOLS/build/test.sh (--ui instrumentados, --shots capturas, --build compilar) · capturas con 01-TOOLS/build/captura.sh · arquitectura con bash 01-TOOLS/arch/check.sh · emulador: el arrancado`.

## Comprobaciones
Una sola vez; si fallan, para y dilo con el arreglo, sin seguir:
- **Gradle funciona desde la terminal.** La primera ejecución de `test.sh` termina con «Tests: N ejecutados…». Si falla por el JDK, resuélvelo como dice **test.sh**; si falla por otra cosa (SDK sin instalar, `local.properties` sin `sdk.dir`), enseña las líneas de error y el arreglo.
- **Hay tests unitarios.** Al menos 1 test ejecutado (la plantilla trae `ExampleUnitTest`). Si sale 0, avisa: sin tests unitarios AFSD no puede verificar nada.
- **Emulador (solo aviso, no bloquea).** `adb devices`: si no hay emulador arrancado, avisa de que los tests instrumentados y las capturas lo necesitarán. Si lo hay, compara su API (`adb shell getprop ro.build.version.sdk`) con el `minSdk` de `app/build.gradle.kts`: si es menor, avisa («el emulador es API X y la app pide minSdk Y; arranca otro en Device Manager»).

## gitignore
`.gradle/`, `build/`, `local.properties`, `.kotlin/`, `.DS_Store`, `captures/`

## Bloque CLAUDE.md
Líneas propias de la plataforma para el bloque `## AFSD` (`afsd-init` paso 5 dice dónde van):
```
- Compilar y tests: Gradle por terminal, siempre con `01-TOOLS/build/test.sh` (filtra la salida para gastar pocos tokens; `./gradlew` directo solo para lo que el script no cubra, y con `-q --console=plain`). Tests de una tarea: `01-TOOLS/build/test.sh :<módulo> '<patrón de clase o de test>'`, no todos; suite completa: `01-TOOLS/build/test.sh` (unitarios) y, si el proyecto tiene tests instrumentados, `01-TOOLS/build/test.sh --ui`; solo compilar: `--build`. Cuenta los tests en su línea «Tests: N ejecutados, F fallidos»: 0 ejecutados nunca vale como prueba.
- Previews y capturas: si el proyecto tiene Roborazzi, `01-TOOLS/build/test.sh --shots :<módulo> '<patrón>'` y lee los PNG que lista (no necesita emulador). Si no, la app en el emulador: `./gradlew -q :app:installDebug`, `adb shell monkey -p <applicationId> 1`, `01-TOOLS/build/captura.sh` (PNG) y `captura.sh --ui` (árbol resumido con coordenadas); toques con `adb shell input tap <x> <y>`. Emulador: el que esté arrancado (`adb devices`); no arranques otro ni lo cambies; si hace falta y no hay, avisa y para.
- Tests que no se cuelgan: corrutinas con `runTest` (tiene límite de tiempo propio; nunca `runBlocking` ni `Thread.sleep` en tests), dispatchers inyectados y `Dispatchers.setMain` con una regla `MainDispatcherRule`; Flows con Turbine (`flow.test { awaitItem() }`, que falla si no llega el evento) o `first()`; nunca un `collect` sin fin ni esperas sin límite. Si `test.sh` corta por tiempo (salida 124), aísla el test colgado ejecutando por módulo o clase y arréglalo antes de seguir.
- Proyecto Gradle: dependencias nuevas en `gradle/libs.versions.toml` y el `build.gradle.kts` del módulo, con su línea en `decisions.md`; no cambies `minSdk`, `targetSdk`, `compileSdk`, firma, `applicationId` ni la lista de módulos sin una spec que lo pida; no edites `local.properties`.
```

## Mapa
Fuentes de `afsd arch sync`, además de `README`/`docs`, árbol de carpetas y `git log`: `settings.gradle.kts` (módulos) · `gradle/libs.versions.toml` · `build.gradle.kts` de cada módulo (plugins, `namespace`, `minSdk`) · `AndroidManifest.xml` · búsquedas puntuales (`@HiltAndroidApp`, `@AndroidEntryPoint`, `@HiltViewModel`, `startKoin`, `@Database`, `@Dao`, `@Entity`, `NavHost`, `NavDisplay`, `: ViewModel()`, `Retrofit`, `HttpClient(`, `DataStore`, `revenuecat`, `billingclient`).

## Tecnología
Referencia: Jetpack Compose con Material 3, ViewModel + `StateFlow`, corrutinas y Flow, Room, DataStore, Hilt (o Koin), Navigation Compose, Coil, Ktor o Retrofit. Juegos: Compose `Canvas` con bucle en `withFrameNanos` (o la librería que ya use el proyecto).
Para que se pueda probar sin personas: la lógica (del juego o de la app) va en Kotlin puro (domain, sin Android) con tests JUnit y `kotlinx-coroutines-test`; las pantallas, finas por encima y con capturas de Roborazzi si el proyecto lo tiene.

## Pagos
- Interfaz en domain: `interface PurchaseService`. Stub en data: `StubPurchaseService`. Composición en el módulo de DI (`di/`).
- Regla de pagos en `arquitectura.md`: `check: only <src>/data,<src>/di` con `^import com\.(revenuecat|android\.billingclient)`.
- Spec aparcada `pagos-revenuecat/01-revenuecat.md`: SDK `com.revenuecat.purchases:purchases` por `libs.versions.toml`, `RevenueCatPurchaseService` en data que sustituye al stub en el módulo de DI, API key fuera del código (en `local.properties` → `BuildConfig`), productos en Google Play Console y en RevenueCat, pruebas con *license testers* en una pista de pruebas internas y restaurar compras.

## Permisos
Además de los comunes que propone `afsd build plan`: `"Bash(./gradlew *)"`, `"Bash(adb *)"`, `"Bash(01-TOOLS/build/test.sh *)"`, `"Bash(01-TOOLS/build/captura.sh *)"`.
