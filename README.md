# AFSD — Feature-Spec Development (monorepo)

Plugin de Claude Code para desarrollar apps por specs con memoria del proyecto en `02-DOCS`.
Un solo núcleo y un adaptador por plataforma. Autor: Carlos.

| Carpeta | Qué es |
|---|---|
| `core/` | Núcleo común: skills `afsd-*`, `check.sh`, hooks, `commands/` y el workflow `afsd:build`. Se edita **solo aquí** |
| `plataformas/ios/` | iOS / Apple (Swift + SwiftUI, Xcode). Ver su [README](plataformas/ios/README.md) |
| `plataformas/android/` | Android (Kotlin + Jetpack Compose, Gradle). Ver su [README](plataformas/android/README.md) |
| `plataformas/web/` | Web (Next.js o Astro, TypeScript). Ver su [README](plataformas/web/README.md) |
| `tools/build.sh` | Monta `dist/<plataforma>` = `core/` + `plataformas/<plataforma>/` |
| `dist/` | Plugins listos para cargar. Generado, no versionado |

## Uso
En `~/.zshrc` (cada alias regenera su plugin, que tarda milisegundos, y lo carga):
```
cxa() { bash ~/Repos/afsd-plugin/tools/build.sh -q ios     && cx     --plugin-dir ~/Repos/afsd-plugin/dist/ios     "$@"; }
caa() { bash ~/Repos/afsd-plugin/tools/build.sh -q android && claude --plugin-dir ~/Repos/afsd-plugin/dist/android "$@"; }
cwa() { bash ~/Repos/afsd-plugin/tools/build.sh -q web     && claude --plugin-dir ~/Repos/afsd-plugin/dist/web     "$@"; }
```
Todos se llaman `afsd` (`afsd init`, `/afsd:build`…), así que no hay que cargar dos a la vez.

## Por qué así (ahorro de tokens)
- **Cada sesión carga una sola plataforma.** Las descripciones de las skills entran en el contexto de cada sesión; un plugin con las tres plataformas metería unas 1.400–2.900 letras más de skills ajenas en cada sesión.
- **Órdenes bajo demanda (opcional por plataforma, hoy web).** Si el `plugin.json` tiene `"hooks": "./hooks/bajo-demanda.json"`, `build.sh` pone las skills `afsd-*` en `ordenes/` y un hook dice cuál leer cuando se pide. Necesita hooks: no sirve en los agentes de los IDE.
- **El núcleo se cambia una sola vez.** Antes había que editar en un repo, sincronizar a los otros dos y hacer tres commits; ahora es un cambio, un commit y `build.sh`.
- **Mantenimiento barato:** el `CLAUDE.md` de la raíz orienta a Claude en cinco líneas, sin tener que explorar los tres repos.

## Añadir una plataforma
Crea `plataformas/<p>/` con `.claude-plugin/plugin.json` (`"name": "afsd"`), `plataforma.md` (mismas secciones que las otras), su preset en `skills/afsd-arch/presets/` y sus skills de código. Después, `bash tools/build.sh <p>`.

## Historial
Este repo era `afsd-plugin` (iOS). `afsd-android` y `afsd-web` se importaron con su historial (`git log -- plataformas/android`).
