#!/bin/sh
# sweep2.sh -- resources and timing over trit width n (binary: equal-range width W), 3 seeds.
# Timing: (1) nextpnr post-route Fmax (incomplete: no arcs for LUT1-3 and route-through LUTs),
#         (2) sdf_sta.py on the routed SDF (complete; reproduces nextpnr's own paths to 0 ps).
# Output: results/sweep2/synth.csv, results/sweep2/timing.csv
cd "$(dirname "$0")/.." || exit 1
O=results/sweep2; mkdir -p $O
S=$O/synth.csv; T=$O/timing.csv
echo "variant,n,W,LUT,ALU,MUX2" > $S
echo "variant,n,W,seed,fmax_nextpnr_mhz,fmax_sdfsta_mhz,fmax_sdfsta_lutmin_mhz,fmax_sdfsta_lutmax_mhz,check_diff_ps" > $T
# variant | files | top | param | synth opts | bench defines
VARIANTS="bin_cc|rtl/badd.v|badd|W||-DBINARY
bin_lut|rtl/badd.v|badd|W|-noalu|-DBINARY
ter_tbl|rtl/tfa_tbl.v rtl/tadd.v|tadd|N||
ter_tbl_nf|rtl/tfa_tbl.v rtl/tadd.v|tadd|N|-noflatten|
trich|rtl/trich/ternary_alu.v rtl/trich/tadd_trich.v|tadd|N||
trich_noalu|rtl/trich/ternary_alu.v rtl/trich/tadd_trich.v|tadd|N|-noalu|
dual_cc|rtl/tadd_2cc.v|tadd|N||"
for NW in "3 5" "6 10" "9 15" "12 20" "18 29"; do
  set -- $NW; n=$1; w=$2
  echo "$VARIANTS" | while IFS='|' read v files top par opts defs; do
    [ "$par" = "W" ] && val=$w || val=$n
    yowasp-yosys -q -p "read_verilog $files; chparam -set $par $val $top; synth_gowin -top $top $opts; tee -q -o $O/stat.json stat -json" >/dev/null 2>&1 || { echo "$v,$n,$w,FAIL,," >> $S; continue; }
    python3 -I -c "
import json; c=json.load(open('$O/stat.json'))['design']['num_cells_by_type']
lut=sum(c.get(k,0) for k in ('LUT1','LUT2','LUT3','LUT4')); mux=sum(v for k,v in c.items() if k.startswith('MUX2_LUT'))
print('$v,$n,$w,%d,%d,%d'%(lut,c.get('ALU',0),mux))" >> $S
    yowasp-yosys -q -p "read_verilog -DNTRITS=$n -DWBITS=$w $defs $files rtl/bench.v; synth_gowin -top bench $opts -json $O/b.json" >/dev/null 2>&1 || { echo "$v,$n,$w,-,SYNTHFAIL" >> $T; continue; }
    for seed in 1 2 3; do
      L=$O/pnr_${v}_n${n}_s${seed}
      yowasp-nextpnr-himbaechel-gowin --json $O/b.json --write $O/b_pnr.json --device GW1NR-LV9QN88PC6/I5 \
        --vopt family=GW1N-9C --vopt cst=synth/tangnano9k.cst --freq 27 --seed $seed \
        --sdf $L.sdf --report $L.rep.json > $L.log 2>&1
      f=$(awk '/Routing complete/{r=1} r && /Max frequency for clock/{v=$0} r && /No Fmax available/{v="NONE"} END{print v}' $L.log | sed -E 's/.*: ([0-9.]+) MHz.*/\1/')
      g=$(python3 -I scripts/sdf_sta.py $L.sdf --check $L.rep.json --json $L.sta.json)
      fp=$(echo "$g" | head -1 | sed -E 's/.*fmax=([0-9.]+) MHz.*/\1/')
      chk=$(echo "$g" | grep "diff" | sed -E 's/.*diff ([-+0-9]+) ps.*/\1/')
      fmin=$(python3 -I scripts/sdf_sta.py $L.sdf --lutk min | sed -E 's/.*fmax=([0-9.]+) MHz.*/\1/')
      fmax=$(python3 -I scripts/sdf_sta.py $L.sdf --lutk max | sed -E 's/.*fmax=([0-9.]+) MHz.*/\1/')
      echo "$v,$n,$w,$seed,${f:-FAIL},$fp,$fmin,$fmax,${chk:-na}" >> $T
      gzip -f $L.sdf
    done
  done
  echo "done n=$n"
done
rm -f $O/b.json $O/b_pnr.json $O/stat.json
