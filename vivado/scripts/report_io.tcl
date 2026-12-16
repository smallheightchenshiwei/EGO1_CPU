# =====================================================================
# report_io.tcl - 从已实现设计中导出 IO 引脚分配报告
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir .. ..]]
set proj [file join $root vivado EGO1_CPU EGO1_CPU.xpr]
set rpt_dir [file join $root vivado reports]

open_project $proj
open_run impl_1
report_io -file [file join $rpt_dir io.rpt]
close_project
puts "INFO: io report written"
exit
