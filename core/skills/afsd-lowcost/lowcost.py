#!/usr/bin/env python3
"""Modo lowcost de AFSD: ningún modelo superior a Sonnet en este proyecto.
Uso, desde la raíz del proyecto:  python3 <carpeta de esta skill>/lowcost.py on|off|estado

on     crea la marca .claude/afsd-lowcost.json (la leen el hook, las skills y /afsd:build) y limita los modelos en
       .claude/settings.local.json (model y availableModels), sin tocar lo demás. La marca guarda los valores anteriores.
off    los restaura y borra la marca.
Los dos archivos son locales: si hay git, se añaden a .git/info/exclude (/afsd:build exige el árbol limpio)."""
import json
import os
import subprocess
import sys

MARCA = '.claude/afsd-lowcost.json'
AJUSTES = '.claude/settings.local.json'
TOPE = {'model': 'sonnet', 'availableModels': ['sonnet', 'haiku']}


def leer(ruta):
    if not os.path.exists(ruta):
        return {}
    try:
        with open(ruta, encoding='utf-8') as f:
            d = json.loads(f.read() or '{}')
    except ValueError:
        d = None
    if not isinstance(d, dict):
        sys.exit(f'{ruta} no es un objeto JSON válido: arréglalo y repite (no se ha cambiado nada)')
    return d


def escribir(ruta, d):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    with open(ruta, 'w', encoding='utf-8') as f:
        json.dump(d, f, ensure_ascii=False, indent=2)
        f.write('\n')


def git(*args):
    try:
        return subprocess.run(['git', *args], capture_output=True, text=True)
    except OSError:
        return None


def ignorar(ruta):
    r = git('check-ignore', '-q', ruta)
    if r is None or r.returncode != 1:  # 0 = ya ignorado; otro = sin git
        return
    excl = git('rev-parse', '--git-path', 'info/exclude').stdout.strip()
    prefijo = git('rev-parse', '--show-prefix').stdout.strip()
    os.makedirs(os.path.dirname(excl), exist_ok=True)
    previo = open(excl, encoding='utf-8').read() if os.path.exists(excl) else ''
    with open(excl, 'a', encoding='utf-8') as f:
        f.write(('' if not previo or previo.endswith('\n') else '\n') + f'/{prefijo}{ruta}\n')


def on():
    ajustes = leer(AJUSTES)
    if not os.path.exists(MARCA):
        escribir(MARCA, {'antes': {k: ajustes[k] for k in TOPE if k in ajustes}})
    ajustes.update(TOPE)
    escribir(AJUSTES, ajustes)
    for ruta in (MARCA, AJUSTES):
        ignorar(ruta)
    print('lowcost activado: Sonnet como máximo en sesión, agentes y /afsd:build. En un chat ya abierto con otro modelo: /model sonnet')


def off():
    if not os.path.exists(MARCA):
        print('lowcost ya estaba desactivado')
        return
    antes = leer(MARCA).get('antes') or {}
    ajustes = leer(AJUSTES)
    for k, v in TOPE.items():
        if ajustes.get(k) != v:
            continue  # lo cambió el usuario después: se respeta
        if k in antes:
            ajustes[k] = antes[k]
        else:
            del ajustes[k]
    if ajustes:
        escribir(AJUSTES, ajustes)
    elif os.path.exists(AJUSTES):
        os.remove(AJUSTES)
    os.remove(MARCA)
    print('lowcost desactivado: vuelven los modelos de siempre. Abre un chat nuevo o elige modelo con /model')


def estado():
    print('lowcost: ' + ('activado' if os.path.exists(MARCA) else 'desactivado'))


if __name__ == '__main__':
    orden = sys.argv[1] if len(sys.argv) > 1 else 'estado'
    if orden not in ('on', 'off', 'estado'):
        sys.exit('uso: lowcost.py on|off|estado')
    {'on': on, 'off': off, 'estado': estado}[orden]()
