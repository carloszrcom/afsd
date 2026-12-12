# Plataforma: Android (Kotlin · Jetpack Compose · Gradle · Android Studio)
Adaptador de plataforma de AFSD. Las skills del núcleo son iguales en todos los plugins de AFSD; lo propio de cada plataforma vive solo aquí.
Lo leen `afsd init`/`afsd adopt` (una vez por proyecto), `afsd arch`, `afsd build plan` y `afsd port`. En el día a día no se lee: lo necesario queda copiado en el bloque AFSD de `CLAUDE.md`.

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

## Port
Lo lee `afsd port`. Orígenes admitidos: iOS (Swift o Objective-C, SwiftUI o UIKit) → `skills/afsd-port/origen-ios.md`.
- **Proyecto:** lo crea el usuario en Android Studio (Empty Activity, Kotlin, Compose, Kotlin DSL con `libs.versions.toml`); *package name*: el *bundle id* de iOS en minúsculas, porque el `applicationId` se queda para siempre en Play. `compileSdk` y `targetSdk`: el último nivel de API estable (Google Play exige un `targetSdk` reciente y sube el mínimo cada agosto). `minSdk`: **el más alto que cubra al menos el 90 % de los dispositivos activos** según el gráfico de distribución de Android Studio (New Project → *Help me choose*) en ese momento, no según la memoria del modelo. Compruébalo en `app/build.gradle.kts`: si no cumple, dilo con el valor recomendado y cámbialo solo con un sí (con `applicationId`, los únicos cambios de configuración que hace el port; cada uno con su `D-NN`).
- **Librerías permitidas sin preguntar:** AndroidX/Jetpack (Compose con Material 3, Navigation Compose con rutas tipadas, Lifecycle y ViewModel, Room con KSP, DataStore, WorkManager, Paging, Core SplashScreen, Biometric, CameraX, Activity Result y Photo Picker, `material3-adaptive`, ProfileInstaller y Baseline Profiles), Hilt, kotlinx-coroutines, kotlinx-serialization, Retrofit con OkHttp (y su `logging-interceptor`, solo en debug) y Coil. Tests: JUnit 4, kotlinx-coroutines-test, Turbine, Robolectric y Roborazzi. **Cualquier otra** (Firebase, servicios de Google Play, mapas, analítica, Lottie, librerías de UI…) se pregunta en el port con su porqué, la alternativa sin librería y su coste; durante el build, una que no esté aquí ni en una decisión `[decidido]` es `[bloqueante]`.
- **Interfaz:** misma marca que el origen (colores, tipografía, iconos, textos y tono) con patrones de Android y Material 3: atrás del sistema y atrás predictivo, `NavigationBar` en lugar de pestañas inferiores de iOS, `TopAppBar`, diálogos y *bottom sheets* de Material, *edge-to-edge*, tema claro y oscuro con los colores de la marca (sin color dinámico salvo que se decida), escalado de texto en `sp`, objetivos táctiles de 48 dp, `contentDescription` en lo que no es texto. Tablets y plegables con *window size classes* si el origen admite iPad.
- **Seguridad:** HTTPS siempre (`network_security_config` con `cleartextTrafficPermitted="false"`; una excepción por dominio solo con decisión). Ningún secreto real en el APK (todo lo que va dentro se puede extraer): claves de terceros públicas por `BuildConfig` desde `local.properties`, los secretos en el backend. Tokens y datos sensibles cifrados con una clave AES-GCM del **Android Keystore** guardada en DataStore (no `EncryptedSharedPreferences`, que está obsoleta). Copias de seguridad: `dataExtractionRules` y `fullBackupContent` excluyen tokens y datos sensibles. Release con R8 (`isMinifyEnabled` y `isShrinkResources`) y sus reglas para kotlinx-serialization y Retrofit. Componentes con `android:exported` explícito (solo lo imprescindible a `true`). Nada sensible en los logs; logs de red solo en debug. Permisos mínimos, pedidos en el momento de usarlos y con explicación; Photo Picker en vez de permisos de almacenamiento. `FLAG_SECURE` en las pantallas sensibles si el origen oculta su contenido. Enlaces profundos como App Links verificados (`autoVerify` y `assetlinks.json`).
- **Rendimiento:** nada pesado en `Application.onCreate`; SplashScreen API; estados inmutables y listas perezosas con `key`; `collectAsStateWithLifecycle`; E/S y base de datos fuera del hilo principal (dispatchers inyectados); un único `OkHttpClient` con caché y tiempos límite; imágenes con Coil al tamaño en que se muestran; índices de Room en las columnas que se consultan. Las medidas de rendimiento, siempre en *release*. Baseline Profiles: una spec al final, porque añade el módulo `:baselineprofile` (se pregunta).
- **Google Play:** AAB firmado con Play App Signing; la clave de subida y sus contraseñas fuera de git (`keystore.properties` ignorado); `versionCode` entero creciente; política de privacidad. El port escribe `docs/port/play-store.md` con lo que piden Play Console a partir de §9 (formulario de seguridad de los datos, justificación de cada permiso, clasificación de contenido, recursos de la ficha). Última feature sugerida en §13: `publicacion` (firma de release, R8 comprobado con la app en *release*, Baseline Profile si se aprobó, versión).
- **Dificultad siempre `alta`** (en el plan, aunque la tarea parezca mecánica, porque un fallo ahí no lo ven los tests y sale caro en producción): cifrado y Android Keystore, autenticación y tokens, migraciones de Room, reglas de R8 y configuración de *release*, manifiesto (permisos, `exported`, App Links), `network_security_config` y cliente de red, pagos.
- **Preguntas obligatorias** (si aplican): `applicationId` si sigue siendo `com.example.*` o no coincide con el *bundle id* (cambiarlo solo con un sí, como `minSdk`); `minSdk` resultante; push (FCM requiere Firebase) y analítica o informes de errores (Crashlytics u otro) si el origen los usa; *certificate pinning* (recomendación: no, salvo que lo pida la seguridad del backend, porque una rotación de certificado deja la app sin red); Baseline Profiles; un módulo o varios (recomendación: un módulo `app` con el preset `android-clean`, salvo que el origen pase de ~30 pantallas).
- **Línea Port** del bloque `## AFSD` de `CLAUDE.md` (con las rutas reales):
```
- Port: esta app rehace la de iOS de `<ruta del origen>` (solo lectura; nunca se edita). Comportamiento: `docs/port/diseno.md` (cada § lleva su `Origen:`; léelo ahí si la spec no basta). Reglas y equivalencias: `02-DOCS/wiki/port.md`. Se porta el comportamiento, no el código ni sus defectos (§12). Una dependencia que no esté en `port.md` ni en una decisión `[decidido]`: pregunta (en el build, `[bloqueante]`). Las zonas «siempre `alta`» de `port.md` van con dificultad `alta` en el plan. Si el convertidor (afsd port, `origen-ios.md`, la sección Port) pudo hacerlo mejor (equivalencia, búsqueda, pregunta o regla que faltaba), añade una línea `[propuesta]` a `02-DOCS/wiki/port-mejoras.md` (formato en su cabecera; créalo como dice `afsd-port`); nunca cambies el plugin.
```
