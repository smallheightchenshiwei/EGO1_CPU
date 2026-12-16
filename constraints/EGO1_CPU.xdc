# =====================================================================
# EGO1_CPU.xdc
# 开发板: EGO1, FPGA: xc7a35tcsg324-1
#
# 引脚来源:
#   本机既有 EGO1 实验工程（D:\计组实验\...、D:\vivado_project\...）中
#   的 XDC 约定:
#     系统时钟 P17 = 100 MHz (周期 10 ns)
#     复位按键 P15 = 低有效
#     LED[0..7] = F6, G4, G3, J4, H4, J3, J2, K2
#   本工程顶层端口为 clk / reset_n / led[7:0]。
# =====================================================================

# ---------------- 系统时钟 100 MHz ----------------
set_property -dict {PACKAGE_PIN P17 IOSTANDARD LVCMOS33} [get_ports clk]
create_clock -name sys_clk -period 10.000 -waveform {0.000 5.000} [get_ports clk]

# ---------------- 低有效复位按键 ----------------
set_property -dict {PACKAGE_PIN P15 IOSTANDARD LVCMOS33} [get_ports reset_n]

# ---------------- 8 位结果 LED ----------------
set_property -dict {PACKAGE_PIN F6 IOSTANDARD LVCMOS33} [get_ports {led[0]}]
set_property -dict {PACKAGE_PIN G4 IOSTANDARD LVCMOS33} [get_ports {led[1]}]
set_property -dict {PACKAGE_PIN G3 IOSTANDARD LVCMOS33} [get_ports {led[2]}]
set_property -dict {PACKAGE_PIN J4 IOSTANDARD LVCMOS33} [get_ports {led[3]}]
set_property -dict {PACKAGE_PIN H4 IOSTANDARD LVCMOS33} [get_ports {led[4]}]
set_property -dict {PACKAGE_PIN J3 IOSTANDARD LVCMOS33} [get_ports {led[5]}]
set_property -dict {PACKAGE_PIN J2 IOSTANDARD LVCMOS33} [get_ports {led[6]}]
set_property -dict {PACKAGE_PIN K2 IOSTANDARD LVCMOS33} [get_ports {led[7]}]

# ---------------- CPU 慢速时钟 ----------------
# fpga_top 内 100 分频: 100 MHz / 100 = 1 MHz
# 寄存器 u_clk_bufg 为 BUFG，输出为 CPU 时钟
create_generated_clock -name cpu_clk \
    -source [get_ports clk] \
    -divide_by 100 \
    [get_pins u_clk_bufg/O]

# ---------------- 7 系列配置电压 ----------------
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
