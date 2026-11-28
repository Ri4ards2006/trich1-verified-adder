#!/bin/sh
# scale_witness.sh -- compositional check (W1-W3) vs. trit width N
# usage: scale_witness.sh <name> <timeout_s> "<rtl files relative to ref/>" N1 N2 ...
NAME=$1; TO=$2; FILES=$3; shift 3
cd "$(dirname "$0")/../formal" || exit 1
for N in "$@"; do
  D=w_${NAME}_n$N
  { echo "[options]"; echo "mode bmc"; echo "depth 1"; echo; echo "[engines]"; echo "smtbmc z3"; echo; echo "[script]"
    echo "read -formal $(for f in $FILES; do basename $f; done | tr '\n' ' ') tadd_witness.sv"
    echo "chparam -set N $N tadd_witness"; echo "prep -top tadd_witness"; echo; echo "[files]"
    for f in $FILES; do echo "../$f"; done; echo "tadd_witness.sv"; } > $D.sby
  rm -rf $D
  T0=$(date +%s.%N); timeout -k 5 "$TO" yowasp-sby -f $D.sby > $D.log 2>&1; RC=$?; T1=$(date +%s.%N)
  pkill -f "z3 -smt2" 2>/dev/null
  if grep -q "DONE (PASS" $D.log; then R=PASS; elif grep -q "DONE (FAIL" $D.log; then R=FAIL; elif [ $RC -ge 124 ]; then R=TIMEOUT; else R=ERROR; fi
  echo "$NAME,$N,$R,$(echo "$T1 - $T0" | bc)" | tee -a ../results/scale_witness.csv
  rm -rf $D
done
