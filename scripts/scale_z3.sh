#!/bin/sh
# scale_z3.sh -- monolithic word-level property vs. trit width N (z3 via yosys-smtbmc)
# usage: scale_z3.sh <timeout_s> N1 N2 ...   -> appends "N,result,seconds" to results/scale_z3.csv
TO=$1; shift
cd "$(dirname "$0")/../formal" || exit 1
for N in "$@"; do
  cat > tadd_n$N.sby <<SBY
[options]
mode bmc
depth 1

[engines]
smtbmc z3

[script]
read -formal tfa.v tadd.v tadd_props.sv
chparam -set N $N tadd_props
prep -top tadd_props

[files]
../rtl/tfa.v
../rtl/tadd.v
tadd_props.sv
SBY
  rm -rf tadd_n$N
  T0=$(date +%s.%N)
  timeout -k 5 "$TO" yowasp-sby -f tadd_n$N.sby > tadd_n$N.log 2>&1
  RC=$?
  T1=$(date +%s.%N)
  pkill -f "z3 -smt2" 2>/dev/null
  if grep -q "DONE (PASS" tadd_n$N.log; then R=PASS; elif [ $RC -eq 124 ] || [ $RC -eq 137 ]; then R=TIMEOUT; else R=ERROR; fi
  echo "$N,$R,$(echo "$T1 - $T0" | bc)" | tee -a ../results/scale_z3.csv
done
