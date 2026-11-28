#!/bin/bash
# sweep_gowin.sh -- build BIST bitstreams with Gowin EDA (gw_sh) for the frequency sweep.
# usage:
#   ./sweep_gowin.sh                                       # all 126 builds (3 DUTs x 2 modes x 21 freqs)
#   ./sweep_gowin.sh trich_single_f12 dual_cc_single_f54   # specific targets only
# env:
#   GW_SH=/home/richard/.local/gowin/IDE/bin/gw_sh
#   JOBS=4
set -euo pipefail
cd "$(dirname "$0")"

GW_SH=${GW_SH:-/home/richard/.local/gowin/IDE/bin/gw_sh}
JOBS=${JOBS:-4}
FREQS="12 15 18 21 24 27 30 34 38 43 48 54 60 67 75 84 94 105 118 132 148"
DUTS="trich dual_cc ter_tbl"
MODES="single pingpong"

mkdir -p out_gowin gowin_runs
CSV="out_gowin/builds_gowin.csv"
if [ ! -f "$CSV" ]; then
  echo "name,dut,mode,f_req_mhz,f_pll_mhz,idiv,fbdiv,odiv,gowin_fmax_testclk_mhz,luts,alus,ffs" > "$CSV"
fi

dut_id() {
  case "$1" in
    trich)   echo 1 ;;
    dual_cc) echo 2 ;;
    ter_tbl) echo 3 ;;
    *) echo "unknown dut: $1" >&2; exit 1 ;;
  esac
}

dut_files() {
  case "$1" in
    trich)   echo "../rtl/trich/ternary_alu.v ../rtl/trich/tadd_trich.v" ;;
    dual_cc) echo "../rtl/tadd_2cc.v" ;;
    ter_tbl) echo "../rtl/tfa_tbl.v ../rtl/tadd.v" ;;
    *) echo "unknown dut: $1" >&2; exit 1 ;;
  esac
}

build_one() {
  local TARGET="$1"
  local DUT MODE FREQ
  if [[ "$TARGET" =~ ^(trich|dual_cc|ter_tbl)_(single|pingpong)_f([0-9]+)$ ]]; then
    DUT="${BASH_REMATCH[1]}"
    MODE="${BASH_REMATCH[2]}"
    FREQ="${BASH_REMATCH[3]}"
  else
    echo "invalid target: $TARGET" >&2
    return 1
  fi

  local DID FILES D P ID FB OD FA FK
  DID=$(dut_id "$DUT")
  FILES=$(dut_files "$DUT")
  D="gowin_runs/$TARGET"

  P=$(gowin_pll -i 27 -o "$FREQ" -d "GW1NR-9 C6/I5" 2>/dev/null)
  ID=$(echo "$P" | sed -n 's/.*IDIV_SEL(\([0-9]*\)).*/\1/p')
  FB=$(echo "$P" | sed -n 's/.*FBDIV_SEL(\([0-9]*\)).*/\1/p')
  OD=$(echo "$P" | sed -n 's/.*ODIV_SEL(\([0-9]*\)).*/\1/p')
  FA=$(echo "$P" | sed -n 's/.*Achieved output frequency: *\([0-9.]*\).*/\1/p')
  if [ -z "$ID" ]; then
    echo "$TARGET,$DUT,$MODE,$FREQ,PLLFAIL,,,,,,," >&2
    return 1
  fi
  FK=$(python3 -c "print(round($FA*1000))")

  rm -rf "$D" && mkdir -p "$D"
  {
    echo "\`define PLL_IDIV $ID"
    echo "\`define PLL_FBDIV $FB"
    echo "\`define PLL_ODIV $OD"
    echo "\`define F_KHZ $FK"
    echo "\`define DUT_ID $DID"
    [ "$MODE" = "pingpong" ] && echo "\`define PINGPONG"
  } > "$D/defines.v"

  {
    echo "set_device -name GW1NR-9C GW1NR-LV9QN88PC6/I5"
    echo "add_file defines.v"
    echo "add_file ../../bist_top.v"
    echo "add_file ../../uart_tx.v"
    for f in $FILES; do echo "add_file ../../$f"; done
    echo "add_file -type cst ../../bist.cst"
    echo "set_option -top_module bist_top"
    echo "set_option -output_base_name bist"
    echo "set_option -gen_text_timing_rpt 1"
    echo "run all"
  } > "$D/run.tcl"

  (cd "$D" && "$GW_SH" run.tcl > gw_sh.log 2>&1) || true
  if [ ! -f "$D/impl/pnr/bist.fs" ] && grep -qi "undefined macro\|macro.*not defined\|PLL_IDIV" "$D/gw_sh.log"; then
    { echo '`include "defines.v"'; cat bist_top.v; } > "$D/bist_top.v"
    sed -i 's|add_file ../../bist_top.v|add_file bist_top.v|' "$D/run.tcl"
    (cd "$D" && "$GW_SH" run.tcl > gw_sh.log 2>&1) || true
  fi

  if [ ! -f "$D/impl/pnr/bist.fs" ]; then
    echo "BUILD_FAILED: $TARGET" >&2
    grep -iE "error|fail|license" "$D/gw_sh.log" | tail -n 10 >&2 || true
    return 1
  fi

  cp "$D/impl/pnr/bist.fs" "out_gowin/${TARGET}.fs"

  local ROW
  ROW=$(python3 - "$D" "$TARGET" "$DUT" "$MODE" "$FREQ" "$FA" "$ID" "$FB" "$OD" <<'PY'
import os, re, sys
d, name, dut, mode, freq, fa, idiv, fbdiv, odiv = sys.argv[1:]
tr_p = os.path.join(d, "impl/pnr/bist.tr")
rpt_p = os.path.join(d, "impl/pnr/bist.rpt.txt")
fmax = luts = alus = ffs = ""
if os.path.exists(tr_p):
    t = open(tr_p).read()
    m = re.search(r'u_pll/CLKOUT\.default_gen_clk\s+[\d.]+\(MHz\)\s+([\d.]+)\(MHz\)', t)
    if m:
        fmax = m.group(1)
if os.path.exists(rpt_p):
    r = open(rpt_p).read()
    m1 = re.search(r'--LUT,ALU,ROM16\s*\|\s*\d+\((\d+)\s+LUT,\s*(\d+)\s+ALU', r)
    if m1:
        luts, alus = m1.group(1), m1.group(2)
    m2 = re.search(r'Register\s*\|\s*(\d+)/', r)
    if m2:
        ffs = m2.group(1)
print(f"{name},{dut},{mode},{freq},{fa},{idiv},{fbdiv},{odiv},{fmax},{luts},{alus},{ffs}")
PY
)
  echo "$ROW" > "$D/row.csv"
  (
    flock 9
    grep -v "^${TARGET}," "$CSV" > "${CSV}.tmp" && mv "${CSV}.tmp" "$CSV"
    echo "$ROW" >> "$CSV"
  ) 9>"out_gowin/.csv.lock"
  echo "$ROW"
}

export -f dut_id dut_files build_one
export GW_SH CSV

TARGETS=()
if [ "$#" -gt 0 ]; then
  TARGETS=("$@")
else
  for d in $DUTS; do
    for m in $MODES; do
      for f in $FREQS; do
        TARGETS+=("${d}_${m}_f${f}")
      done
    done
  done
fi

printf '%s\n' "${TARGETS[@]}" | xargs -P "$JOBS" -I {} bash -c 'build_one "$@"' _ {}
