# =====================================================================
# update_project.tcl
# 把五级流水线相关 RTL、Testbench 加入 EGO1_CPU 工程，并设顶 fpga_top
# 用法:
#   vivado -mode batch -nojournal -nolog -source vivado/scripts/update_project.tcl
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir .. ..]]
set proj [file join $root vivado EGO1_CPU EGO1_CPU.xpr]

open_project $proj

# ---------------- 设计源文件 ----------------
add_files -fileset sources_1 -norecurse [list \
    [file join $root rtl forwarding_unit.v] \
    [file join $root rtl hazard_unit.v] \
    [file join $root rtl pipeline_cpu.v] \
    [file join $root rtl fpga_top.v] \
]

# ---------------- 仿真源文件 ----------------
add_files -fileset sim_1 -norecurse [list \
    [file join $root sim tb_single_cycle_cpu_basic.v] \
    [file join $root sim tb_single_cycle_cpu_boundary.v] \
    [file join $root sim tb_single_cycle_cpu_branch.v] \
    [file join $root sim tb_pipeline_cpu_basic.v] \
    [file join $root sim tb_pipeline_cpu_boundary.v] \
    [file join $root sim tb_pipeline_cpu_branch.v] \
    [file join $root sim tb_pipeline_cpu_hazard.v] \
    [file join $root sim tb_pipeline_cpu_board.v] \
    [file join $root sim tb_pipeline_vs_single_random.v] \
]

# ---------------- 约束文件（存在时加入） ----------------
set xdc [file join $root constraints EGO1_CPU.xdc]
if {[file exists $xdc]} {
    add_files -fileset constrs_1 -norecurse $xdc
    puts "INFO: added constraints $xdc"
} else {
    puts "INFO: constraints file not found yet: $xdc"
}

# ---------------- 顶层与编译顺序 ----------------
set_property top fpga_top [get_filesets sources_1]
set_property top tb_pipeline_cpu_hazard [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

close_project
puts "INFO: project updated"
exit
