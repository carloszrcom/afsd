---
name: afsd-lowcost
description: Use when the user says "afsd lowcost" (alone, with "off" or "estado", or followed by any other afsd order, e.g. "afsd lowcost auto <idea>"), or asks for lowcost mode in an AFSD project. Caps every model at Sonnet (never Opus or Fable) for features, whole-app builds, ports and quick changes.
---

# afsd-lowcost

Modo lowcost: **ningún paso usa un modelo superior a Sonnet**, ni la sesión ni los agentes. El flujo, las pruebas y la revisión no cambian. Queda activo en este proyecto (y en este equipo) hasta `afsd lowcost off`.

## Órdenes
El script está en la carpeta de esta skill; ejecútalo desde la raíz del proyecto y enseña su salida en una línea.
- `afsd lowcost`: `python3 <carpeta de esta skill>/lowcost.py on`
- `afsd lowcost off`: `python3 <carpeta de esta skill>/lowcost.py off`
- `afsd lowcost estado`: `python3 <carpeta de esta skill>/lowcost.py estado`
- `afsd lowcost <orden>` (`init`, `feature <idea>`, `auto <idea>`, `build plan <doc>`, `port <ruta>`, `quick <cambio>`…): `on` y, tras comprobar la sesión, carga la skill `afsd-<orden>` y síguela con su texto.
- `/afsd:build` lo lanza el usuario: con el modo activo ya va en lowcost. `/afsd:build lowcost` lo usa solo en ese lanzamiento, sin activar el modo.

## Comprobar la sesión
El script no puede cambiar el modelo de un chat ya abierto. Si tu modelo es superior a Sonnet (Opus o Fable), tras `on` **para** y pide, **en este chat**: `/model sonnet` y después repetir la orden. Los chats nuevos del proyecto ya empiezan en Sonnet.

## Agentes en lowcost
Al lanzar cualquier subagente, pasa siempre `model: "sonnet"`. Manda sobre el `model` de `02-DOCS/modelos.json` (salvo `haiku`, que es inferior) y sobre la definición del agente; no uses el tipo `fork`. El `effort` de `modelos.json` se respeta; si no lo dice:

| Agente | effort |
|---|---|
| `afsd-planner`, `afsd-coder-alta`, `afsd-reviewer` | `high` (último arreglo, `xhigh`) |
| los demás | el de su definición: no lo pases |

Un hook rechaza los agentes que no lo cumplan: relánzalos como dice el motivo.

## Al terminar
Termina con **Siguiente** y el prompt exacto: el de la orden ejecutada o, si solo se activó, `afsd feature <idea>`, `afsd auto <idea>` o `afsd build plan <doc.md>`.
