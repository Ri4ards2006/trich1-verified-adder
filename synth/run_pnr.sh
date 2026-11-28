#!/bin/sh
# run_pnr.sh -- synth + nextpnr-himbaechel (GW1NR-9C, Tang Nano 9K) -> post-route Fmax estimate
# usage: SEED=<n> run_pnr.sh <name> <yosys-defines> <synth-opts> <rtl files...>
# Only the Fmax reported AFTER routing is used; "NONE" if nextpnr finds no timing paths.
cd "$(dirname "$0")/.." || exit 1
NAME=$1; DEFS=$2; SOPTS=$3; shift 3
SEED=${SEED:-1}
mkdir -p results/pnr
yowasp-yosys -q -p "read_verilog $DEFS $* rtl/bench.v; synth_gowin -top bench $SOPTS -json results/pnr/$NAME.json" > /dev/null 2>&1 || { echo "$NAME,$SEED,SYNTHFAIL"; exit 1; }
yowasp-nextpnr-himbaechel-gowin --json results/pnr/$NAME.json --write results/pnr/${NAME}_pnr.json \
   --device GW1NR-LV9QN88PC6/I5 --vopt family=GW1N-9C --vopt cst=synth/tangnano9k.cst \
   --freq 27 --seed "$SEED" > results/pnr/$NAME.s$SEED.log 2>&1 || { echo "$NAME,$SEED,PNRFAIL"; exit 1; }
POST=$(awk '/Routing complete/{r=1} r && /Max frequency for clock/{v=$0} r && /No Fmax available/{v="NONE"} END{print v}' results/pnr/$NAME.s$SEED.log | sed -E 's/.*: ([0-9.]+) MHz.*/\1/')
rm -f results/pnr/$NAME.json results/pnr/${NAME}_pnr.json
echo "$NAME,$SEED,${POST:-NONE}"
