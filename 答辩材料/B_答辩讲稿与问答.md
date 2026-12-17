# B_答辩讲稿与问答

> 使用前先看：最终答辩分工使用**最终版**，不再使用旧设计文档中的 A/B 分工。
> 最终答辩职责不等于历史代码作者归属；历史贡献按 Git 记录如实说明。
> 本文件把“最终负责内容”“历史实现贡献”“共同集成工作”分开写。答辩时按此口径讲。
> 最终推荐答辩 PPT：`答辩材料/EGO1_32位五级流水线CPU_答辩_最终推荐版.pptx`。
> 联合答辩逐页分工见：[A_B逐页答辩分工与时间安排.md](A_B逐页答辩分工与时间安排.md)。

---

## 0. 联合答辩出场顺序（与逐页分工文件一致）

本节是实际登台时的出场顺序，B 合计约 5:00。第 1 节的完整五分钟讲稿用于个人练习和问答准备；联合答辩时不要求把完整讲稿逐字念完。

| 页码 | 我负责的内容 | 我的时间 |
|---:|---|---:|
| 2 | 课程设计任务与技术指标（补充测试指标） | 0:15 |
| 3 | CPU 总体结构（补充 branch_unit、Data RAM） | 0:10 |
| 4 | 五级流水线与流水寄存器（主讲） | 0:40 |
| 5 | 数据通路与控制信号（补充立即数/访存/分支控制） | 0:15 |
| 6 | 数据冒险（主讲） | 0:45 |
| 7 | 控制冒险（主讲） | 0:45 |
| 8 | A 负责的 12 条指令（补充 divider 历史来源） | 0:05 |
| 9 | B 负责的 12 条指令（主讲） | 0:55 |
| 10 | 仿真验证（主讲） | 0:35 |
| 11 | FPGA 实现与实测（补充板级自检覆盖） | 0:10 |
| 12 | 总结（主讲） | 0:25 |
|  | **合计** | **5:00** |

---

## 1. 五分钟完整准备版讲稿（个人练习用）

各位老师好，我是 B。我们组的题目是“基于 EGO1 的 32 位五级流水线 CPU 设计”。最终答辩中，我主负责 12 条指令：SLL.W、SRL.W、SRA.W、ANDI、ORI、LD.W、ST.W、BEQ、BNE、BLT、B、BL；同时我和 A 共同负责 CPU 总体架构、五级流水线、冒险处理、整机仿真、FPGA 测试和文档。

先介绍整体结构。CPU 采用五级流水线：IF 取指、ID 译码、EX 执行、MEM 访存、WB 写回。IF 级由 PC 给地址，指令 ROM 读出指令并计算 PC+4。ID 级由 Decoder 译码、生成控制信号，寄存器堆读出两个源寄存器，同时检测 load-use 冒险。EX 级用前递单元选择操作数，ALU 做运算，除法器做除法和取模，分支单元做分支判断。MEM 级读写数据 RAM，WB 级选择最终结果写回寄存器堆。每级之间都有流水寄存器，保存数据和这一级之后需要的控制信号。

冒险处理也是我们共同完成的。数据冒险方面，EX/MEM 和 MEM/WB 可以把结果前递回 EX，优先级是 EX/MEM 高于 MEM/WB；load-use 必须暂停一拍，因为 load 的数据要等 MEM 结束才出来；WB→ID 旁路解决相隔 3 条指令的 RAW。控制冒险方面，分支在 EX 级判定，跳转成功时冲刷 IF/ID 和 ID/EX，PC 跳到目标，因此跳转成功有两个周期的代价，我们没有做分支预测。

下面重点讲我负责的 12 条指令。SLL.W、SRL.W、SRA.W 是移位指令，ALU 取第二个源操作数的低 5 位作为移位量。SLL.W 逻辑左移；SRL.W 逻辑右移，高位补 0；SRA.W 算术右移，用符号位填充高位。ANDI 和 ORI 是立即数逻辑运算，12 位立即数做零扩展，再和源寄存器做按位与或按位或。LD.W 和 ST.W 是访存指令：地址等于基址寄存器 rj 加符号扩展的 12 位立即数；LD.W 在 MEM 级从数据 RAM 读出，在 WB 写回；ST.W 把前递后的数据在 MEM 级写入数据 RAM。LD.W 和 ST.W 需要的数据 RAM 是 256 个 32 位字，异步读、同步写。

分支指令方面，BEQ、BNE、BLT 都进入分支单元 branch_unit。BEQ 判断两个操作数相等则跳转，BNE 判断不相等则跳转，BLT 是有符号比较，小于则跳转。目标地址是 PC 加符号扩展后的偏移量；偏移量在 Decoder 中已经拼好并左移 2 位。跳转成功时，后面的错误路径要被清空，保证不写寄存器也不写内存。B 是无条件跳转，BL 也是无条件跳转，但 BL 会把 PC+4 作为链接地址写入 r1；这通过 wb_sel 选择 PC+4 在 WB 级写回完成。

验证方面，项目有 17 个 Testbench，792 项检查，0 失败、0 异常。与我负责内容直接相关的测试包括：分支单元测试、数据 RAM 测试、ALU 移位测试、译码器测试，以及单周期和流水线的 basic、boundary、branch 整机测试；冒险专项里也覆盖了 load-use 分支、BL 链接值前递和错误路径 store 冲刷。随机差分测试有 576 项状态比较，使用 A、B 学号生成数据，A 有 116 项、B 有 118 项数据。开发板自检程序覆盖全部 24 条指令，166 条指令、28 项检查；在 EGO1 开发板上 LED 显示 1010_0101，也就是 0xA5，第一次实机测试通过。

最后说明历史口径：最终答辩分工只是职责分配，不等于历史代码作者归属。按 Git 记录，B 分支的 branch_unit.v、divider.v 文件进入了最终 RTL；但是 SLL/SRL/SRA、ANDI/ORI、LD/ST 的当前最终 ALU、Decoder、Data RAM 逻辑来自 A 分支。B 分支自己的 ALU/Decoder 版本保留在历史中，没有进入最终合并。B 在最终答辩中负责这些指令的讲解，但不会把 A 分支的代码说成自己历史独立编写的。五级流水线、前递、FPGA 顶层和自检程序是后期共同集成工作。我的汇报到这里，谢谢老师。

---

## 2. B 最终负责的 12 条指令：原理与实现路径

> 下表的“验证”列是**共享测试**，不是 B 独立测试记录。项目组没有按个人拆分的个人测试程序。

| 指令 | 作用 | 实现路径/关键点 | 共享验证 |
|---|---|---|---|
| SLL.W | rd = rj << rk[4:0] | ALU_SLL；移位量取 rk 低 5 位 | tb_alu、基本整机、自检、随机差分 |
| SRL.W | rd = rj >> rk[4:0]（逻辑右移，高位补 0） | ALU_SRL | tb_alu、边界整机、自检、随机差分 |
| SRA.W | rd = 有符号 rj >>> rk[4:0]（符号位填充） | ALU_SRA，使用 `$signed` | tb_alu、边界整机、自检、随机差分 |
| ANDI | rd = rj & 零扩展(ui12) | Decoder 零扩展 12 位立即数；alu_src_imm；ALU_AND | tb_decoder、基本整机、自检、随机差分 |
| ORI | rd = rj \| 零扩展(ui12) | Decoder 零扩展；alu_src_imm；ALU_OR | tb_decoder、基本整机、自检、随机差分 |
| LD.W | rd = 数据 RAM[rj + 符号扩展(si12)] | EX 算地址；MEM 读数据 RAM；wb_sel 选访存数据写回 | tb_data_ram、基本整机、自检、随机差分 |
| ST.W | 数据 RAM[rj + 符号扩展(si12)] = rd 的数据 | EX 算地址；store 数据取前递后的 ex_src2；MEM 同步写 | tb_data_ram、基本整机、自检、随机差分 |
| BEQ | 相等则跳转 | branch_unit 比较；目标 = PC+imm | tb_branch_unit、单周期/流水线 branch、自检 |
| BNE | 不相等则跳转 | branch_unit 比较；目标 = PC+imm | tb_branch_unit、单周期/流水线 branch、自检 |
| BLT | 有符号小于则跳转 | branch_unit 用 `$signed` 比较；目标 = PC+imm | tb_branch_unit、单周期/流水线 branch、自检 |
| B | 无条件跳转 | branch_type=BR_B；branch_unit 始终 redirect；目标 = PC+imm | tb_branch_unit、单周期/流水线 branch、自检 |
| BL | 无条件跳转并写链接地址 | branch_type=BR_BL；PC+4 经 wb_sel=PC4 写入 r1 | tb_branch_unit、单周期/流水线 branch、自检 |

---

## 3. B 需要掌握的个人重点模块

### ALU 的移位通路

- 输入：`src1`、`src2`、`alu_ctrl`
- 输出：`result`
- SLL/SRL/SRA 使用 `src2[4:0]` 作为移位量
- SRA 使用 `$signed(src1) >>> src2[4:0]`，保证负数右移高位补 1
- 历史：最终 `alu.v` 逻辑来自 A 分支；B 分支历史中也有自己的 ALU 版本，但未进入最终合并

### Decoder 的立即数通路

- 输入：32 位 `inst`
- 输出：寄存器地址、`imm`、`alu_ctrl`、`alu_src_imm`、`mem_we`、`mem_re`、`wb_sel`、`branch_type` 等
- ANDI/ORI 的 12 位立即数零扩展
- LD/ST 的 12 位立即数符号扩展
- 分支偏移量在 Decoder 中拼接并符号扩展
- 历史：最终 `decoder.v` 逻辑来自 A 分支

### Data RAM（数据存储器）

- 输入：`clk`、`we`、`addr`、`wdata`
- 输出：`rdata`
- 256 × 32 位；异步读，同步写
- 地址取 `addr[9:2]`，即按字寻址
- 历史：最终 `data_ram.v` 逻辑来自 A 分支

### Branch Unit（分支单元）

- 输入：`branch_type`、`pc`、`imm`、`src1`、`src2`
- 输出：`redirect_en`、`redirect_addr`
- BEQ/BNE 相等比较；BLT 有符号比较；B/BL 无条件跳转
- `redirect_addr = pc + imm`
- 历史：最终 `branch_unit.v` 来自 B 分支（A 的 `08c20fc` 提交原样导入）

### 流水寄存器

- IF/ID：PC、PC+4、指令
- ID/EX：源操作数值、rd、imm、控制
- EX/MEM：运算结果、store 数据、PC+4、控制
- MEM/WB：写回数据、rd、reg_we

---

## 4. 相关测试如何验证 B 的 12 条指令

- `tb_branch_unit`：13 项分支测试，覆盖 BEQ/BNE/BLT/B/BL、正负偏移和非法类型
- `tb_data_ram`：7 项读写测试，覆盖数据 RAM 地址和写入数据
- `tb_alu`：ALU 包含移位等运算
- `tb_decoder`：25 项译码测试，覆盖 24 条指令和非法指令
- 单周期整机：`tb_single_cycle_cpu_basic/boundary/branch`
- 流水线整机：`tb_pipeline_cpu_basic/boundary/branch`
- 冒险专项：`tb_pipeline_cpu_hazard`，包括 load-use 分支、BL 链接值前递、错误路径 store 冲刷
- 板级自检程序仿真：`tb_pipeline_cpu_board`
- 随机差分：`tb_pipeline_vs_single_random`（覆盖非分支指令，分支由定向测试覆盖）
- 最终结果：17 个 Testbench，792 PASS / 0 FAIL / 0 异常

个人指令数量口径：

- A、B 最终各主负责 12 条
- 小组整体实现/验证 24 条
- 现有测试为共享测试；没有 A 专用/B 专用的独立测试程序
- 792 是检查项数量，不是 792 条指令
- 如果老师要求独立个人测试记录，需要如实说明当前仓库没有，需另行确认或补充真实材料

---

## 5. B 部分常见问题与简洁回答

**问：你负责的 12 条有哪些？**
答：SLL.W、SRL.W、SRA.W、ANDI、ORI、LD.W、ST.W、BEQ、BNE、BLT、B、BL。

**问：SLL、SRL、SRA 的移位量是多少位？**
答：取第二个源寄存器 rk 的低 5 位，即 `src2[4:0]`，因为 32 位数据最多移 31 位。

**问：SRA 和 SRL 有什么区别？**
答：SRL 是逻辑右移，高位补 0；SRA 是算术右移，用符号位填充高位，所以负数右移仍保持负数。

**问：ANDI/ORI 的立即数符号扩展还是零扩展？**
答：零扩展，取 12 位 ui12 前面补 20 个 0；这与 ADDI/LD/ST 的符号扩展不同。

**问：LD.W/ST.W 的地址怎么算？**
答：地址 = rj + 符号扩展后的 12 位立即数；在 EX 级由 ALU 算出，MEM 级访问数据 RAM。

**问：ST.W 的写入数据从哪里来？**
答：ST.W 的 rd 字段是待写入的数据；它作为第二个源寄存器，经过 EX 级前递后，放入 EX/MEM，在 MEM 级写入数据 RAM。

**问：BEQ/BNE/BLT 在哪里比较？**
答：在 EX 级的 branch_unit 比较前递后的操作数；目标地址是 PC 加 Decoder 已经拼好的偏移量。

**问：跳转成功后为什么后面的指令不能执行？**
答：它们是按顺序取进来的错误路径指令；如果继续执行，可能会错误地写寄存器或写内存，所以必须 Flush IF/ID 和 ID/EX。

**问：BL 的链接地址是什么？**
答：PC+4，写入 r1。通过 Decoder 的 wb_sel=PC4，让 PC+4 经 EX/MEM、MEM/WB 到 WB 级写回。

**问：你的历史贡献是什么？**
答：按 Git 记录，B 分支提交包含自己的 ALU/Data RAM/Decoder/Branch Unit/Divider 版本和测试；其中 `branch_unit.v`、`divider.v` 被 A 的 `08c20fc` 提交原样导入，最终 RTL 采用。最终合并的 ALU/Decoder/Data RAM 逻辑来自 A 分支，B 分支的对应版本保留在历史中但未进入最终合并。五级流水线后期整合是共同集成工作。

**问：SLL 等移位当前是 A 分支的 ALU 逻辑，为什么你负责？**
答：最终答辩分工是职责分配，不是历史作者归属。B 最终答辩负责这些指令的讲解和核对；B 历史中有自己的 ALU 版本，但不能把当前最终 A 分支的 ALU 逻辑说成自己历史独立编写的。答辩时我会明确区分。

**问：divider 是 B 的历史文件，为什么最终 A 负责 DIV/MOD？**
答：最终答辩分工由项目组重新确定，和 Git 历史作者不是一回事。B 的历史 divider 文件贡献会在历史贡献部分如实说明，最终答辩中 DIV/MOD 由 A 负责讲解。

**问：个人负责多少条指令？有没有个人独立测试？**
答：最终主负责 12 条；小组整体 24 条；现有测试是共享测试，没有单独的个人测试记录。792 是检查项数量，不是指令数量；不要把小组 24 条说成个人 24 条。

---

## 6. 必须掌握的共同问题

见 [共同答辩高频问题.md](共同答辩高频问题.md)。必须能回答：

1. 五级流水线各阶段作用
2. 前递优先级
3. load-use 为什么暂停
4. 分支为什么需要 Flush
5. stall 和 flush 优先级
6. WB→ID 旁路作用
7. 24 条指令的整体数据通路
8. 17 个 Testbench、792 PASS / 0 FAIL
9. EGO1 与 LED 0xA5 实测
10. 除法器实际实现方式（组合、非多周期）
11. 个人指令数量口径

---

## 7. 不能答错的技术细节

- 792 是检查项数，不是指令数；17 是 Testbench 数，不是指令种类。
- 最终答辩分工每人主负责 12 条；小组整体 24 条；不要混为“每人独立实现 24 条”。
- 当前不是多周期除法器；没有 busy/start/done。
- SRA 是算术右移，符号位填充；SRL 是逻辑右移，高位补 0。
- ANDI/ORI 零扩展；ADDI/LD/ST 符号扩展。
- BEQ/BNE/BLT 在 branch_unit 比较；BLT 有符号。
- 分支在 EX 解析，跳转成功 Flush IF/ID 和 ID/EX，2 周期代价，无分支预测。
- 错误路径上的 store 不会写数据 RAM。
- BL 的链接地址是 PC+4，写 r1。
- B 的历史 `branch_unit.v`、`divider.v` 文件有 Git 证据；但最终 ALU/Decoder/Data RAM 逻辑来自 A 分支；旧文档的“B 主导分支/除法器优化”是历史计划，不能直接作为已证实个人贡献。
- 不能声称有 CPI、加速比、面积优化比例的定量数据；本项目没有做这类对照实验。
- 五级流水线、前递、冒险处理、FPGA 顶层、自检程序是后期共同集成工作，不是个人 12 条指令分工能独占的内容。
