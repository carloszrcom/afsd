# Origen: iOS → Android
Lo lee `afsd port` cuando el origen es una app de iOS (Swift u Objective-C, SwiftUI o UIKit). Dice qué buscar en el origen y a qué equivale en Android. Las librerías con **(preguntar)** no están en la lista de permitidas de la sección **Port** de `plataforma.md`.

## Qué buscar (inventario barato)
Con `find`/`grep` en la ruta del origen, sin abrir archivos enteros salvo los que lo pidan:
- Tamaño: `*.swift`, `*.m`, `*.h` (número de archivos y `wc -l`), tests (`*Tests*/`). Proyecto: `*.xcodeproj`, `*.xcworkspace`, targets (extensiones, widgets, watch).
- Interfaz: SwiftUI (`: View`, `NavigationStack`, `TabView`, `.sheet`, `.fullScreenCover`, `.alert`, `.confirmationDialog`) o UIKit (`UIViewController`, `*.storyboard`, `*.xib`, `UINavigationController`, `UITabBarController`). Pantalla = una vista o *controller* raíz de navegación.
- Datos: `*.xcdatamodeld` (Core Data: entidades, atributos, relaciones), `@Model` (SwiftData), `UserDefaults`/`@AppStorage`, `Keychain`/`SecItem`, `FileManager`, Realm, GRDB, SQLite.
- Red: `URLSession`, Alamofire, Moya, `Codable`/`CodingKeys`, URL base (`http`, `baseURL`, `xcconfig`, `*.plist`), autenticación (`Authorization`, `Bearer`, *refresh*), WebSocket.
- Servicios: `UNUserNotificationCenter`, `registerForRemoteNotifications`, `CLLocationManager`, `AVCapture`, `PHPicker`/`UIImagePickerController`, `LAContext`, `BGTaskScheduler`, `onOpenURL`/`application(_:open:)`, `NSUserActivity`, `UIActivityViewController`/`ShareLink`, `WidgetKit`, `StoreKit`, `HealthKit`, `MapKit`, `ASAuthorizationAppleIDProvider`, `CoreBluetooth`, `AVPlayer`.
- Dependencias: `Package.resolved`, `Podfile.lock`, `Cartfile.resolved`; Firebase, Crashlytics, analítica.
- Configuración y permisos: `Info.plist` (`NS*UsageDescription`, `CFBundleURLTypes`, `NSAppTransportSecurity`, `UIBackgroundModes`), `*.entitlements` (dominios asociados, grupos de app, push), `*.xcconfig` y esquemas (entornos).
- Textos: `Localizable.strings`, `*.xcstrings`, `*.stringsdict`, idiomas (`*.lproj`). Recursos: `Assets.xcassets` (`*.colorset`, `*.imageset`, `AppIcon.appiconset`), fuentes (`*.ttf`, `*.otf`, `UIAppFonts`), Lottie (`*.json`), SF Symbols (`systemName:`).
- Defectos típicos (para §12): `!` forzados y `try!`, red o disco en el hilo principal, *singletons* globales con estado, tokens o contraseñas en `UserDefaults`, secretos en el código o en `Info.plist`, excepciones de ATS a `http`, `print` con datos personales, listas sin paginar, errores de red sin tratar, lógica en las vistas.

## Equivalencias
| iOS | Android |
|---|---|
| SwiftUI `View` / `UIViewController` | `XRoute` + `XScreen(state, on…)` sin estado + `@HiltViewModel` (skill `android-compose-ui`) |
| `@State`/`@Observable`/`ObservableObject`/`@Published` | un `StateFlow<XUiState>` inmutable por ViewModel |
| `NavigationStack`/`UINavigationController` | Navigation Compose con rutas `@Serializable` |
| `TabView`/`UITabBarController` | `NavigationBar` (o `NavigationSuiteScaffold` si hay tablets), una pila por pestaña |
| `.sheet` / `.fullScreenCover` | `ModalBottomSheet` o destino propio / destino a pantalla completa |
| `.alert` / `.confirmationDialog` / action sheet | `AlertDialog` / `ModalBottomSheet` con acciones o `DropdownMenu` |
| `List`/`UITableView`/`UICollectionView` | `LazyColumn`/`LazyVerticalGrid` con `key`; Paging si el origen pagina |
| *Pull to refresh* | `PullToRefreshBox` |
| `.searchable` / `UISearchController` | `SearchBar` de Material 3 |
| Core Data / SwiftData | Room (entidad, DAO, `Flow`; relaciones con `@Relation` o tablas de cruce). No hay migración de datos desde iOS: la app empieza vacía o se sincroniza con el backend |
| `UserDefaults` / `@AppStorage` | DataStore Preferences en un repositorio |
| Keychain | clave AES-GCM del Android Keystore + DataStore (sección **Port**, Seguridad) |
| `URLSession`/Alamofire + `Codable` | Retrofit + OkHttp + kotlinx-serialization; `CodingKeys` → `@SerialName`; fechas con `java.time` y un `KSerializer` propio; errores traducidos a errores de domain |
| `async/await`, `Task`, `actor`, Combine | corrutinas, `viewModelScope`, `Mutex` o un único dueño del estado, Flow |
| `DispatchQueue.main` / colas en segundo plano | `Dispatchers.Main` / dispatcher inyectado |
| `NotificationCenter` interno | `Flow`/`SharedFlow` en un repositorio |
| Notificaciones locales | `NotificationManagerCompat` + canales + permiso `POST_NOTIFICATIONS`; programadas con WorkManager (o `AlarmManager` si es a una hora exacta: limitaciones de alarmas exactas) |
| Push con APNs | Firebase Cloud Messaging **(preguntar)** |
| `BGTaskScheduler` / *background fetch* | WorkManager |
| `CLLocationManager` | `LocationManager` del sistema, o Fused Location de Google Play services **(preguntar)** |
| `AVCapture` / `PHPicker` | CameraX / Photo Picker (`PickVisualMedia`) |
| Face ID / Touch ID (`LAContext`) | `BiometricPrompt` (androidx.biometric) |
| StoreKit | Play Billing a través de RevenueCat (sección **Pagos**) |
| Universal Links / esquema propio | App Links con `autoVerify` + `assetlinks.json` / `intent-filter` |
| `UIActivityViewController` / `ShareLink` | `Intent.ACTION_SEND` con `createChooser` |
| WidgetKit | Jetpack Glance (feature aparte; preguntar si se porta) |
| Sign in with Apple | Credential Manager (Google) o el flujo web del backend **(preguntar)** |
| HealthKit / MapKit | Health Connect / Google Maps Compose **(preguntar)**, necesita clave de API |
| Lottie | Lottie Compose **(preguntar)**, o `AnimatedVectorDrawable`/animaciones de Compose |
| Firebase Analytics / Crashlytics | sus SDK de Android **(preguntar)** |
| `Localizable.strings` / `*.xcstrings` | `res/values[-xx]/strings.xml`; `%@` → `%s`, varios argumentos con posición (`%1$s`); `.stringsdict` → `<plurals>`; apóstrofos escapados |
| `*.colorset` | `ColorScheme` claro y oscuro de Material 3 con los colores de la marca |
| `*.imageset` PNG @2x/@3x | `drawable-xhdpi`/`drawable-xxhdpi` (WebP sin pérdida si ahorra) |
| Vectores PDF/SVG | `VectorDrawable` (desde SVG; si solo hay PDF, pide el SVG al usuario) |
| SF Symbols | el Material Symbol equivalente, importado como `VectorDrawable` (no `material-icons-extended`, que es enorme) |
| `AppIcon` | icono adaptativo (fondo, primer plano y monocromo); pide al usuario el diseño en capas o propón uno a partir del PNG |
| Fuentes propias | `res/font` + `FontFamily` en la tipografía del tema |
| Dynamic Type | `sp` y escalado del sistema; ninguna altura fija con texto dentro |
| Modo oscuro | `isSystemInDarkTheme()` + esquema oscuro |
| `UIImpactFeedbackGenerator` | `LocalHapticFeedback` |
| `accessibilityLabel` | `contentDescription` / `semantics` |
| `NS*UsageDescription` | permiso en el manifiesto + petición en tiempo de uso con explicación |
| iPad / Split View | *window size classes* (`material3-adaptive`) |
| `scenePhase` / ciclo de vida de la app | `Lifecycle` / `ProcessLifecycleOwner` |
| Esquemas y `xcconfig` por entorno | `buildTypes` (y `productFlavors` solo si hay varios backends a la vez, con decisión) + `BuildConfig` |
| XCTest | JUnit + kotlinx-coroutines-test + Turbine; la lógica, en domain y en Kotlin puro (skill `android-testing`) |
