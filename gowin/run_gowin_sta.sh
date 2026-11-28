#!/bin/sh
# run_gowin_sta.sh -- vendor STA (Gowin EDA, gw_sh) for the same register-to-register benches
# usage: GW_SH=/path/to/gw_sh ./run_gowin_sta.sh            (all variants, n = 3 6 9 12 18)
#        GW_SH=... ./run_gowin_sta.sh dual_cc 9              (one point)
# Output: gowin/runs/<variant>_n<n>/impl/pnr/*.tr (text timing report) and gowin/gowin_fmax.csv
cd "$(dirname "$0")" || exit 1
GW_SH=${GW_SH:-gw_sh}
R=$(pwd)/..
VARIANTS="bin_cc|BINARY|rtl/badd.v
ter_tbl||rtl/tfa_tbl.v rtl/tadd.v
trich||rtl/trich/ternary_alu.v rtl/trich/tadd_trich.v
dual_cc||rtl/tadd_2cc.v"
WIDTHS="3:5 6:10 9:15 12:20 18:29"
[ -n "$1" ] && VARIANTS=$(echo "$VARIANTS" | grep "^$1|")
[ -n "$2" ] && WIDTHS=$(echo "$WIDTHS" | tr ' ' '\n' | grep "^$2:")
echo "variant,n,W,report,fmax_line" > gowin_fmax.csv
echo "$VARIANTS" | while IFS='|' read v def files; do
  for nw in $WIDTHS; do
    n=${nw%%:*}; w=${nw##*:}
    D=runs/${v}_n$n; rm -rf $D; mkdir -p $D
    { echo "\`define NTRITS $n"; echo "\`define WBITS $w"; [ -n "$def" ] && echo "\`define $def"; } > $D/config.v
    printf 'IO_LOC "clk" 52;\nIO_PORT "clk" IO_TYPE=LVCMOS33;\nIO_LOC "led" 10;\nIO_PORT "led" IO_TYPE=LVCMOS18 DRIVE=8;\n' > $D/bench.cst
    echo 'create_clock -name clk -period 3.333 [get_ports {clk}]' > $D/bench.sdc   # 300 MHz target: report shows the limit
    {
      echo "set_device -name GW1NR-9C GW1NR-LV9QN88PC6/I5"
      echo "add_file config.v"
      for f in $files; do echo "add_file $R/$f"; done
      echo "add_file $R/rtl/bench.v"
      echo "add_file -type cst bench.cst"
      echo "add_file -type sdc bench.sdc"
      echo "set_option -top_module bench"
      echo "set_option -output_base_name bench"
      echo "set_option -gen_text_timing_rpt 1"
      echo "set_option -timing_driven 1"
      echo "run all"
    } > $D/run.tcl
    ( cd $D && "$GW_SH" run.tcl > gw_sh.log 2>&1 )
    TR=$(ls $D/impl/pnr/*.tr 2>/dev/null | head -1)
    FM=$(grep -i -m1 -E "MHz" "$TR" 2>/dev/null | tr -s ' ' | tr ',' ';')
    echo "$v,$n,$w,${TR:-missing},${FM:-see report}" | tee -a gowin_fmax.csv
  done
done
