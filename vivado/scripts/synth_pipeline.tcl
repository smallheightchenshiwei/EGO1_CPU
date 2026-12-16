# =====================================================================
# synth_pipeline.tcl - 仅做 RTL 综合检查（无板级引脚约束）
# 用法:
#   vivado -mode batch -nojournal -nolog -source vivado/scripts/synth_pipeline.tcl
# 输出:
#   vivado/build_synth/ 下的综合报告与检查点
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir .. ..]]
set out_dir [file join $root vivado build_synth]

file mkdir $out_dir

set rtl_files [glob [file join $root rtl *.v]]
puts "INFO: RTL files = $rtl_files"

read_verilog $rtl_files
synth_design -top pipeline_cpu -part xc7a35tcsg324-1

report_utilization -file [file join $out_dir synth_utilization.rpt]
report_timing_summary -file [file join $out_dir synth_timing.rpt]
write_checkpoint -force [file join $out_dir pipeline_synth.dcp]
puts "INFO: synthesis done"
exit
