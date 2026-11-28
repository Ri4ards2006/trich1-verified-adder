set_device -name GW1NR-9C GW1NR-LV9QN88PC6/I5
add_file defines.v
add_file ../bist_top.v
add_file ../uart_tx.v
add_file ../../rtl/trich/ternary_alu.v
add_file ../../rtl/trich/tadd_trich.v
add_file -type cst ../bist.cst
set_option -top_module bist_top
set_option -output_base_name bist
set_option -gen_text_timing_rpt 1
run all
