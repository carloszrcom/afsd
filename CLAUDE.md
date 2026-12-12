# AFSD (monorepo del plugin)
- `core/`: núcleo común (skills `afsd-*`, `check.sh`, hooks, commands, workflow). Sin nombres de plataforma ni herramientas: lo concreto va en `plataformas/<p>/plataforma.md`.
- `plataformas/{ios,android,web}/`: plugin.json, plataforma.md, presets, plantillas, skills de código, README/GUIA de cada una.
- `dist/<p>` lo genera `bash tools/build.sh [p]`: no se edita ni se versiona. Un archivo no puede estar a la vez en core y en una plataforma.
- Tras tocar `core/`, `bash tools/build.sh` y sube la línea «núcleo de AFSD x.y.z» en los README de las plataformas.
- Detalle de cada plataforma: solo su `plataformas/<p>/README.md`, y solo si hace falta.
- «Aplica las mejoras de `<ruta>/port-mejoras.md`»: solo las `[aceptada]`; generales en `core/skills/afsd-port`, de plataforma en `plataformas/<p>/` (sección **Port** de `plataforma.md` u `origen-*.md`). Sube versión, `build.sh` y márcalas `[aplicada x.y.z]` en ese archivo.
