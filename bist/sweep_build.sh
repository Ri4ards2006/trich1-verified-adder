#!/bin/sh
# sweep_build.sh -- build the self-test bitstreams for the frequency sweep (single + ping-pong).
# usage: ./sweep_build.sh [dut ...]      dut in: trich dual_cc ter_tbl   (default: all three)
cd "$(dirname "$0")" || exit 1
FREQS="12 15 18 21 24 27 30 34 38 43 48 54 60 67 75 84 94 105 118 132 148"
DUTS=${*:-"trich dual_cc ter_tbl"}
files() { case $1 in
  trich)   echo "../rtl/trich/ternary_alu.v ../rtl/trich/tadd_trich.v";;
  dual_cc) echo "../rtl/tadd_2cc.v";;
  ter_tbl) echo "../rtl/tfa_tbl.v ../rtl/tadd.v";; esac; }
did() { case $1 in trich) echo 1;; dual_cc) echo 2;; ter_tbl) echo 3;; esac; }
for d in $DUTS; do
  for f in $FREQS; do
    ./build.sh ${d}_single_f$f $f $(did $d) "$(files $d)" ""
    ./build.sh ${d}_pingpong_f$f $f $(did $d) "$(files $d)" "-DPINGPONG"
  done
done
