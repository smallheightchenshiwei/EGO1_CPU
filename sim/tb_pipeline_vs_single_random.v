`timescale 1ns / 1ps

// =====================================================================
// tb_pipeline_vs_single_random.v
// 五级流水线 vs 单周期 CPU 差分整机随机测试
//
// 数据来源与生成方法（完整学号作为确定性种子）:
//   A 学号 = 2024218721，B 学号 = 2024218708
//   两位学生的完整学号分别作为两个 32 位 LCG 的初值:
//       state = state * 1664525 + 1013904223  (mod 2^32)
//   每次需要测试数据时调用对应学生的 LCG，并用其输出生成:
//       * 32 位常量的高 20 位 / 低 12 位（LU12I.W + ORI 装入寄存器）
//       * 12 位立即数（ADDI.W / ANDI / ORI）
//       * 5 位移位量（SLLI.W）
//       * 20 位立即数（LU12I.W）
//       * 字对齐访存偏移（LD.W / ST.W）
//   因此仿真结果完全确定，与时间无关，且学号只出现在本 Testbench 中。
//
// 个性化数据配额:
//   每个阶段生成 101 个指令操作数数据: A 占 50 个，B 占 51 个
//   （奇数时 B 多 1 个）；另每个阶段 16 个 32 位初始常量，A/B 各 8 个。
//   两个阶段合计 A=116，B=118，总数 234，基本各占一半、B 略多。
//   每一阶段都是 A、B 数据共同参与的整机测试，同时保留固定边界寄存器:
//       r17=0, r18=1, r19=-1, r20=0x80000000,
//       r21=0x7FFFFFFF, r22=0xFFFFF000
//
// 检查方法:
//   同一机器码同时装入单周期 CPU 与五级流水线 CPU，运行足够周期后
//   逐项比较 32 个寄存器和 256 个数据 RAM 字。流水线中的 forwarding、
//   load-use 暂停、乘法、除法、取余、访存均被随机依赖链覆盖。
//   分支/跳转由 tb_pipeline_cpu_hazard.v 单独定向验证。
// =====================================================================
module tb_pipeline_vs_single_random;

    reg clk;
    reg reset;

    wire [31:0] ref_pc;
    wire [31:0] ref_inst;
    wire [31:0] pipe_pc;
    wire [31:0] pipe_inst;
    wire [31:0] pipe_wb_data;
    wire [4:0]  pipe_wb_reg;

    integer i;
    integer phase;
    integer pass_count;
    integer fail_count;

    // 原始测试数据计数器（最终统计用）
    integer a_data_count;
    integer b_data_count;

    // LCG 状态与当前测试数据
    reg [31:0] lcg_a;
    reg [31:0] lcg_b;

    localparam [31:0] ID_A = 32'd2024218721;
    localparam [31:0] ID_B = 32'd2024218708;

    // 生成的程序镜像
    reg [31:0] prog [0:255];
    integer pc_idx;

    // -------------------- 指令编码常量 --------------------
    localparam [16:0] OP_ADD = 17'b00000000000100000;
    localparam [16:0] OP_SUB = 17'b00000000000100010;
    localparam [16:0] OP_SLT = 17'b00000000000100100;
    localparam [16:0] OP_AND = 17'b00000000000101001;
    localparam [16:0] OP_OR  = 17'b00000000000101010;
    localparam [16:0] OP_XOR = 17'b00000000000101011;
    localparam [16:0] OP_SLL = 17'b00000000000101110;
    localparam [16:0] OP_SRL = 17'b00000000000101111;
    localparam [16:0] OP_SRA = 17'b00000000000110000;
    localparam [16:0] OP_MUL = 17'b00000000000111000;
    localparam [16:0] OP_DIV = 17'b00000000001000000;
    localparam [16:0] OP_MOD = 17'b00000000001000001;
    localparam [16:0] OP_SLTU = 17'b00000000000100101;
    localparam [16:0] OP_NOR  = 17'b00000000000101000;
    localparam [16:0] OP_ANDN = 17'b00000000000101101;
    localparam [16:0] OP_ORN  = 17'b00000000000101100;
    localparam [16:0] OP_SRLI = 17'b00000000010001001;
    localparam [16:0] OP_SRAI = 17'b00000000010010001;
    localparam [9:0]  OP_ADDI = 10'b0000001010;
    localparam [9:0]  OP_ANDI = 10'b0000001101;
    localparam [9:0]  OP_ORI  = 10'b0000001110;
    localparam [9:0]  OP_SLTI = 10'b0000001000;
    localparam [9:0]  OP_XORI = 10'b0000001111;
    localparam [9:0]  OP_LD   = 10'b0010100010;
    localparam [9:0]  OP_ST   = 10'b0010100110;
    localparam [5:0]  OP_B    = 6'b010100;

    // -------------------- 参考 CPU 与被测 CPU --------------------
    single_cycle_cpu u_ref (
        .clk(clk),
        .reset(reset),
        .debug_pc(ref_pc),
        .debug_inst(ref_inst)
    );

    pipeline_cpu u_pipe (
        .clk(clk),
        .reset(reset),
        .debug_pc(pipe_pc),
        .debug_inst(pipe_inst),
        .debug_wb_data(pipe_wb_data),
        .debug_wb_reg(pipe_wb_reg)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // -------------------- 编码函数 --------------------
    function [31:0] enc3r;
        input [16:0] op;
        input [4:0] rd;
        input [4:0] rj;
        input [4:0] rk;
        begin
            enc3r = {op, rk, rj, rd};
        end
    endfunction

    function [31:0] enc_i12;
        input [9:0] op;
        input [4:0] rd;
        input [4:0] rj;
        input [11:0] imm;
        begin
            enc_i12 = {op, imm, rj, rd};
        end
    endfunction

    function [31:0] enc_lu12;
        input [4:0] rd;
        input [19:0] imm;
        begin
            enc_lu12 = {7'b0001010, imm, rd};
        end
    endfunction

    function [31:0] enc_slli;
        input [4:0] rd;
        input [4:0] rj;
        input [4:0] shamt;
        begin
            enc_slli = {17'b00000000010000001, shamt, rj, rd};
        end
    endfunction

    function [31:0] enc_2ri5;
        input [16:0] op;
        input [4:0] rd;
        input [4:0] rj;
        input [4:0] shamt;
        begin
            enc_2ri5 = {op, shamt, rj, rd};
        end
    endfunction

    function [31:0] enc_b26;
        input [5:0] op;
        input [25:0] offset;
        begin
            enc_b26 = {op, offset[15:0], offset[25:16]};
        end
    endfunction

    // -------------------- LCG --------------------
    task next_a;
        begin
            lcg_a = lcg_a * 32'd1664525 + 32'd1013904223;
        end
    endtask

    task next_b;
        begin
            lcg_b = lcg_b * 32'd1664525 + 32'd1013904223;
        end
    endtask

    // -----------------------------------------------------------------
    // 生成一个阶段的程序（最多 256 条指令）
    //   r1..r16 : A/B 初始 32 位测试常量（交替）
    //   r17..r22: 固定边界数据
    //   r23..r27: 随机写回的目的寄存器（形成长依赖链）
    //   r28     : 数据 RAM 基址 256
    // -----------------------------------------------------------------
    task generate_phase;
        input integer ph;
        integer k;
        integer idx;
        integer use_a;
        integer have_dest;
        integer scratch_ctr;
        integer cat;
        integer rt_sel;
        reg [31:0] rnd;
        reg [4:0] last_dest;
        reg [4:0] rd_sel;
        reg [4:0] use_reg;
        reg [4:0] rt_rd;
        reg [4:0] rt_rs1;
        reg [4:0] rt_rs2;
        reg [16:0] rt_opcode;
        reg [11:0] imm12;
        begin
            for (k = 0; k < 256; k = k + 1)
                prog[k] = 32'b0;
            pc_idx = 0;
            have_dest = 0;
            last_dest = 5'd0;
            scratch_ctr = 0;

            // ---- 初始 32 位常量: r1..r16 交替 A/B ----
            for (k = 0; k < 16; k = k + 1) begin
                use_a = ((k % 2) == 0);
                if (use_a) begin
                    next_a;
                    rnd = lcg_a;
                    a_data_count = a_data_count + 1;
                end
                else begin
                    next_b;
                    rnd = lcg_b;
                    b_data_count = b_data_count + 1;
                end
                prog[pc_idx] = enc_lu12(k + 1, rnd[31:12]);
                pc_idx = pc_idx + 1;
                prog[pc_idx] = enc_i12(OP_ORI, k + 1, k + 1, rnd[11:0]);
                pc_idx = pc_idx + 1;
            end

            // ---- 固定边界数据 ----
            prog[pc_idx] = enc_i12(OP_ADDI, 5'd17, 5'd0, 12'd0);      //  0
            pc_idx = pc_idx + 1;
            prog[pc_idx] = enc_i12(OP_ADDI, 5'd18, 5'd0, 12'd1);      //  1
            pc_idx = pc_idx + 1;
            prog[pc_idx] = enc_i12(OP_ADDI, 5'd19, 5'd0, 12'hFFF);    // -1
            pc_idx = pc_idx + 1;
            prog[pc_idx] = enc_lu12(5'd20, 20'h80000);                // 0x80000000
            pc_idx = pc_idx + 1;
            prog[pc_idx] = enc_lu12(5'd21, 20'h7FFFF);                // 0x7FFFF000
            pc_idx = pc_idx + 1;
            prog[pc_idx] = enc_i12(OP_ORI, 5'd21, 5'd21, 12'hFFF);    // 0x7FFFFFFF
            pc_idx = pc_idx + 1;
            prog[pc_idx] = enc_lu12(5'd22, 20'hFFFFF);                // 0xFFFFF000
            pc_idx = pc_idx + 1;
            prog[pc_idx] = enc_i12(OP_ADDI, 5'd28, 5'd0, 12'd256);    // 数据 RAM 基址
            pc_idx = pc_idx + 1;

            // ---- 101 个个性化数据项, idx=奇数用 A, 偶数用 B ----
            // A: 50 项, B: 51 项（奇数时 B 多 1 项）
            for (idx = 0; idx < 101; idx = idx + 1) begin
                use_a = ((idx % 2) == 1);
                if (use_a) begin
                    next_a;
                    rnd = lcg_a;
                    a_data_count = a_data_count + 1;
                end
                else begin
                    next_b;
                    rnd = lcg_b;
                    b_data_count = b_data_count + 1;
                end

                scratch_ctr = scratch_ctr + 1;
                rd_sel = 5'd23 + (scratch_ctr % 5);
                use_reg = have_dest ? last_dest : 5'd17;

                // 第一条: 使用该测试数据的 I 型/访存指令
                cat = idx % 12;
                case (cat)
                    0: begin // ADDI.W
                        prog[pc_idx] = enc_i12(OP_ADDI, rd_sel, use_reg, rnd[11:0]);
                        pc_idx = pc_idx + 1;
                        last_dest = rd_sel;
                        have_dest = 1;
                    end
                    1: begin // ANDI
                        prog[pc_idx] = enc_i12(OP_ANDI, rd_sel, use_reg, rnd[11:0]);
                        pc_idx = pc_idx + 1;
                        last_dest = rd_sel;
                        have_dest = 1;
                    end
                    2: begin // ORI
                        prog[pc_idx] = enc_i12(OP_ORI, rd_sel, use_reg, rnd[11:0]);
                        pc_idx = pc_idx + 1;
                        last_dest = rd_sel;
                        have_dest = 1;
                    end
                    3: begin // SLLI.W
                        prog[pc_idx] = enc_slli(rd_sel, use_reg, rnd[4:0]);
                        pc_idx = pc_idx + 1;
                        last_dest = rd_sel;
                        have_dest = 1;
                    end
                    4: begin // LU12I.W
                        prog[pc_idx] = enc_lu12(rd_sel, rnd[19:0]);
                        pc_idx = pc_idx + 1;
                        last_dest = rd_sel;
                        have_dest = 1;
                    end
                    5: begin // LD.W，基址固定 r28
                        imm12 = {rnd[9:0], 2'b00};
                        prog[pc_idx] = enc_i12(OP_LD, rd_sel, 5'd28, imm12);
                        pc_idx = pc_idx + 1;
                        last_dest = rd_sel;
                        have_dest = 1;
                    end
                    6: begin // ST.W，基址固定 r28
                        imm12 = {rnd[9:0], 2'b00};
                        prog[pc_idx] = enc_i12(OP_ST, use_reg, 5'd28, imm12);
                        pc_idx = pc_idx + 1;
                    end
                    7: begin // SLTI
                        prog[pc_idx] = enc_i12(OP_SLTI, rd_sel, use_reg, rnd[11:0]);
                        pc_idx = pc_idx + 1;
                        last_dest = rd_sel;
                        have_dest = 1;
                    end
                    8: begin // XORI
                        prog[pc_idx] = enc_i12(OP_XORI, rd_sel, use_reg, rnd[11:0]);
                        pc_idx = pc_idx + 1;
                        last_dest = rd_sel;
                        have_dest = 1;
                    end
                    9: begin // SRLI.W
                        prog[pc_idx] = enc_2ri5(OP_SRLI, rd_sel, use_reg, rnd[4:0]);
                        pc_idx = pc_idx + 1;
                        last_dest = rd_sel;
                        have_dest = 1;
                    end
                    10: begin // SRAI.W
                        prog[pc_idx] = enc_2ri5(OP_SRAI, rd_sel, use_reg, rnd[4:0]);
                        pc_idx = pc_idx + 1;
                        last_dest = rd_sel;
                        have_dest = 1;
                    end
                    default: begin // ADDI.W，使用随机数据的另外 12 位
                        prog[pc_idx] = enc_i12(OP_ADDI, rd_sel, use_reg, rnd[27:16]);
                        pc_idx = pc_idx + 1;
                        last_dest = rd_sel;
                        have_dest = 1;
                    end
                endcase

                // 第二条: 依赖上一条目的寄存器结果的 R 型指令
                // 该条目的 rs2 循环覆盖 r1..r22（A/B 常量 + 边界值）
                scratch_ctr = scratch_ctr + 1;
                rt_rd = 5'd23 + (scratch_ctr % 5);
                rt_rs1 = have_dest ? last_dest : 5'd17;
                rt_rs2 = 5'd1 + (idx % 22);
                rt_sel = rnd[15:12];
                case (rt_sel)
                    0:  rt_opcode = OP_ADD;
                    1:  rt_opcode = OP_SUB;
                    2:  rt_opcode = OP_SLT;
                    3:  rt_opcode = OP_AND;
                    4:  rt_opcode = OP_OR;
                    5:  rt_opcode = OP_XOR;
                    6:  rt_opcode = OP_SLL;
                    7:  rt_opcode = OP_SRL;
                    8:  rt_opcode = OP_SRA;
                    9:  rt_opcode = OP_MUL;
                    10: rt_opcode = OP_DIV;
                    11: rt_opcode = OP_MOD;
                    12: rt_opcode = OP_SLTU;
                    13: rt_opcode = OP_NOR;
                    14: rt_opcode = OP_ANDN;
                    default: rt_opcode = OP_ORN;
                endcase
                prog[pc_idx] = enc3r(rt_opcode, rt_rd, rt_rs1, rt_rs2);
                pc_idx = pc_idx + 1;
                last_dest = rt_rd;
                have_dest = 1;
            end

            // ---- 结束自循环 ----
            prog[pc_idx] = enc_b26(OP_B, 26'd0);
            pc_idx = pc_idx + 1;

            if (pc_idx > 256) begin
                $display("[FAIL] Phase %0d program overflow: %0d instructions",
                         ph, pc_idx);
                fail_count = fail_count + 1;
            end
            else begin
                $display("[INFO] Phase %0d generated %0d instructions, A=%0d B=%0d cumulative data",
                         ph, pc_idx, a_data_count, b_data_count);
            end
        end
    endtask

    // -------------------- 装载与清理 --------------------
    task load_program;
        integer k;
        begin
            for (k = 0; k < 256; k = k + 1) begin
                u_ref.u_inst_rom.rom[k]  = prog[k];
                u_pipe.u_inst_rom.rom[k] = prog[k];
            end
        end
    endtask

    task clear_memories;
        integer k;
        begin
            for (k = 0; k < 256; k = k + 1) begin
                u_ref.u_data_ram.mem[k]  = 32'b0;
                u_pipe.u_data_ram.mem[k] = 32'b0;
            end
        end
    endtask

    task run_cycles;
        input integer n;
        begin
            repeat (2) @(posedge clk);
            @(negedge clk);
            reset = 1'b0;
            repeat (n) begin
                @(posedge clk);
                #1;
            end
        end
    endtask

    // -------------------- 比较架构状态 --------------------
    task compare_state;
        input integer ph;
        integer k;
        integer local_fail;
        begin
            local_fail = 0;
            for (k = 0; k < 32; k = k + 1) begin
                if (u_ref.u_regfile.registers[k] === u_pipe.u_regfile.registers[k]) begin
                    pass_count = pass_count + 1;
                end
                else begin
                    fail_count = fail_count + 1;
                    local_fail = local_fail + 1;
                    $display("[FAIL] Phase %0d reg r%0d ref=%h pipe=%h",
                             ph, k, u_ref.u_regfile.registers[k],
                             u_pipe.u_regfile.registers[k]);
                end
            end
            for (k = 0; k < 256; k = k + 1) begin
                if (u_ref.u_data_ram.mem[k] === u_pipe.u_data_ram.mem[k]) begin
                    pass_count = pass_count + 1;
                end
                else begin
                    fail_count = fail_count + 1;
                    local_fail = local_fail + 1;
                    $display("[FAIL] Phase %0d mem[%0d] ref=%h pipe=%h",
                             ph, k, u_ref.u_data_ram.mem[k],
                             u_pipe.u_data_ram.mem[k]);
                end
            end
            $display("[INFO] Phase %0d state comparison done, mismatches=%0d",
                     ph, local_fail);
        end
    endtask

    // =================================================================
    initial begin
        pass_count = 0;
        fail_count = 0;
        a_data_count = 0;
        b_data_count = 0;
        reset = 1'b1;
        lcg_a = ID_A;
        lcg_b = ID_B;
        #2;

        for (phase = 1; phase <= 2; phase = phase + 1) begin
            // 复位期间生成并装载程序、清空两个数据存储器
            reset = 1'b1;
            @(posedge clk);
            #1;
            generate_phase(phase);
            load_program;
            clear_memories;

            // 运行足够周期，使两条流水线中的程序都执行完并停在 B 0
            run_cycles(1200);

            compare_state(phase);
        end

        $display("");
        $display("===== RANDOM DIFFERENTIAL TEST SUMMARY =====");
        $display("A data items used = %0d", a_data_count);
        $display("B data items used = %0d", b_data_count);
        $display("Total data items  = %0d", a_data_count + b_data_count);
        $display("PASS = %0d", pass_count);
        $display("FAIL = %0d", fail_count);
        $display("============================================");
        if (fail_count == 0)
            $display("PIPELINE VS SINGLE-CYCLE RANDOM TEST PASSED!");
        else
            $display("PIPELINE VS SINGLE-CYCLE RANDOM TEST FAILED!");

        $finish;
    end

endmodule
