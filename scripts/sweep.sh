#!/bin/sh
# sweep.sh -- resource and Fmax scaling over trit width n (and equal-range binary width W)
# Writes results/sweep/synth.csv (DUT only) and results/sweep/pnr.csv (post-route Fmax, 3 seeds)
cd "$(dirname "$0")/.." || exit 1
mkdir -p results/sweep
S=results/sweep/synth.csv; P=results/sweep/pnr.csv
echo "variant,n,W,LUT,ALU,MUX2" > $S; echo "variant,n,W,seed,fmax_mhz" > $P
# variant | files | top | param | synth opts | bench defines
VARIANTS="bin_cc|rtl/badd.v|badd|W||-DBINARY
bin_lut|rtl/badd.v|badd|W|-noalu|-DBINARY
ter_tbl|rtl/tfa_tbl.v rtl/tadd.v|tadd|N||
ter_tbl_nf|rtl/tfa_tbl.v rtl/tadd.v|tadd|N|-noflatten|
ter_arith|rtl/tfa.v rtl/tadd.v|tadd|N||
ter_arith_noalu|rtl/tfa.v rtl/tadd.v|tadd|N|-noalu|
trich|rtl/trich/ternary_alu.v rtl/trich/tadd_trich.v|tadd|N||
trich_noalu|rtl/trich/ternary_alu.v rtl/trich/tadd_trich.v|tadd|N|-noalu|"
PNR_SET="bin_cc bin_lut ter_tbl ter_arith_noalu trich trich_noalu"
for NW in "3 5" "6 10" "9 15" "12 20" "18 29"; do
  set -- $NW; n=$1; w=$2
  echo "$VARIANTS" | while IFS='|' read v files top par opts defs; do
    [ "$par" = "W" ] && val=$w || val=$n
    yowasp-yosys -q -p "read_verilog $files; chparam -set $par $val $top; synth_gowin -top $top $opts; tee -q -o results/sweep/stat.json stat -json" >/dev/null 2>&1 || { echo "$v,$n,$w,FAIL,," >> $S; continue; }
    python3 -c "
import json; c=json.load(open('results/sweep/stat.json'))['design']['num_cells_by_type']
lut=sum(c.get(k,0) for k in ('LUT1','LUT2','LUT3','LUT4')); mux=sum(v for k,v in c.items() if k.startswith('MUX2_LUT'))
print('$v,$n,$w,%d,%d,%d'%(lut,c.get('ALU',0),mux))" >> $S
    case " $PNR_SET " in *" $v "*) ;; *) continue;; esac
    yowasp-yosys -q -p "read_verilog -DNTRITS=$n -DWBITS=$w $defs $files rtl/bench.v; synth_gowin -top bench $opts -json results/sweep/b.json" >/dev/null 2>&1 || { echo "$v,$n,$w,-,SYNTHFAIL" >> $P; continue; }
    for seed in 1 2 3; do
      yowasp-nextpnr-himbaechel-gowin --json results/sweep/b.json --write results/sweep/b_pnr.json --device GW1NR-LV9QN88PC6/I5 \
        --vopt family=GW1N-9C --vopt cst=synth/tangnano9k.cst --freq 27 --seed $seed > results/sweep/pnr_${v}_n${n}_s${seed}.log 2>&1
      f=$(awk '/Routing complete/{r=1} r && /Max frequency for clock/{v=$0} r && /No Fmax available/{v="NONE"} END{print v}' results/sweep/pnr_${v}_n${n}_s${seed}.log | sed -E 's/.*: ([0-9.]+) MHz.*/\1/')
      echo "$v,$n,$w,$seed,${f:-FAIL}" >> $P
    done
  done
  echo "done n=$n"
done
rm -f results/sweep/b.json results/sweep/b_pnr.json results/sweep/stat.json
