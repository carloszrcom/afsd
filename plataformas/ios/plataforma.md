# Plataforma: Apple (iOS · Xcode · SwiftUI)
Adaptador de plataforma de AFSD. Las skills del núcleo son iguales en todos los plugins de AFSD; lo propio de cada plataforma vive solo aquí.
Lo leen `afsd init`/`afsd adopt` (una vez por proyecto), `afsd arch` y `afsd build plan`. En el día a día no se lee: lo necesario queda copiado en el bloque AFSD de `CLAUDE.md`.

- Extensiones de código: .swift
- IDE: Xcode
- Dispositivo de pruebas: el simulador seleccionado en Xcode (destino activo)
- Preset de arquitectura: ios-clean

## Proyecto
Debe existir ya un proyecto creado en Xcode (`*.xcodeproj`, `*.xcworkspace` o `Package.swift` en la raíz o en una subcarpeta directa).
Si no existe: «Crea primero el proyecto en Xcode y vuelve a lanzar `afsd <init|adopt>`». **Nunca crees ni modifiques un proyecto de Xcode** (ni `project.pbxproj`).

## test.sh
`01-TOOLS/build/test.sh`. Scheme: el que incluye el target de tests (`xcodebuild -list`; si los tests viven en otro scheme, usa ese). Pregunta solo si no lo puedes deducir.
**Simulador de pruebas: el que el usuario tenga seleccionado en Xcode** (destino activo). No lo cambies ni impongas otro (ni una iOS mínima): uno solo, el suyo.
- Con MCP: léelo con `XcodeListRunDestinations` (`isActive`). Si es un dispositivo físico o `Any iOS …`, avisa y pide que elija un simulador en Xcode.
- `test.sh` es solo el **respaldo sin MCP**. Pon en `DESTINO` el identificador (`id=<UDID>`) de ese simulador: es más robusto que el nombre (puede haber varios con el mismo). Sin MCP, usa el simulador arrancado (`xcrun simctl list devices booted`) o pregunta una vez.
Contenido (si el comando falla antes de ejecutar tests, enseña el principio de la salida completa; si no, filtra para gastar pocos tokens):
```
#!/bin/zsh
# AFSD · respaldo de tests sin MCP: <iPhone …> · iOS <versión> (el simulador seleccionado en Xcode al hacer init). Para otro, cambia DESTINO.
DESTINO="platform=iOS Simulator,id=<UDID>"
LOG="${TMPDIR:-/tmp}/afsd-test.log"
xcodebuild test <-project X.xcodeproj | -workspace X.xcworkspace> -scheme "<scheme>" -destination "$DESTINO" -test-timeouts-enabled YES -default-test-execution-time-allowance 60 -maximum-test-execution-time-allowance 120 2>&1 | tee "$LOG" \
  | grep -E "error|failed|passed|Executed|✘|✔|\*\* (TEST|BUILD)" | tail -n 60
rc=${pipestatus[1]}
[ $rc -ne 0 ] && ! grep -qE -e "Executed" -e "\*\* TEST" "$LOG" && head -n 20 "$LOG"
exit $rc
```
Línea **Comandos** de Actual en `arquitectura.md`: añade `· simulador: el activo en Xcode`.
Se lanza con `zsh 01-TOOLS/build/test.sh` si no queda ejecutable.

## Comprobaciones
Una sola vez; si fallan, para y dilo con el arreglo, sin seguir:
- **Scheme testable.** Lee `<proyecto>.xcodeproj/xcshareddata/xcschemes/<scheme>.xcscheme` (o en `xcuserdata/`). Debe tener un `<TestableReference>` en la acción de Test (o un `<TestPlans>`) y `buildForTesting = "YES"` en la entrada de build del target de tests. Si falta, avisa: «El scheme `<scheme>` no es testable: en Xcode, Product > Scheme > Edit Scheme > Test, añade el target de tests; y en Build marca la casilla Test». Ofrece arreglar el `.xcscheme` tú, pero solo con su permiso.
- **Versión mínima de iOS.** Ejecuta `grep -h IPHONEOS_DEPLOYMENT_TARGET *.xcodeproj/project.pbxproj | sort | uniq -c`. Si el simulador activo (el de `XcodeListRunDestinations`, o el de `test.sh`) tiene una iOS menor que el valor más alto, los tests no podrán ejecutarse: para y avisa («los tests piden iOS X y el simulador activo es iOS Y; elige uno de iOS X o más en Xcode, o baja el mínimo del target de tests»). Si la app y el target de tests tienen valores distintos, avísalo y pregunta cuál es el correcto; no los cambies tú.
- **Dispositivo de pruebas.** El destino activo de Xcode debe ser un simulador (no un dispositivo físico ni `Any iOS …`).

## gitignore
`xcuserdata/`, `.DS_Store`, `DerivedData/`

## Bloque CLAUDE.md
Líneas propias de la plataforma para el bloque `## AFSD` (`afsd-init` paso 5 dice dónde van):
```
- Compilar, tests y previews: usa las herramientas MCP de Xcode si están. Tests y previews se hacen en el simulador que el usuario tiene seleccionado en Xcode (destino activo): no lo cambies. Si el destino activo no es un simulador (dispositivo físico o `Any iOS …`), avisa y para. Tests de una tarea: `RunSomeTests` con esos tests, no todos; suite completa: `RunAllTests`; previews: `RenderPreview`; capturas y toques en el simulador: skill `device-interaction`. Si una llamada falla por falta de aprobación o no hay ventana, abre el proyecto con `XcodeOpenWorkspace` (con el servicio headless es obligatorio y devuelve el `workspaceIdentifier` que sustituye a `tabIdentifier`). Con Swift Testing, el resumen de `RunAllTests`/`RunSomeTests` puede salir vacío (`total: 0`) aunque los tests pasen: no lo des por bueno ni por malo; lee el log de consola que devuelve la herramienta (`passed`/`failed` y `** TEST FINISHED **`) y exige al menos un test ejecutado; si no puedes, usa `01-TOOLS/build/test.sh`. Sin MCP: `01-TOOLS/build/test.sh`.
- Tests que no se cuelgan: todo test con async, streams, continuations o confirmaciones lleva `.timeLimit(.minutes(1))` (mejor en el `@Suite`); nunca un `await` o `for await` sin límite: suscríbete antes de provocar el evento y toma solo el primer valor esperado. Si `RunAllTests` no responde en unos minutos, páralo (en Xcode, ⌘.) y trátalo como test colgado: el que aparece `started` sin `passed`/`failed` en el log; arréglalo antes de seguir.
- Proyecto de Xcode: no cambies targets, versión mínima ni firma, y no edites `project.pbxproj` a mano. Si hace falta un paquete SPM nuevo, pídelo al usuario (en `afsd build`, decisión `[bloqueante]`).
- Captura autónoma (lo visual, sin el usuario): opciones solo de depuración (`#if DEBUG`, argumento `--escenario <nombre>`) que montan la situación y escriben telemetría y fotogramas en una carpeta. Simulador: `xcrun simctl launch booted <bundle> --escenario …` y `xcrun simctl io booted screenshot <png>` (o `recordVideo`). App de macOS: los fotogramas los guarda la propia app (`ImageRenderer` en SwiftUI; en 3D, captura de la vista desde la app), nunca `screencapture` (pide permiso de grabación); su salida, con `open -n --stdout <log> --stderr <log> <App.app> --args …`. En un test, `print` no llega al log de `xcodebuild`: escribe a un archivo. Mira los PNG leyéndolos. Lo que el simulador no ejecuta (p. ej. algunos shaders) se juzga en la app de macOS o con telemetría.
```

## Mapa
Fuentes de `afsd arch sync`, además de `README`/`docs`, árbol de carpetas y `git log`: `xcodebuild -list` y `Package.swift` · búsquedas puntuales (`@main`, `@Model`, `@Observable`, `import SwiftData`, `RevenueCat`, `StoreKit`).

## Tecnología
Frameworks de referencia: SwiftUI, SwiftData, SpriteKit, SceneKit, RealityKit. Para que se pueda probar sin personas: la lógica (del juego o de la app) va en modelos Swift puros (Domain) con Swift Testing; el render y las vistas, finos por encima.

## Pagos
- Interfaz en Domain: protocolo `PurchaseService`. Stub en Data: `StubPurchaseService`. Composición en App.
- Regla de pagos en `arquitectura.md`: `check: only <App>/Data` con `^import (RevenueCat|StoreKit)`.
- Spec aparcada `pagos-revenuecat/01-revenuecat.md`: SDK por SPM (lo añade el usuario en Xcode), `RevenueCatPurchaseService` en Data que sustituye al stub en la composición, API key fuera del código, productos en App Store Connect y en RevenueCat, pruebas en sandbox y restaurar compras.

## Permisos
Además de los comunes que propone `afsd build plan`: `"Bash(xcodebuild *)"`, `"Bash(xcrun simctl *)"`, `"mcp__plugin_xcode-integration_xcode"`.
