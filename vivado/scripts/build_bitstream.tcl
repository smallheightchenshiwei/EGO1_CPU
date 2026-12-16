# =====================================================================
# build_bitstream.tcl
# 打开 EGO1_CPU 工程，重新综合、实现并生成 bitstream
# 用法:
#   vivado -mode batch -nojournal -nolog -source vivado/scripts/build_bitstream.tcl
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir .. ..]]
set proj [file join $root vivado EGO1_CPU EGO1_CPU.xpr]
set rpt_dir [file join $root vivado build_impl]
file mkdir $rpt_dir

open_project $proj

# 确保约束文件已加入
set xdc [file join $root constraints EGO1_CPU.xdc]
if {[llength [get_files -quiet $xdc]] == 0} {
    add_files -fileset constrs_1 -norecurse $xdc
}
set_property top fpga_top [get_filesets sources_1]

# ---------------- 综合 ----------------
reset_run synth_1
launch_runs synth_1 -jobs 4
wait_on_run synth_1
set synth_status [get_property STATUS [get_runs synth_1]]
puts "SYNTH_STATUS: $synth_status"
if {[string first "synth_design Complete" $synth_status] < 0} {
    puts "ERROR: synthesis did not complete"
    exit 1
}

# ---------------- 实现 + bitstream ----------------
reset_run impl_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
set impl_status [get_property STATUS [get_runs impl_1]]
puts "IMPL_STATUS: $impl_status"
if {[string first "write_bitstream Complete" $impl_status] < 0} {
    puts "ERROR: implementation/bitstream did not complete"
    exit 1
}

open_run impl_1
report_utilization -file [file join $rpt_dir utilization.rpt]
report_timing_summary -file [file join $rpt_dir timing_summary.rpt]
report_route_status -file [file join $rpt_dir route_status.rpt]
report_drc -file [file join $rpt_dir drc.rpt]
report_clocks -file [file join $rpt_dir clocks.rpt]

set run_dir [get_property DIRECTORY [get_runs impl_1]]
puts "IMPL_DIR: $run_dir"
puts "BITSTREAM: [file join $run_dir fpga_top.bit]"

close_project
puts "INFO: build_bitstream completed"
exit
