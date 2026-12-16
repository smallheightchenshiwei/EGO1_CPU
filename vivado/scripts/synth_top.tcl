# =====================================================================
# synth_top.tcl - 综合开发板顶层 fpga_top（不包含引脚约束）
# 用法:
#   vivado -mode batch -nojournal -nolog -source vivado/scripts/synth_top.tcl
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir .. ..]]
set out_dir [file join $root vivado build_synth]

file mkdir $out_dir

set rtl_files [glob [file join $root rtl *.v]]
read_verilog $rtl_files
synth_design -top fpga_top -part xc7a35tcsg324-1

report_utilization -file [file join $out_dir top_utilization.rpt]
report_timing_summary -file [file join $out_dir top_timing.rpt]
write_checkpoint -force [file join $out_dir fpga_top_synth.dcp]
puts "INFO: fpga_top synthesis done"
exit
