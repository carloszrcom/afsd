#!/usr/bin/env python3
"""Hooks de AFSD para Claude Code. Salvo los de órdenes bajo demanda, solo actúan en proyectos con 02-DOCS/wiki/estado.md.

session-start  inyecta estado.md, las 5 últimas lecciones sin promover y la nota de sesión más reciente (ahorra lecturas al empezar).
pre-edit       al editar código (extensiones de `plataforma.md` del plugin) sin estar en fase de implementación (y sin marcador `afsd quick` reciente), pide confirmación;
               en `afsd build` (AFSD_BUILD=1, sin usuario) lo deniega con el motivo.
pre-agent      en modo lowcost (.claude/afsd-lowcost.json), rechaza los subagentes que irían con un modelo superior a Sonnet y dice cómo relanzarlos.
pre-compact    antes de compactar, pide al resumen que conserve el estado de la spec (tarea en curso, decisiones y correcciones aún sin anotar).
prompt         (órdenes bajo demanda) si el mensaje nombra una orden afsd, dice qué SKILL.md leer.
subagent-start (órdenes bajo demanda) dice a los subagentes dónde están las skills afsd-*.
pre-read       (órdenes bajo demanda) autoriza leer archivos de este plugin, y solo eso: sin él, cada orden pediría permiso.
stop           si la respuesta propone "un chat nuevo" y no hay nota de sesión reciente (ni incluida en el último commit), obliga a escribirla.
               Una vez por proyecto (y otra si aparece un servidor nuevo), si hay muchos servidores MCP, se lo dice al usuario (systemMessage: no gasta contexto).

Órdenes bajo demanda: tools/build.sh deja las skills afsd-* en ordenes/ (en vez de skills/) y hooks/bajo-demanda.json añade esos tres modos.

Compatible con el python3 de macOS (3.9). Ante cualquier error, no bloquea nada.
"""
import hashlib
import json
import os
import re
import subprocess
import sys
import time

NOTA_RECIENTE_SEG = 20 * 60
MARCADOR_QUICK_SEG = 30 * 60
MAX_CONTEXTO = 4000
MAX_LECCIONES = 5
MAX_LINEA_LECCION = 220
EXTENSIONES_POR_DEFECTO = (".swift", ".kt", ".ts", ".tsx")
UMBRAL_SERVIDORES_MCP = 5
MODELOS_LOWCOST = ("sonnet", "haiku")
AGENTES_SONNET = ("afsd-coder", "afsd-closer", "afsd-port-reader")  # su definición ya dice sonnet
AGENTES_EFFORT_ALTO = ("afsd-planner", "afsd-coder-alta", "afsd-reviewer")


SUBAGENTES_SIN_ORDENES = ("Explore", "Plan", "claude-code-guide", "statusline-setup", "web-fetch")


def raiz_plugin():
    return os.environ.get("CLAUDE_PLUGIN_ROOT") or os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def carpeta_ordenes():
    """Carpeta ordenes/ del plugin, o "" si esta plataforma carga las órdenes como skills normales."""
    carpeta = os.path.join(raiz_plugin(), "ordenes")
    return carpeta if os.path.isdir(carpeta) else ""


def leer_entrada():
    try:
        return json.load(sys.stdin)
    except Exception:
        return {}


def raiz(data):
    return os.environ.get("CLAUDE_PROJECT_DIR") or data.get("cwd") or os.getcwd()


def ruta_estado(root):
    return os.path.join(root, "02-DOCS", "wiki", "estado.md")


def leer(path, limite=None):
    try:
        with open(path, encoding="utf-8") as f:
            texto = f.read()
    except Exception:
        return ""
    return texto if limite is None else texto[:limite]


def nota_mas_reciente(root):
    carpeta = os.path.join(root, "02-DOCS", "sessions")
    try:
        notas = [os.path.join(carpeta, n) for n in os.listdir(carpeta) if n.endswith(".md")]
    except Exception:
        return None
    return max(notas, key=os.path.getmtime) if notas else None


def lecciones_recientes(root):
    """Últimas lecciones de lessons.md que aún no se han promovido a regla (' → regla')."""
    texto = leer(os.path.join(root, "02-DOCS", "wiki", "lessons.md"))
    lineas = [l.strip() for l in texto.splitlines() if l.strip().startswith("- ") and "→ regla" not in l]
    return [l[:MAX_LINEA_LECCION] for l in lineas[-MAX_LECCIONES:]]


def lowcost(root):
    """Modo lowcost: la marca la crea y la borra la skill afsd-lowcost."""
    return os.path.isfile(os.path.join(root, ".claude", "afsd-lowcost.json"))


def hasta_sonnet(modelo):
    return any(m in str(modelo).lower() for m in MODELOS_LOWCOST)


def fase(root):
    for linea in leer(ruta_estado(root)).splitlines():
        if linea.strip().lower().startswith("- fase:"):
            return linea.split(":", 1)[1].strip()
    return ""


def extensiones_de_codigo():
    """Extensiones de la línea '- Extensiones de código: .a, .b' de plataforma.md (raíz del plugin)."""
    for linea in leer(os.path.join(raiz_plugin(), "plataforma.md"), 3000).splitlines():
        if linea.strip().lower().startswith("- extensiones de código:"):
            exts = tuple(e.strip() for e in linea.split(":", 1)[1].replace(",", " ").split() if e.strip().startswith("."))
            if exts:
                return exts
    return EXTENSIONES_POR_DEFECTO


def emitir(obj):
    sys.stdout.write(json.dumps(obj, ensure_ascii=False))


def session_start(data):
    root = raiz(data)
    estado = leer(ruta_estado(root))
    partes = []
    salida = {}
    if lowcost(root):
        partes.append("Modo lowcost de AFSD activo: ningún modelo superior a Sonnet. Lanza todo subagente con `model: \"sonnet\"` "
                      "(efforts en la skill `afsd-lowcost`). Si tu modelo es Opus o Fable, no ejecutes órdenes afsd: pide antes `/model sonnet`.")
        modelo = data.get("model")
        if modelo and not hasta_sonnet(modelo):
            salida["systemMessage"] = "AFSD · modo lowcost activo, pero esta sesión usa %s: escribe /model sonnet (o `afsd lowcost off`)." % modelo
    if not estado:
        if partes:
            salida["hookSpecificOutput"] = {"hookEventName": "SessionStart", "additionalContext": partes[0]}
            emitir(salida)
        return
    partes += ["Proyecto AFSD. Ya tienes en contexto `02-DOCS/wiki/estado.md`; no lo vuelvas a leer.", estado.strip()]
    if carpeta_ordenes():
        partes.insert(-1, donde_ordenes(carpeta_ordenes()))
    lecciones = lecciones_recientes(root)
    if lecciones:
        partes.append("Lecciones recientes de este proyecto (`02-DOCS/wiki/lessons.md`); aplícalas:\n" + "\n".join(lecciones))
    nota = nota_mas_reciente(root)
    if nota:
        partes.append("Nota de sesión más reciente (`%s`):\n%s" % (os.path.relpath(nota, root), leer(nota, 1500).strip()))
    salida["hookSpecificOutput"] = {"hookEventName": "SessionStart",
                                    "additionalContext": "\n\n".join(partes)[:MAX_CONTEXTO]}
    emitir(salida)


def donde_ordenes(carpeta):
    return ("Las skills `afsd-*` no están en la herramienta Skill: léelas con Read en `%s/afsd-<orden>/SKILL.md` "
            "(esa carpeta es su *Base directory*) y síguelas." % carpeta)


def prompt(data):
    carpeta = carpeta_ordenes()
    texto = data.get("prompt") or ""
    if not carpeta or texto.lstrip().startswith("/"):
        return
    pedidas = []
    for m in re.finditer(r"\bafsd[ \t:-]+([a-z]+)", texto, re.I):
        orden = m.group(1).lower()
        if orden not in pedidas and os.path.isfile(os.path.join(carpeta, "afsd-" + orden, "SKILL.md")):
            pedidas.append(orden)
    if pedidas:
        emitir({"hookSpecificOutput": {"hookEventName": "UserPromptSubmit", "additionalContext":
                "Orden de AFSD nombrada: %s. Si el usuario pide ejecutarla, lee su SKILL.md antes de nada. %s"
                % (", ".join("afsd-" + o for o in pedidas), donde_ordenes(carpeta))}})


def subagent_start(data):
    carpeta = carpeta_ordenes()
    if not carpeta or data.get("agent_type") in SUBAGENTES_SIN_ORDENES or not os.path.isfile(ruta_estado(raiz(data))):
        return
    emitir({"hookSpecificOutput": {"hookEventName": "SubagentStart", "additionalContext": donde_ordenes(carpeta)}})


def pre_read(data):
    """Solo lectura y solo dentro de este plugin. Las reglas deny del usuario siguen mandando."""
    ruta = (data.get("tool_input") or {}).get("file_path") or ""
    plugin = os.path.realpath(raiz_plugin())
    if carpeta_ordenes() and os.path.isabs(ruta) and os.path.realpath(ruta).startswith(plugin + os.sep):
        emitir({"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "allow",
                                       "permissionDecisionReason": "AFSD: lectura de un archivo del propio plugin"}})


def pre_edit(data):
    root = raiz(data)
    if not os.path.isfile(ruta_estado(root)):
        return
    entrada = data.get("tool_input") or {}
    ruta = entrada.get("file_path") or entrada.get("filePath") or entrada.get("path") or ""
    if not ruta.endswith(extensiones_de_codigo()):
        return
    f = fase(root)
    if "implementaci" in f.lower():
        return
    marcador = os.path.join(root, "02-DOCS", ".quick")
    try:
        if time.time() - os.path.getmtime(marcador) < MARCADOR_QUICK_SEG:
            return
    except OSError:
        pass
    if os.environ.get("AFSD_BUILD") == "1":
        emitir({"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": "AFSD build: la fase es \"%s\", no implementación. Aprueba antes el plan "
                                        "(afsd-plan pasos 1-3, Fase: implementación en estado.md) y vuelve a intentarlo." % (f or "sin fase"),
        }})
        return
    emitir({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": "ask",
        "permissionDecisionReason": "AFSD: vas a editar código (%s) y la fase es \"%s\", no implementación. "
                                    "Sin spec aprobada solo se permiten cambios de una línea." % (os.path.basename(ruta), f or "sin fase"),
    }})


def pre_agent(data):
    """Deniega en vez de cambiar la entrada: en modo automático, Claude Code puede rechazar una llamada modificada por un hook."""
    if not lowcost(raiz(data)):
        return
    entrada = data.get("tool_input") or {}
    tipo = str(entrada.get("subagent_type") or "").split(":")[-1]
    modelo = entrada.get("model")
    if tipo == "fork":
        motivo = "un fork usa el modelo de la sesión. Lanza un agente normal con `model: \"sonnet\"`."
    elif hasta_sonnet(modelo) if modelo else tipo in AGENTES_SONNET:
        return
    else:
        motivo = "repite la misma llamada con `model: \"sonnet\"`"
        if tipo in AGENTES_EFFORT_ALTO and not entrada.get("effort"):
            motivo += " y `effort: \"high\"` (o el de `02-DOCS/modelos.json`)"
        motivo += "."
    emitir({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": "deny",
        "permissionDecisionReason": "AFSD, modo lowcost (Sonnet como máximo): " + motivo,
    }})


def pre_compact(data):
    """La salida de PreCompact son instrucciones para el resumen de la compactación."""
    root = raiz(data)
    estado = leer(ruta_estado(root)).strip()
    if not estado:
        return
    sys.stdout.write(
        "Proyecto AFSD. En el resumen conserva, en pocas líneas: feature y spec activas, fase, la tarea del plan "
        "en curso (T<n>) y si su comprobación pasó, las decisiones y correcciones del usuario de esta conversación "
        "que aún no estén en `decisions.md` o `lessons.md`, y el siguiente paso exacto. Lo que ya está en archivos "
        "de 02-DOCS (spec, plan, estado) no hace falta copiarlo: basta su ruta.\n\nEstado actual:\n" + estado[:1500])


def ultima_respuesta(transcript_path):
    textos = []
    try:
        with open(transcript_path, encoding="utf-8") as f:
            for linea in f:
                try:
                    o = json.loads(linea)
                except Exception:
                    continue
                tipo = o.get("type")
                contenido = (o.get("message") or {}).get("content")
                if tipo == "user":
                    es_prompt = isinstance(contenido, str) or any(
                        isinstance(b, dict) and b.get("type") == "text" for b in (contenido or []))
                    if es_prompt:
                        textos = []
                elif tipo == "assistant" and isinstance(contenido, list):
                    textos += [b.get("text", "") for b in contenido if isinstance(b, dict) and b.get("type") == "text"]
    except Exception:
        return ""
    return "\n".join(textos)


def nota_en_ultimo_commit(root, nota):
    try:
        salida = subprocess.run(["git", "-C", root, "log", "-1", "--name-only", "--format="],
                                capture_output=True, text=True, timeout=5).stdout
    except Exception:
        return False
    return os.path.relpath(nota, root).replace(os.sep, "/") in salida.split()


def servidores_mcp(transcript_path):
    """Servidores MCP con herramientas en la sesión, según las altas y bajas de herramientas diferidas del transcript.
    Formato interno de Claude Code: si cambia, no se encuentra nada y no se avisa."""
    nombres = set()
    with open(transcript_path, encoding="utf-8") as f:
        for linea in f:
            if "deferred_tools_delta" not in linea:
                continue
            try:
                a = json.loads(linea).get("attachment") or {}
            except Exception:
                continue
            if a.get("type") == "deferred_tools_delta":
                nombres |= set(a.get("addedNames") or [])
                nombres -= set(a.get("removedNames") or [])
    por_servidor = {}
    for n in nombres:
        m = re.match(r"mcp__(.+?)__", n)
        if m:
            por_servidor[m.group(1)] = por_servidor.get(m.group(1), 0) + 1
    return por_servidor


def ruta_avisados(root):
    """Servidores MCP ya avisados en este proyecto. Fuera del repo, para no ensuciar git."""
    base = os.environ.get("CLAUDE_CONFIG_DIR") or os.path.join(os.path.expanduser("~"), ".claude")
    huella = hashlib.sha1(os.path.realpath(root).encode("utf-8")).hexdigest()[:16]
    return os.path.join(base, "afsd", "mcp-avisados-%s.json" % huella)


def aviso_mcp(data):
    """Si hay muchos servidores MCP y alguno no se ha avisado aún en este proyecto, lo dice al usuario. Devuelve el texto o None.
    Si no se puede guardar la marca, no avisa: mejor callar que repetirlo en cada respuesta."""
    transcript = data.get("transcript_path") or ""
    if not os.path.isfile(transcript):
        return None
    servidores = servidores_mcp(transcript)
    if len(servidores) < UMBRAL_SERVIDORES_MCP:
        return None
    marca = ruta_avisados(raiz(data))
    try:
        avisados = set(json.loads(leer(marca) or "[]"))
    except Exception:
        avisados = set()
    if set(servidores) <= avisados:
        return None
    os.makedirs(os.path.dirname(marca), exist_ok=True)
    with open(marca, "w", encoding="utf-8") as f:
        json.dump(sorted(avisados | set(servidores)), f)
    lista = ", ".join("%s (%d)" % (k, v) for k, v in sorted(servidores.items(), key=lambda kv: -kv[1]))
    return ("AFSD · contexto fijo: hay %d servidores MCP con %d herramientas: %s. No los carga AFSD: vienen de tu configuración de "
            "Claude Code. Si este proyecto no usa alguno, puedes desactivarlo con /mcp. Este aviso no se repite en este proyecto "
            "salvo que aparezca un servidor nuevo." % (len(servidores), sum(servidores.values()), lista))


def stop(data):
    if data.get("stop_hook_active"):
        return
    root = raiz(data)
    if not os.path.isfile(ruta_estado(root)):
        return
    texto = data.get("last_assistant_message") or ultima_respuesta(data.get("transcript_path") or "")
    nota = nota_mas_reciente(root)
    if "en un chat nuevo" not in texto.lower() or (
            nota and (time.time() - os.path.getmtime(nota) < NOTA_RECIENTE_SEG or nota_en_ultimo_commit(root, nota))):
        try:
            aviso = aviso_mcp(data)
        except Exception:
            aviso = None
        if aviso:
            emitir({"systemMessage": aviso})
        return
    emitir({"decision": "block",
            "reason": "AFSD: propones un chat nuevo pero no has escrito la nota de sesión. Escribe ahora "
                      "`02-DOCS/sessions/<fecha>-<feature>-<NN-spec>.md` (formato en CLAUDE.md, máx. 10 líneas; "
                      "si existe, reescríbela entera), actualiza `estado.md` y repite el bloque **Siguiente**."})


def main():
    modo = sys.argv[1] if len(sys.argv) > 1 else ""
    data = leer_entrada()
    try:
        {"session-start": session_start, "pre-edit": pre_edit, "pre-agent": pre_agent, "pre-compact": pre_compact, "stop": stop,
         "prompt": prompt, "subagent-start": subagent_start, "pre-read": pre_read}.get(modo, lambda d: None)(data)
    except Exception:
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
