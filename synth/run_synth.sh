#!/bin/sh
# run_synth.sh -- Yosys synth_gowin resource counts for reference variants (DUT only, no P&R)
# Output: results/stat_<name>.json and results/synth_summary.csv (LUT = sum LUT1..4)
cd "$(dirname "$0")/.." || exit 1
Y=${YOSYS:-yowasp-yosys}
run() { # name top extra_opts files...
  NAME=$1; TOP=$2; OPTS=$3; shift 3
  $Y -q -l results/synth_$NAME.log -p "read_verilog $*; synth_gowin -top $TOP $OPTS; tee -q -o results/stat_$NAME.json stat -json" >/dev/null 2>&1 \
    && echo "ok   $NAME" || echo "FAIL $NAME"
}
run tfa_cell       tfa  ""           rtl/tfa.v
run tfa_tbl        tfa  ""           rtl/tfa_tbl.v
run tadd9          tadd ""           rtl/tfa.v rtl/tadd.v
run tadd9_noflat   tadd "-noflatten" rtl/tfa.v rtl/tadd.v
run tadd_tbl       tadd ""           rtl/tfa_tbl.v rtl/tadd.v
run tadd_tbl_noflat tadd "-noflatten" rtl/tfa_tbl.v rtl/tadd.v
run tsub9          tsub ""           rtl/tfa.v rtl/tadd.v
run badd15_alu     badd ""           rtl/badd.v
run badd15_lut     badd "-noalu"     rtl/badd.v
run bsub15_alu     bsub ""           rtl/badd.v
run bsub15_lut     bsub "-noalu"     rtl/badd.v
python3 - <<'PY'
import json, glob, os
rows = ["variant,LUT,ALU,MUX2,cells"]
for f in sorted(glob.glob('results/stat_*.json')):
    d = json.load(open(f)); c = d['design']['num_cells_by_type']
    lut = sum(v for k, v in c.items() if k in ('LUT1', 'LUT2', 'LUT3', 'LUT4'))
    mux = sum(v for k, v in c.items() if k.startswith('MUX2_LUT'))
    rows.append(f"{os.path.basename(f)[5:-5]},{lut},{c.get('ALU', 0)},{mux},\"{c}\"")
open('results/synth_summary.csv', 'w').write("\n".join(rows) + "\n")
print("\n".join(r.split(',"')[0] for r in rows))
PY
