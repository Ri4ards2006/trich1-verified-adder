#!/usr/bin/env python3
"""sdf_sta.py -- minimal static timing analysis on a nextpnr SDF (single clock, ideal clock tree).

Why: nextpnr-himbaechel-gowin reports no post-route timing paths as soon as an ALU SUM
output drives further logic (see results/sta_debug/mini.v). Its SDF still contains the
routed interconnect delays and the ALU/LUT4/MUX/DFF arcs, so we compute the critical
register-to-register path ourselves and validate the result against nextpnr on designs
where nextpnr does report Fmax.

Model: worst (max) corner of every SDF triple, as nextpnr uses. LUT1-3 and route-through
LUT4 cells carry no IOPATH in the SDF (and nextpnr's own analysis drops paths through them);
each used input gets the LUT4 arc of the same physical input pin found in the same file
(--lutk pin, default), or the slowest/fastest LUT4 arc (--lutk max/min) as bounds.
Endpoints = every flop input with a SETUP check (D, CE, RESET, SET); startpoint = flop Q (CLK->Q); ideal clock tree.

usage: sdf_sta.py design.sdf [--clock NETSUBSTR routed.json] [--corner min|typ|max] [--lutk pin|max|min] [--json out.json] [--top N]
"""
import json, re, sys
from collections import defaultdict

TRIPLE = re.compile(r'\(([-0-9.]*):([-0-9.]*):([-0-9.]*)\)')

CORNER = 3  # 1 = min, 2 = typ, 3 = max (set via --corner)
LUT4_FALLBACK_PS = {'I0': 1031.0, 'I1': 1098.0, 'I2': 822.0, 'I3': 625.0}
LUTK = 'pin'  # LUT1-3 / route-through LUT4 model: 'pin' = LUT4 arc of the same input pin (default), 'max'/'min' = slowest/fastest LUT4 arc

def worst(s):
    vals = [float(m.group(CORNER)) for m in TRIPLE.finditer(s) if m.group(CORNER) != '']
    return max(vals) if vals else 0.0

def parse(path):
    txt = open(path).read()
    head, *blocks = txt.split('\n  (CELL\n')
    cells, nets = {}, []
    for b in [head] + blocks:
        mt = re.search(r'CELLTYPE "([^"]+)"', b)
        mi = re.search(r'\(INSTANCE ([^)]*)\)', b)
        if not mt or not mi:
            continue
        typ, inst = mt.group(1), mi.group(1).strip()
        if typ == 'top' or inst == '':
            for m in re.finditer(r'\(INTERCONNECT (\S+) (\S+) ([^\n]*)\)', b):
                nets.append((m.group(1), m.group(2), worst(m.group(3))))
            continue
        arcs = [(m.group(1), m.group(2), worst(m.group(3)))
                for m in re.finditer(r'\(IOPATH (\S+) (\S+) ([^\n]*)\)', b)]
        setup = {}
        for m in re.finditer(r'\(SETUPHOLD \(\w+edge (\w+)\) \(posedge CLK\) (\([^)]*\))', b):
            setup[m.group(1)] = max(setup.get(m.group(1), 0.0), worst(m.group(2)))
        cells[inst] = dict(type=typ, arcs=arcs, setup=setup)
    return cells, nets

def split_pin(p):
    i = p.rfind('/')
    return p[:i], p[i + 1:]

CLKSET = None  # optional set of flop instances (one clock domain) to restrict start/end points


def flops_on_clock(netlist_json, clk_substr):
    """Instances of flops whose CLK pin is driven by a net whose name contains clk_substr."""
    d = json.load(open(netlist_json))
    top = [m for m in d['modules'].values() if m.get('attributes', {}).get('top')] or list(d['modules'].values())
    m = top[0]
    names = defaultdict(set)
    for nm, info in m.get('netnames', {}).items():
        for b in info['bits']:
            names[b].add(nm)
    out = set()
    for cname, c in m['cells'].items():
        if c['type'].startswith('DFF') and 'CLK' in c.get('connections', {}):
            bit = c['connections']['CLK'][0]
            if any(clk_substr in n for n in names.get(bit, ())):
                out.add(cname)
    return out


def analyse(path, top=1):
    cells, nets = parse(path)
    keep = None
    if CLKSET is not None:
        keep = {i for i in cells if i.replace('\\', '') in CLKSET}
    pin_d = defaultdict(float)
    for c in cells.values():
        if c['type'] == 'LUT4':
            for f, t, d in c['arcs']:
                if t == 'F':
                    pin_d[f] = max(pin_d[f], d)
    if not pin_d:
        # design without any timed LUT4: fall back to the GW1N-9C LUT4 arcs (max corner, ps) as
        # written by nextpnr-himbaechel-gowin 0.11 -- conservative for the min/typ corners
        pin_d.update(LUT4_FALLBACK_PS)
        print('note: no timed LUT4 in the SDF, using built-in LUT4 arcs', file=sys.stderr)
    lut4_in = list(pin_d.values())
    lut_d = (min if LUTK == 'min' else max)(lut4_in)
    used_inputs = defaultdict(set)
    succ = defaultdict(list)
    for src, dst, d in nets:
        succ[src].append((dst, d))
        inst, pin = split_pin(dst)
        used_inputs[inst].add(pin)
    modeled = 0
    for inst, c in cells.items():
        for f, t, d in c['arcs']:
            if c['type'].startswith('DFF'):
                continue   # flops: Q is a startpoint; CLK->Q and async set/reset arcs are not data paths
            succ[f'{inst}/{f}'].append((f'{inst}/{t}', d))
        if c['type'] in ('LUT1', 'LUT2', 'LUT3', 'LUT4') and not c['arcs']:
            modeled += 1
            for pin in used_inputs[inst]:
                if pin.startswith('I'):
                    d = pin_d.get(pin, lut_d) if LUTK == 'pin' else lut_d
                    succ[f'{inst}/{pin}'].append((f'{inst}/F', d))
    # longest path from every DFF Q (arrival = CLK->Q)
    arrival, pred = {}, {}
    starts = []
    for inst, c in cells.items():
        if c['type'].startswith('DFF') and (keep is None or inst in keep):
            tcq = max([d for f, t, d in c['arcs'] if f == 'CLK' and t == 'Q'] or [0.0])
            arrival[f'{inst}/Q'] = tcq
            starts.append(f'{inst}/Q')
    # topological order over the reachable combinational graph (Kahn)
    indeg = defaultdict(int)
    nodes = set(starts)
    stack = list(starts)
    while stack:
        u = stack.pop()
        for v, _ in succ.get(u, ()):
            if v not in nodes:
                nodes.add(v)
                stack.append(v)
    for u in nodes:
        for v, _ in succ.get(u, ()):
            indeg[v] += 1
    order = [u for u in nodes if indeg[u] == 0]
    i = 0
    while i < len(order):
        u = order[i]; i += 1
        ui, up = split_pin(u)
        if up in cells.get(ui, {}).get('setup', {}):
            continue  # paths end at register data/control inputs (D, CE, RESET, SET, ...)
        for v, d in succ.get(u, ()):
            t = arrival.get(u, float('-inf')) + d
            if t > arrival.get(v, float('-inf')):
                arrival[v], pred[v] = t, u
            indeg[v] -= 1
            if indeg[v] == 0:
                order.append(v)
    loops = len(nodes) - len(order)
    ends = []
    for inst, c in cells.items():
        if keep is not None and inst not in keep:
            continue
        for pin, su in c['setup'].items():
            if f'{inst}/{pin}' in arrival:
                ends.append((arrival[f'{inst}/{pin}'] + su, f'{inst}/{pin}'))
    ends.sort(reverse=True)
    res = []
    for tot, e in ends[:top]:
        p, u = [], e
        while u in pred:
            p.append(u); u = pred[u]
        p.append(u)
        res.append(dict(delay_ps=tot, fmax_mhz=1e6 / tot, endpoint=e, startpoint=u, path=p[::-1]))
    return dict(worst=res, lut_model_ps=lut_d, modeled_luts=modeled, loops=loops, cells=len(cells))



def check_report(sdf_path, report_path):
    """Re-evaluate nextpnr's reported critical path on the SDF graph; returns (nextpnr_ps, sdf_ps)."""
    cells, nets = parse(sdf_path)
    norm = lambda s: s.replace('\\', '')
    edge = {}
    for src, dst, d in nets:
        edge[(norm(src), norm(dst))] = d
    for inst, c in cells.items():
        for f, t, d in c['arcs']:
            edge[(norm(f'{inst}/{f}'), norm(f'{inst}/{t}'))] = d
    rep = json.load(open(report_path))
    cps = rep.get('critical_paths', [])
    if not cps:
        return None
    tot_np, tot_sdf = 0.0, 0.0
    for seg in cps[0]['path']:
        tot_np += seg['delay'] * 1000.0
        a = f"{seg['from']['cell']}/{seg['from']['port']}"
        b = f"{seg['to']['cell']}/{seg['to']['port']}"
        if seg['type'] == 'clk-to-q':
            c = cells.get(seg['from']['cell'].replace('$', '\\$'), cells.get(seg['from']['cell']))
            tot_sdf += max([d for f, t, d in (c or {}).get('arcs', []) if f == 'CLK'] or [0.0])
        elif seg['type'] == 'setup':
            c = cells.get(seg['to']['cell'].replace('$', '\\$'), cells.get(seg['to']['cell']))
            tot_sdf += (c or {}).get('setup', {}).get(seg['to']['port'], float('nan'))
        else:
            tot_sdf += edge.get((norm(a), norm(b)), float('nan'))
    return tot_np, tot_sdf


if __name__ == '__main__':
    a = sys.argv[1:]
    if '--clock' in a:   # --clock NETSUBSTR ROUTED.json : restrict to one clock domain
        i = a.index('--clock'); CLKSET = flops_on_clock(a[i + 2], a[i + 1])
        print(f'{len(CLKSET)} flops on clock nets matching {a[i+1]!r}')
    if '--lutk' in a:
        LUTK = a[a.index('--lutk') + 1]
    if '--corner' in a:
        CORNER = {'min': 1, 'typ': 2, 'max': 3}[a[a.index('--corner') + 1]]
    top = int(a[a.index('--top') + 1]) if '--top' in a else 1
    r = analyse(a[0], top)
    w = r['worst'][0]
    print(f"{a[0]}: fmax={w['fmax_mhz']:.2f} MHz  delay={w['delay_ps']:.0f} ps  "
          f"start={w['startpoint'][:40]}  end={w['endpoint'][:40]}  hops={len(w['path'])}  "
          f"lut_model={r['lut_model_ps']:.0f} ps  modeled_luts={r['modeled_luts']}  loops={r['loops']}")
    if '--check' in a:
        res = check_report(a[0], a[a.index('--check') + 1])
        print('nextpnr critical path re-evaluated on SDF graph:', 'n/a' if res is None else f'nextpnr {res[0]:.0f} ps, sdf {res[1]:.0f} ps, diff {res[1]-res[0]:+.0f} ps')
    if '--json' in a:
        json.dump(r, open(a[a.index('--json') + 1], 'w'), indent=1)

