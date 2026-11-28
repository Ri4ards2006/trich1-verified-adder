#!/usr/bin/env python3
"""timing_table.py -- (re)compute results/<dir>/timing.csv from the stored routed SDFs and nextpnr logs.
usage: timing_table.py results/sweep2"""
import csv, glob, gzip, os, re, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdf_sta as S

if len(sys.argv) != 2 or not os.path.isdir(sys.argv[1]):
    sys.exit(__doc__)
d = sys.argv[1]
rows = []
for f in sorted(glob.glob(os.path.join(d, 'pnr_*.sdf.gz'))):
    base = f[:-len('.sdf.gz')]
    m = re.match(r'pnr_(.+)_n(\d+)_s(\d+)$', os.path.basename(base))
    v, n, seed = m.group(1), int(m.group(2)), int(m.group(3))
    log = open(base + '.log').read()
    post = log[log.find('Routing complete'):]
    mm = re.findall(r"Max frequency for clock '[^']*': ([0-9.]+) MHz", post)
    np_f = mm[-1] if mm else ('NONE' if 'No Fmax available' in post else 'FAIL')
    with tempfile.NamedTemporaryFile('w', suffix='.sdf', delete=False) as t:
        t.write(gzip.open(f, 'rt').read()); tmp = t.name
    res = {}
    for model in ('pin', 'min', 'max'):
        S.LUTK = model
        res[model] = S.analyse(tmp)['worst'][0]['fmax_mhz']
    S.LUTK = 'pin'
    chk = S.check_report(tmp, base + '.rep.json')
    os.unlink(tmp)
    rows.append(dict(variant=v, n=n, seed=seed, fmax_nextpnr_mhz=np_f,
                     fmax_sdfsta_mhz=f"{res['pin']:.2f}", fmax_sdfsta_lutmin_mhz=f"{res['min']:.2f}",
                     fmax_sdfsta_lutmax_mhz=f"{res['max']:.2f}",
                     check_diff_ps='na' if chk is None else f"{chk[1]-chk[0]:+.0f}"))
rows.sort(key=lambda r: (r['variant'], r['n'], r['seed']))
with open(os.path.join(d, 'timing.csv'), 'w', newline='') as fo:
    w = csv.DictWriter(fo, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
print(f'{len(rows)} runs written to {d}/timing.csv')
