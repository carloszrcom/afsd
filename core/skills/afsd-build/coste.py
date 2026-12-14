#!/usr/bin/env python3
"""Coste real de /afsd:build por spec y por papel, leído de los registros de los agentes.
Uso, desde la raíz del proyecto:  python3 <carpeta de esta skill>/coste.py [--md] [--ultimas N]
Solo lee (~/.claude/projects/<proyecto>/*/subagents/workflows). Precio de API aproximado (US$/M):
sirve para comparar specs, papeles y efforts, no es una factura (con suscripción, léelo como proporción)."""
import glob, json, os, re, sys
from collections import defaultdict
from datetime import datetime

# entrada, salida, lectura de caché, escritura de caché
PRECIO = {'opus': (4, 20, .20, 5), 'sonnet': (2, 10, .10, 2.5), 'haiku': (.1, .5, .01, .125), 'fable': (8, 40, .20, 10)}

def ts(e):
    t = e.get('timestamp')
    try: return datetime.fromisoformat(t.replace('Z', '+00:00')).timestamp() if t else None
    except Exception: return None

def main():
    md = '--md' in sys.argv
    ultimas = int(sys.argv[sys.argv.index('--ultimas') + 1]) if '--ultimas' in sys.argv else 0
    raiz = os.path.expanduser('~/.claude/projects/' + re.sub(r'[^A-Za-z0-9]', '-', os.getcwd()))
    metas = glob.glob(raiz + '/*/subagents/workflows/*/agent-*.meta.json')
    if not metas: sys.exit(f'sin registros de /afsd:build en {raiz}')
    spec = defaultdict(lambda: {'$': 0., 'agentes': 0, 'turnos': 0, 'ini': None, 'fin': None, 'esc': 0})
    papel = defaultdict(lambda: {'$': 0., 'agentes': 0, 'turnos': 0, 'salida': 0})
    for m in metas:
        meta = json.load(open(m))
        d = meta.get('description', '')
        if ' · ' not in d: continue
        sid, fase = d.split(' · ', 1)
        ef = re.search(r'\[(low|medium|high|xhigh|max)\]', d)
        fase = re.sub(r'\s*(\d|\[).*', '', fase).strip() + (' alta' if '(alta)' in d else '')
        mod = meta.get('model') or 'opus'
        p = PRECIO.get(mod, PRECIO['opus'])
        cost = turnos = salida = 0
        t0 = t1 = None
        try: lineas = open(m[:-len('.meta.json')] + '.jsonl')
        except OSError: continue
        for l in lineas:
            try: e = json.loads(l)
            except ValueError: continue
            t = ts(e)
            if t: t0, t1 = min(t0 or t, t), max(t1 or t, t)
            msg = e.get('message')
            u = msg.get('usage') if e.get('type') == 'assistant' and isinstance(msg, dict) else None
            if not u: continue
            turnos += 1; salida += u.get('output_tokens', 0)
            cost += (u.get('input_tokens', 0) * p[0] + u.get('output_tokens', 0) * p[1]
                     + u.get('cache_read_input_tokens', 0) * p[2] + u.get('cache_creation_input_tokens', 0) * p[3]) / 1e6
        s = spec[sid]; s['$'] += cost; s['agentes'] += 1; s['turnos'] += turnos
        if 'arreglo' in fase or 'revisión' in fase: s['esc'] += 1
        if t0: s['ini'] = min(s['ini'] or t0, t0); s['fin'] = max(s['fin'] or t1, t1)
        k = f'{fase} · {mod}' + (f'/{ef.group(1)}' if ef else '')
        q = papel[k]; q['$'] += cost; q['agentes'] += 1; q['turnos'] += turnos; q['salida'] += salida
    filas = sorted(spec.items(), key=lambda x: x[1]['ini'] or 0)
    if ultimas: filas = filas[-ultimas:]
    total = sum(s['$'] for _, s in filas)
    sep = '|' if md else ' '
    print(f'# Coste real por spec (aprox., US$ de API)\n')
    print('| spec | US$ | minutos | agentes | turnos | revisiones+arreglos |\n|---|---|---|---|---|---|' if md else 'spec  US$  min  agentes  turnos  rev+arr')
    for sid, s in filas:
        mins = round((s['fin'] - s['ini']) / 60) if s['ini'] else '-'
        print(f"| {sid} | {s['$']:.2f} | {mins} | {s['agentes']} | {s['turnos']} | {s['esc']} |" if md
              else f"{sid}  {s['$']:.2f}  {mins}  {s['agentes']}  {s['turnos']}  {s['esc']}")
    print(f'\nTotal {total:.2f} US$ en {len(filas)} spec(s) · media {total / max(len(filas), 1):.2f} por spec\n')
    print('| papel · modelo | US$ | agentes | turnos/agente | salida/agente |\n|---|---|---|---|---|' if md else 'papel  US$  agentes  turnos/agente  salida/agente')
    for k, q in sorted(papel.items(), key=lambda x: -x[1]['$']):
        n = max(q['agentes'], 1)
        print(f"| {k} | {q['$']:.2f} | {q['agentes']} | {q['turnos'] // n} | {q['salida'] // n} |" if md
              else f"{k}  {q['$']:.2f}  {q['agentes']}  {q['turnos'] // n}  {q['salida'] // n}")

if __name__ == '__main__':
    main()
