#!/bin/sh
# build.sh -- one self-test bitstream: build.sh <name> <freq_MHz> <dut_id> "<dut files>" "<extra defines>"
# Tools: YOSYS, NEXTPNR (nextpnr-himbaechel), PACK (gowin_pack) and gowin_pll (Apycula) from PATH.
# Output: out/<name>.fs (bitstream), out/<name>.log, out/<name>.sta.txt, line in out/builds.csv
cd "$(dirname "$0")" || exit 1
NAME=$1; F=$2; DID=$3; FILES=$4; DEFS=$5
mkdir -p out
YOSYS=${YOSYS:-yosys}; NEXTPNR=${NEXTPNR:-nextpnr-himbaechel}; PACK=${PACK:-gowin_pack}
# -nodsp: keep the decoder constant multiplications out of the DSP blocks. With DSPs the
# bitstreams failed deterministically on silicon (first silicon run, 2026-11-22) although
# the synthesized netlist simulates correctly. Override with SYNTH_OPTS=" " to re-test DSPs.
SYNTH_OPTS=${SYNTH_OPTS:--nodsp}
P=$(gowin_pll -i 27 -o "$F" -d "GW1NR-9 C6/I5" 2>/dev/null)
ID=$(echo "$P" | sed -n 's/.*IDIV_SEL(\([0-9]*\)).*/\1/p'); FB=$(echo "$P" | sed -n 's/.*FBDIV_SEL(\([0-9]*\)).*/\1/p')
OD=$(echo "$P" | sed -n 's/.*ODIV_SEL(\([0-9]*\)).*/\1/p'); FA=$(echo "$P" | sed -n 's/.*Achieved output frequency: *\([0-9.]*\).*/\1/p')
[ -z "$ID" ] && { echo "$NAME,$F,PLLFAIL"; exit 1; }
FK=$(python3 -c "print(round($FA*1000))")
$YOSYS -q -l out/$NAME.ys.log -p "read_verilog -DPLL_IDIV=$ID -DPLL_FBDIV=$FB -DPLL_ODIV=$OD -DF_KHZ=$FK -DDUT_ID=$DID $DEFS bist_top.v uart_tx.v $FILES; synth_gowin -top bist_top $SYNTH_OPTS -json out/$NAME.json" >/dev/null 2>&1 || { echo "$NAME,$F,SYNTHFAIL"; exit 1; }
$NEXTPNR --json out/$NAME.json --write out/${NAME}_pnr.json --device GW1NR-LV9QN88PC6/I5 \
   --vopt family=GW1N-9C --vopt cst=bist.cst --freq $F --seed 1 --timing-allow-fail \
   --sdf out/$NAME.sdf --report out/$NAME.rep.json > out/$NAME.log 2>&1 || { echo "$NAME,$F,PNRFAIL"; tail -3 out/$NAME.log; exit 1; }
$PACK -d GW1N-9C -o out/$NAME.fs out/${NAME}_pnr.json > out/$NAME.pack.log 2>&1 || { echo "$NAME,$F,PACKFAIL"; exit 1; }
STA=$(python3 -I ../scripts/sdf_sta.py out/$NAME.sdf --clock clk_t out/${NAME}_pnr.json --top 3 --json out/$NAME.sta.json | tail -1)
FS=$(echo "$STA" | sed -E 's/.*fmax=([0-9.]+) MHz.*/\1/')
NP=$(grep "Max frequency for clock" out/$NAME.log | grep -i "clk_t" | tail -1 | sed -E "s/.*: ([0-9.]+) MHz.*/\1/")
echo "$NAME,$F,$FA,$ID,$FB,$OD,$DID,$FS,${NP:-none}" | tee -a out/builds.csv
gzip -f out/$NAME.sdf; rm -f out/$NAME.json out/${NAME}_pnr.json.gz; gzip -f out/${NAME}_pnr.json
