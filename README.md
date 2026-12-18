# 32 位五级流水线 CPU（EGO1 / XC7A35T）

本项目实现了一个基于 LoongArch LA32 子集的 32 位五级流水线 CPU，支持 24 条指令，
含乘法、除法、取余、访存、条件分支、无条件跳转和链接跳转，并已在
Vivado 2019.1 中完成综合、实现、时序收敛和 Bitstream 生成，且已在
依元素科技 EGO1 标准版开发板上完成第一次 FPGA 实机测试。

> **新增分工状态（2026-12-18）**：新增 8 条指令的最终分工已确认（A：SLTU、SLTI、NOR、ANDN；B：ORN、XORI、SRLI.W、SRAI.W），但当前 RTL、测试、Bitstream 和答辩 PPT 仍为已实现的 24 条版本；新增 8 条待实现和重新验证。详见第 9 节。

- 开发板：依元素科技 EGO1 标准版
- FPGA：`XC7A35T-1CSG324C`（Vivado 器件 `xc7a35tcsg324-1`）
- 流水线：IF → ID → EX → MEM → WB
- 工作分支：`work/final-24h`
- 最终仿真：17 个 Testbench，**792 PASS / 0 FAIL**
- 最终实现：**WNS = +7.372 ns，WHS = +0.079 ns，时序约束全部满足**
- 第一次 FPGA 实机测试：**通过**（用户 LED 显示 `1010_0101` / `0xA5`）
- Bitstream：`vivado/bitstream/fpga_top.bit`
- 远程仓库：`https://github.com/smallheightchenshiwei/EGO1_CPU.git`
- 远程分支：`work/final-24h`
- 最终测试报告：[doc/最终测试报告.md](doc/最终测试报告.md)
- 完整文件清单：[doc/项目文件清单.md](doc/项目文件清单.md)
- **最终推荐答辩 PPT（当前 24 条版）**：[答辩材料/EGO1_32位五级流水线CPU_答辩_最终推荐版.pptx](答辩材料/EGO1_32位五级流水线CPU_答辩_最终推荐版.pptx)（[PDF](答辩材料/EGO1_32位五级流水线CPU_答辩_最终推荐版.pdf)；**当前 24 条实现版答辩使用此版本**）
- 原版 PPT（完整保留，不再改动）：[答辩材料/EGO1_32位五级流水线CPU_答辩.pptx](答辩材料/EGO1_32位五级流水线CPU_答辩.pptx)（[原版 PDF](答辩材料/EGO1_32位五级流水线CPU_答辩.pdf)）
- **A/B 逐页答辩分工与时间安排**：[答辩材料/A_B逐页答辩分工与时间安排.md](答辩材料/A_B逐页答辩分工与时间安排.md)
- **PPT 版本说明**：[答辩材料/PPT版本说明.md](答辩材料/PPT版本说明.md)
- **A 个人讲稿与问答**：[答辩材料/A_答辩讲稿与问答.md](答辩材料/A_答辩讲稿与问答.md)
- **B 个人讲稿与问答**：[答辩材料/B_答辩讲稿与问答.md](答辩材料/B_答辩讲稿与问答.md)
- **共同高频问题**：[答辩材料/共同答辩高频问题.md](答辩材料/共同答辩高频问题.md)
- **技术风险核查**：[答辩材料/技术风险核查.md](答辩材料/技术风险核查.md)

---

## 项目进度与验收状态

| 阶段 | 状态 | 证据/说明 |
|---|---|---|
| 工程整合与备份 | 完成 | 已整合 `origin/dev_A`；备份分支 `backup/pre-integration-20261216`；两个 stash 保留 |
| 单周期 CPU 基线 | 完成，仿真通过 | 3 个整机 Testbench，53 PASS / 0 FAIL |
| 五级流水线 CPU | 完成 | `rtl/pipeline_cpu.v`，IF/ID/EX/MEM/WB 全部实现 |
| 冒险处理 | 完成 | forward、load-use、stall、flush、分支优先级、WB→ID 旁路 |
| 整机仿真回归 | 通过 | 17 个 Testbench，**792 PASS / 0 FAIL** |
| A/B 学号个性化测试 | 通过 | A=116 项、B=118 项，共 234 项个性化数据 |
| Vivado 综合/实现/时序 | 通过 | WNS +7.372 ns，WHS +0.079 ns，WPWS +4.500 ns |
| Bitstream | 已生成 | `vivado/bitstream/fpga_top.bit`，2,192,116 字节 |
| 第一次 FPGA 实机测试 | **通过** | EGO1 标准版，Hardware Manager 下载，LED = 1010_0101（0xA5） |
| 最终测试报告 | 已完成 | [doc/最终测试报告.md](doc/最终测试报告.md) |
| 答辩 PPT 与个人材料 | 已完成 | [答辩材料/](答辩材料/)：最终推荐版 12 页 PPT、原版保留、A/B 讲稿、逐页分工、共同高频问题 |
| 新增 8 条指令分工 | 已确认分工，待实现 | A：SLTU、SLTI、NOR、ANDN；B：ORN、XORI、SRLI.W、SRAI.W；当前 RTL/测试/PPT 仍为 24 条版本，详见第 9 节 |
| 技术风险核查 | 已完成 | 除法器为组合逻辑；个人独立测试记录口径见 [技术风险核查](答辩材料/技术风险核查.md) |
| 课程设计报告（Word） | 待学生本人完成 | 模板要求需本人撰写并补充数据通路图、Vivado 截图、实机照片、原创性声明等 |

项目技术验收状态：**通过**（功能仿真、A/B 个性化测试、综合、实现、时序、Bitstream、首次实机测试均通过）。

---

## 1. 主要特性

### 1.1 指令集（24 条）

算术/逻辑：`ADD.W` `SUB.W` `ADDI.W` `SLT` `AND` `OR` `XOR` `ANDI` `ORI`  
移位：`SLL.W` `SRL.W` `SRA.W` `SLLI.W`  
乘除：`MUL.W` `DIV.W` `MOD.W`  
访存：`LD.W` `ST.W`  
分支/跳转：`BEQ` `BNE` `BLT` `B` `BL`  
常量：`LU12I.W`

编码与语义完全以 `rtl/decoder.v` 和现有单周期 CPU 为准，未凭 LoongArch 惯例猜测。

### 1.2 五级流水线与冒险处理

- IF/ID、ID/EX、EX/MEM、MEM/WB 四级流水寄存器
- EX/MEM、MEM/WB 两级数据前递（`rtl/forwarding_unit.v`）
- load-use 检测与暂停（`rtl/hazard_unit.v`）
- EX 级解析分支/跳转；跳转成功时冲刷 IF/ID 和 ID/EX
- 分支/跳转优先于 load-use 暂停（PC 优先级：reset > stall > redirect）
- ID 级增加 MEM/WB 写回旁路，处理相隔 3 条指令的 RAW 冒险
- 分支目标、跳转链接值、store 数据、store 基址均支持前递
- R0 恒为 0
- 乘法使用 ALU，除法/取余使用组合逻辑 `divider`，二者都在 EX 级完成

### 1.3 开发板运行机制

- `rtl/fpga_top.v` 为开发板顶层：系统时钟 100 分频生成约 1 MHz CPU 时钟，
  保证含组合除法的设计能在板卡上稳定运行
- `rtl/inst_rom.v` 中固化了一份 166 条指令的自检程序，覆盖全部 24 条指令，
  共 28 项自检；`test/gen_board_program.py` 是它的生成脚本
- 自检全部通过后 `r31 = 0xA5A5A5A5`；失败时 `r31 = 0xE0 + 失败测试编号`
- `fpga_top` 在 WB 写 r31 时锁存签名，用 8 个 LED 显示低 8 位
- 成功签名低 8 位为 `0xA5`

---

## 2. 目录结构

```
rtl/                       CPU RTL
  decoder.v                24 条指令译码器（原有）
  alu.v / divider.v        运算与除法（原有）
  regfile.v / data_ram.v   寄存器堆、数据 RAM（原有）
  inst_rom.v               指令 ROM（内容为开发板自检程序）
  pc.v / branch_unit.v     取指 PC、分支单元（原有）
  pipeline_cpu.v           五级流水线顶层（新增）
  forwarding_unit.v        前递单元（新增）
  hazard_unit.v            冒险检测单元（新增）
  fpga_top.v               开发板顶层（新增）
  single_cycle_cpu.v       单周期参考 CPU（原有）
sim/                       Testbench 与仿真脚本
  run_xsim.ps1             一键运行全部 Testbench
  tb_*.v                   17 个 Testbench
constraints/EGO1_CPU.xdc   时钟、复位、LED 引脚约束
test/
  gen_board_program.py     开发板自检程序生成脚本
  board_program.hex/.lst   生成的机器码与清单
vivado/
  scripts/                 Vivado 批处理脚本
  EGO1_CPU/                Vivado 工程
  reports/                 最终实现报告（时序、利用率、DRC、时钟、IO 引脚）
  bitstream/fpga_top.bit   最终 Bitstream
doc/                       设计规范、仿真记录与最终报告
  最终测试报告.md           项目最终测试/验收报告
  最终答辩分工与统一口径.md  最终答辩职责、历史贡献与统一口径
  项目文件清单.md           完整交付文件清单
  仿真记录/                 原有模块仿真截图
答辩材料/                   最终答辩材料
  EGO1_32位五级流水线CPU_答辩_最终推荐版.pptx / .pdf  答辩用最终版
  EGO1_32位五级流水线CPU_答辩.pptx / .pdf             原版，完整保留
  A_B逐页答辩分工与时间安排.md
  PPT版本说明.md
  A_答辩讲稿与问答.md
  B_答辩讲稿与问答.md
  共同答辩高频问题.md
  技术风险核查.md
  assets/cpu_architecture.png
  build_ppt.py / make_assets.py
实验报告模板及要求/         课程设计报告模板与提交格式要求（参考）
```

---

## 3. 仿真

### 3.1 一键运行

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File sim\run_xsim.ps1
```

只跑指定 Testbench：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File sim\run_xsim.ps1 -Tests tb_pipeline_cpu_hazard
```

脚本使用 Vivado 2019.1 的 `xvlog` / `xelab` / `xsim`，完整日志在
`sim/xsim_work/logs/`，每个 Testbench 的真实 PASS/FAIL 行会被汇总。

### 3.2 最终回归结果

| 类别 | Testbench | PASS | FAIL |
|---|---|---:|---:|
| 基础模块 | alu / branch_unit / data_ram / decoder / divider / inst_rom / pc / regfile | 78 | 0 |
| 单周期整机基线 | basic / boundary / branch | 53 | 0 |
| 流水线整机 | basic / boundary / branch | 53 | 0 |
| 流水线冒险专项 | tb_pipeline_cpu_hazard | 30 | 0 |
| 开发板自检程序 | tb_pipeline_cpu_board | 2 | 0 |
| A/B 随机差分整机 | tb_pipeline_vs_single_random | 576 | 0 |
| **合计** | **17 个 Testbench** | **792** | **0** |

冒险专项覆盖：load-use（ADD/MUL/分支/store 数据/store 基址）、距离 3 的 RAW、
分支前递、错误路径寄存器与 store 冲刷、BL 链接值前递、分支跳转前递。

### 3.3 A/B 学号个性化测试

Testbench：`sim/tb_pipeline_vs_single_random.v`

- 使用完整学号作为 LCG 初值：
  - A：`2024218721`
  - B：`2024218708`
- LCG：`state = state * 1664525 + 1013904223 (mod 2^32)`
- 学号只出现在 Testbench 中，功能 RTL 内不包含学号
- 每个阶段生成 243 条指令，运行两阶段，共比较两次完整架构状态
- 同一机器码分别装入单周期参考 CPU 和五级流水线 CPU，运行后逐项比较：
  32 个寄存器 + 256 个数据 RAM 字，每阶段 288 项，两阶段共 **576** 项
- 固定边界数据：`0, 1, -1, 0x80000000, 0x7FFFFFFF, 0xFFFFF000`
- 数据配额统计（程序内实际打印）：

```
A data items used = 116
B data items used = 118
Total data items  = 234
```

A、B 数据在同一份整机程序中共同参与，A/B 基本各半，奇数时 B 略多。

---

## 4. 开发板验证

### 4.1 约束来源

工程原有目录中没有 XDC。引脚信息取自本机已有的 EGO1 课程实验工程，
与本次器件 `xc7a35tcsg324-1` 一致：

- 系统时钟：`P17`，100 MHz
- 复位按键：`P15`，低有效
- LED[0..7]：`F6, G4, G3, J4, H4, J3, J2, K2`
- LED 按既有实验工程惯例为高电平点亮

上述引脚已与 EGO1 官方手册核对一致，并已在标准版 EGO1 上完成第一次实机测试。
若你的板卡版本或接线不同，请以板卡资料或实验课提供的 XDC 为准，
修改 `constraints/EGO1_CPU.xdc` 即可。

### 4.2 上板步骤（已按此流程完成首次实机测试）

1. 用 Vivado 2019.1 打开 `vivado/EGO1_CPU/EGO1_CPU.xpr`
2. 确认顶层为 `fpga_top`，约束文件为 `constraints/EGO1_CPU.xdc`
3. 连接开发板，使用 Hardware Manager 下载
   `vivado/bitstream/fpga_top.bit`
4. 按下并释放复位键（P15）
5. 观察 8 个 LED：
   - 显示 `0xA5`（即 LED0、LED2、LED5、LED7 亮）表示全部 24 条指令自检通过
   - 显示 `0xE1`～`0xFC` 表示对应编号的自检失败，失败编号与测试项的对应关系见
     `test/board_program.lst`
6. 若需重新生成测试程序并重跑仿真，可执行：

```bash
python test/gen_board_program.py
```

### 4.3 自检程序覆盖

28 项自检覆盖：ADDI.W、LU12I.W、ADD.W、SUB.W、SLT（真/假）、AND、OR、XOR、
SLL.W、SRL.W、SRA.W、SLLI.W、MUL.W、DIV.W、MOD.W、ANDI、ORI、ST.W/LD.W、
BEQ（taken/not taken）、BNE（taken/not taken）、BLT（taken/not taken）、B、BL
（链接值与错误路径跳过）。

### 4.4 第一次 FPGA 实机测试记录

本记录由项目负责人现场实测后提供，报告更新日期为 2026-12-17。

| 测试项 | 实测记录 |
|---|---|
| 开发板 | 依元素科技 EGO1 标准版 |
| FPGA | XC7A35T-1CSG324C |
| 下载文件 | `fpga_top.bit` |
| 烧录方式 | Vivado Hardware Manager |
| 实测用户 LED | D1～D8 |
| 实测状态 | **1010_0101（0xA5）** |
| 结论 | **第一次 FPGA 实机测试通过** |

实测状态与设计预期一致：开发板自检程序全部通过后 `r31 = 0xA5A5A5A5`，
`fpga_top` 将签名低 8 位 `0xA5` 输出到用户 LED，因此应观察到 `1010_0101`。
本次实测确认了 Bitstream 下载、时钟与复位、板级自检程序以及 LED 状态锁存均工作正常。

XDC 中这 8 颗用户 LED 对应的 FPGA 引脚组为
`F6 / G4 / G3 / J4 / H4 / J3 / J2 / K2`。

---

## 5. Vivado 流程与结果

### 5.1 批处理脚本

```bash
vivado -mode batch -nojournal -nolog -source vivado/scripts/update_project.tcl
vivado -mode batch -nojournal -nolog -source vivado/scripts/build_bitstream.tcl
```

- `update_project.tcl`：把流水线 RTL、TBs 和 XDC 加入工程，顶层设为 `fpga_top`
- `build_bitstream.tcl`：重新综合、实现、写 Bitstream 并导出报告

### 5.2 最终实现结果

- 综合：`synth_design Complete!`
- 实现与 Bitstream：`write_bitstream Complete!`
- 时钟：
  - `sys_clk`：100 MHz（10 ns）
  - `cpu_clk`：1 MHz（1000 ns，由 `u_clk_bufg/O` 输出）
- 时序：
  - WNS = **+7.372 ns**
  - TNS = 0，0 个失败端点
  - WHS = **+0.079 ns**
  - WPWS = **+4.500 ns**
- 资源：

| 资源 | 使用 | 可用 | 利用率 |
|---|---:|---:|---:|
| Slice LUTs | 4027 | 20800 | 19.36% |
| Slice Registers | 1468 | 41600 | 3.53% |
| DSP | 3 | 90 | 3.33% |
| Block RAM | 0 | 50 | 0% |
| Bonded IOB | 10 | 210 | 4.76% |

- DRC：0 Errors，12 Warnings（均为 DSP 输入/输出流水级建议，不影响当前 1 MHz CPU 时钟）
- 报告：`vivado/reports/`
- IO 引脚确认（`vivado/reports/io.rpt`）：`clk=P17`、`reset_n=P15`、
  `led[0..7]=F6,G4,G3,J4,H4,J3,J2,K2`，均与 XDC 一致

---

## 6. Git 整合与 GitHub 交付

- 当前分支：`work/final-24h`
- 远程仓库：`https://github.com/smallheightchenshiwei/EGO1_CPU.git`
- 远程分支：`origin/work/final-24h`（已推送，未强制推送）
- 远程原有的 `dev_A`、`dev_B` 未被覆盖
- 安全备份分支：`backup/pre-integration-20261216`（指向整合前 `dev_B` 的 `9209b06`）
- 已整合 `origin/dev_A` 的 Decoder、ALU、Data RAM、单周期 CPU、模块接口文档及全部测试
- 本机 UTF-8 编码修改和 Vivado 工程路径修改已保留
- 两个原有 stash 均保留：`stash@{0}`、`stash@{1}`

A 获取完整项目（RTL、sim、Vivado 工程、约束、Bitstream、测试程序、文档和答辩材料）：

```bash
git clone -b work/final-24h https://github.com/smallheightchenshiwei/EGO1_CPU.git
cd EGO1_CPU
```

如果 A 已经克隆过仓库：

```bash
git fetch origin
git checkout work/final-24h
git pull --ff-only origin work/final-24h
```

---

## 7. 已知限制

- 流水线分支在 EX 级解析，跳转成功有 2 个周期的冲刷代价；没有分支预测
- 除法/取余为组合逻辑，EX 级路径较长，因此开发板顶层使用 1 MHz CPU 时钟；
  若需更高主频，需要把除法器改为多周期实现并增加相应暂停控制
- 仅实现课程要求的 24 条指令，不含中断、异常、Cache、MMU、乘累加等
- 指令 ROM/数据 RAM 均为 256 × 32 位
- 学号只用于 Testbench 的确定性数据生成，不参与功能 RTL
- 开发板引脚已与 EGO1 官方定义核对，并完成第一次实机测试
- 实机测试目前只完成第一次功能验证，尚未进行长期稳定性、断电后 SPI Flash 自启动验证；
  当前 Bitstream 通过 JTAG 下载，掉电后不保存
- DRC 报告中的 12 条 DSP 流水级建议未处理，不影响当前 1 MHz CPU 时钟下的功能

---

## 8. 最终交付与课程报告说明

- 工程功能基线提交：`8d6416e1cf5db3ab681fe24a6c613fd923eb352b`
  （五级流水线验证、Bitstream、约束、仿真报告均已在该提交中）
- 本次文档更新提交：当前分支 `work/final-24h` 的 HEAD，见最终交付说明或 `git log -1`
- 最终测试报告：[doc/最终测试报告.md](doc/最终测试报告.md)
- 完整文件清单：[doc/项目文件清单.md](doc/项目文件清单.md)
- 本次更新仅修改 README、最终测试报告、文件清单等文档，并保留模板参考文件；
  未修改 RTL、XDC、Vivado 工程、Bitstream 或既有仿真报告
- 已推送至远程 `work/final-24h`；未覆盖 `dev_A`、`dev_B`；备份分支和两个 stash 均保留

课程设计报告模板及提交要求已同步到工作区：

- [2026.12系统硬件综合设计报告模板.docx](实验报告模板及要求/2026.12系统硬件综合设计报告模板.docx)
- [课程设计报告提交时间和报告格式要求通知.docx](实验报告模板及要求/课程设计报告提交时间和报告格式要求通知.docx)

按课程要求，正式用于提交的课程设计报告必须由学生本人独立撰写，不能直接用
AI 生成提交版本。本仓库交付的 [doc/最终测试报告.md](doc/最终测试报告.md)
是项目层面的最终测试与验收报告，不是课程设计报告提交版。正式提交前还需要
学生本人按模板补充：CPU 数据通路图、Vivado 运行截图及波形文字说明、开发板
实验照片、核心代码与测试程序汇编附录、原创性声明和签名等。课程设计报告只需
提交 Word 版，命名方式为 `学号-姓名-班级-系统硬件综合设计报告.docx`，
具体提交时间和方式以通知文件为准。

---

## 9. 最终答辩分工（最终版）

自 2026-12-17 起原有 24 条分工生效，2026-12-18 最终确认新增 8 条分工；不再沿用旧版设计文档中的 A/B 分工安排。

**原有 24 条分工（已实现，保持不变）**

- **A 负责 12 条**：  
  `ADD.W`、`SUB.W`、`ADDI.W`、`SLT`、`AND`、`OR`、`XOR`、`MUL.W`、`DIV.W`、`MOD.W`、`LU12I.W`、`SLLI.W`
- **B 负责 12 条**：  
  `SLL.W`、`SRL.W`、`SRA.W`、`ANDI`、`ORI`、`LD.W`、`ST.W`、`BEQ`、`BNE`、`BLT`、`B`、`BL`
- **共同负责**：CPU 总体架构、五级流水线、冒险处理、整机仿真、FPGA 下载测试、文档与答辩材料

**新增 8 条分工（2026-12-18 最终确认，待实现）**

- **A 新增 4 条**：`SLTU`、`SLTI`、`NOR`、`ANDN`
- **B 新增 4 条**：`ORN`、`XORI`、`SRLI.W`、`SRAI.W`

**最终答辩掌握范围**

- 新增 8 条实现后，每人直接负责：原有 12 条 + 新增 4 条 = **16 条**
- 后续互学：每人从对方负责的指令中选 4 条，具体 4 条待定
- 最终每人掌握：**20 条**（16 条直接负责 + 4 条互学）
- **当前实现状态**：RTL、测试、Bitstream 和当前答辩 PPT 仍是 24 条版本；新增 8 条尚未实现、尚未测试，不能写成已经完成，也不能修改现有 24 条的 17 个 Testbench / 792 PASS 统计

注意：

- 最终答辩分工**不等于**历史代码作者归属；历史实现贡献按 Git 记录单独说明。
- 旧版文档中的 MUL.W/DIV.W/MOD.W/SLLI.W 曾归 B，ANDI/ORI/LD.W/ST.W 曾归 A，
  原有 24 条最终答辩版已按上述列表调整。
- 旧版设计文档中的“A 主导前递优化、B 主导分支/除法器优化”属于历史计划性表述，
  不能直接作为已证实的个人贡献使用。
- 仓库中包含旧版分工的两份历史设计文档已在顶部标注“历史文档说明”；现有 24 条 PPT
  与后续新增 8 条实现后的材料，均以本节和分工口径文档为准。

完整对照、历史 Git 证据、逐指令来源、讲稿与问答口径见：
[doc/最终答辩分工与统一口径.md](doc/最终答辩分工与统一口径.md)。
