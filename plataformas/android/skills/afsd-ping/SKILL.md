---
name: afsd-ping
description: Use when the user says "afsd ping" to check that the AFSD plugin is loaded and working (platform, version, hooks, project detected).
---

Responde con este formato exacto, sin explicaciones, y lee como mucho dos archivos: `.claude-plugin/plugin.json` y la primera línea de `plataforma.md`, los dos en la raíz del plugin (dos carpetas por encima del "Base directory" de esta skill):

```
>>> AFSD trabajando correctamente <<<
Plataforma: <primera línea de `plataforma.md`, sin "# Plataforma: ">
Versión: <campo "version" de `plugin.json`>
Proyecto AFSD: <sí si en tu contexto ya hay un bloque "Proyecto AFSD" con el estado (lo inyecta el hook de arranque) y entonces añade la fase y el siguiente paso; no si no lo hay>
Hooks: <activos si has recibido ese bloque; sin confirmar si no (en los agentes de los IDE no se ejecutan; en un proyecto sin `02-DOCS/` tampoco hay nada que inyectar)>
```
