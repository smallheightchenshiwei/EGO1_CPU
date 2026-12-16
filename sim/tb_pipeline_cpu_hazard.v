`timescale 1ns / 1ps

// =====================================================================
// tb_pipeline_cpu_hazard.v
// 五级流水线冒险专项测试:
//   1. load-use 暂停（ALU、MUL、分支、store 数据、store 基址）
//   2. 相隔 3 条指令的 RAW 冒险（ID 级 WB 旁路）
//   3. 分支/跳转前递、错误路径冲刷、BL 链接值前递
//   4. 错误路径 store 必须被冲刷
// =====================================================================
module tb_pipeline_cpu_hazard;

    reg clk;
    reg reset;

    wire [31:0] debug_pc;
    wire [31:0] debug_inst;
    wire [31:0] debug_wb_data;
    wire [4:0]  debug_wb_reg;

    integer i;
    integer pass_count;
    integer fail_count;

    pipeline_cpu uut (
        .clk(clk),
        .reset(reset),
        .debug_pc(debug_pc),
        .debug_inst(debug_inst),
        .debug_wb_data(debug_wb_data),
        .debug_wb_reg(debug_wb_reg)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // -------------------- 指令编码函数 --------------------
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

    function [31:0] enc_b16;
        input [5:0] op;
        input [4:0] rj;
        input [4:0] rd;
        input [15:0] offset;
        begin
            enc_b16 = {op, offset, rj, rd};
        end
    endfunction

    function [31:0] enc_b26;
        input [5:0] op;
        input [25:0] offset;
        begin
            enc_b26 = {op, offset[15:0], offset[25:16]};
        end
    endfunction

    // -------------------- 操作码常量 --------------------
    localparam [16:0] OP_ADD = 17'b00000000000100000;
    localparam [16:0] OP_SUB = 17'b00000000000100010;
    localparam [16:0] OP_SLT = 17'b00000000000100100;
    localparam [16:0] OP_MUL = 17'b00000000000111000;
    localparam [16:0] OP_DIV = 17'b00000000001000000;
    localparam [16:0] OP_MOD = 17'b00000000001000001;
    localparam [9:0]  OP_ADDI = 10'b0000001010;
    localparam [9:0]  OP_LD   = 10'b0010100010;
    localparam [9:0]  OP_ST   = 10'b0010100110;
    localparam [5:0]  OP_BEQ  = 6'b010110;
    localparam [5:0]  OP_BNE  = 6'b010111;
    localparam [5:0]  OP_BLT  = 6'b011000;
    localparam [5:0]  OP_B    = 6'b010100;
    localparam [5:0]  OP_BL   = 6'b010101;

    // -------------------- 通用任务 --------------------
    task clear_all;
        begin
            for (i = 0; i < 256; i = i + 1) begin
                uut.u_inst_rom.rom[i] = 32'b0;
                uut.u_data_ram.mem[i] = 32'b0;
            end
        end
    endtask

    task prepare_phase;
        begin
            reset = 1'b1;
            @(posedge clk);
            #1;
            clear_all;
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

    task check_reg;
        input [4:0] addr;
        input [31:0] expected;
        input [255:0] test_name;
        begin
            if (uut.u_regfile.registers[addr] === expected) begin
                $display("[PASS] %0s", test_name);
                pass_count = pass_count + 1;
            end
            else begin
                $display("[FAIL] %0s expected=%h actual=%h",
                         test_name, expected, uut.u_regfile.registers[addr]);
                fail_count = fail_count + 1;
            end
        end
    endtask

    task check_mem;
        input [7:0] addr;
        input [31:0] expected;
        input [255:0] test_name;
        begin
            if (uut.u_data_ram.mem[addr] === expected) begin
                $display("[PASS] %0s", test_name);
                pass_count = pass_count + 1;
            end
            else begin
                $display("[FAIL] %0s expected=%h actual=%h",
                         test_name, expected, uut.u_data_ram.mem[addr]);
                fail_count = fail_count + 1;
            end
        end
    endtask

    // =================================================================
    initial begin
        pass_count = 0;
        fail_count = 0;
        reset = 1'b1;
        #2;

        // =============================================================
        // Phase 1: load-use（ALU / MUL / DIV / 分支 / store 数据）
        // =============================================================
        prepare_phase;

        // 0: ADDI.W r1, r0, 100
        uut.u_inst_rom.rom[0] = enc_i12(OP_ADDI, 1, 0, 12'd100);
        // 1: ADDI.W r2, r0, 256 (data base)
        uut.u_inst_rom.rom[1] = enc_i12(OP_ADDI, 2, 0, 12'd256);
        // 2: ST.W r1, r2, 0 -> mem[64] = 100
        uut.u_inst_rom.rom[2] = enc_i12(OP_ST, 1, 2, 12'd0);
        // 3: LD.W r3, r2, 0 -> r3 = 100
        uut.u_inst_rom.rom[3] = enc_i12(OP_LD, 3, 2, 12'd0);
        // 4: ADD.W r4, r3, r1 -> 200 (load-use)
        uut.u_inst_rom.rom[4] = enc3r(OP_ADD, 4, 3, 1);
        // 5: ADDI.W r5, r0, 7
        uut.u_inst_rom.rom[5] = enc_i12(OP_ADDI, 5, 0, 12'd7);
        // 6: ST.W r4, r2, 4 -> mem[65] = 200
        uut.u_inst_rom.rom[6] = enc_i12(OP_ST, 4, 2, 12'd4);
        // 7: LD.W r6, r2, 4 -> r6 = 200
        uut.u_inst_rom.rom[7] = enc_i12(OP_LD, 6, 2, 12'd4);
        // 8: MUL.W r7, r6, r5 -> 1400 (load-use)
        uut.u_inst_rom.rom[8] = enc3r(OP_MUL, 7, 6, 5);
        // 9: DIV.W r8, r6, r5 -> 28
        uut.u_inst_rom.rom[9] = enc3r(OP_DIV, 8, 6, 5);
        // 10: MOD.W r9, r6, r5 -> 4
        uut.u_inst_rom.rom[10] = enc3r(OP_MOD, 9, 6, 5);
        // 11: LD.W r10, r2, 0 -> r10 = 100
        uut.u_inst_rom.rom[11] = enc_i12(OP_LD, 10, 2, 12'd0);
        // 12: ST.W r10, r2, 8 -> mem[66] = 100 (load-use store data)
        uut.u_inst_rom.rom[12] = enc_i12(OP_ST, 10, 2, 12'd8);
        // 13: LD.W r11, r2, 8 -> r11 = 100
        uut.u_inst_rom.rom[13] = enc_i12(OP_LD, 11, 2, 12'd8);
        // 14: BEQ r11, r10, +2 -> taken (load-use branch)
        uut.u_inst_rom.rom[14] = enc_b16(OP_BEQ, 11, 10, 16'd2);
        // 15: ADDI.W r12, r0, 1 -> wrong path, must be flushed
        uut.u_inst_rom.rom[15] = enc_i12(OP_ADDI, 12, 0, 12'd1);
        // 16: ADDI.W r13, r0, 55
        uut.u_inst_rom.rom[16] = enc_i12(OP_ADDI, 13, 0, 12'd55);
        // 17: B 0
        uut.u_inst_rom.rom[17] = enc_b26(OP_B, 26'd0);

        run_cycles(100);

        check_reg(3,  32'd100,  "P1 LD.W basic");
        check_reg(4,  32'd200,  "P1 load-use ADD");
        check_reg(7,  32'd1400, "P1 load-use MUL");
        check_reg(8,  32'd28,   "P1 DIV after LD");
        check_reg(9,  32'd4,    "P1 MOD after LD");
        check_reg(11, 32'd100,  "P1 LD.W before branch");
        check_reg(12, 32'd0,    "P1 wrong-path flushed");
        check_reg(13, 32'd55,   "P1 branch target");
        check_mem(8'd64, 32'd100, "P1 ST.W basic");
        check_mem(8'd65, 32'd200, "P1 ST.W after ADD");
        check_mem(8'd66, 32'd100, "P1 load-use ST data");

        // =============================================================
        // Phase 2: 相隔 3 条指令的 RAW（WB -> ID 旁路）
        // =============================================================
        prepare_phase;

        uut.u_inst_rom.rom[0] = enc_i12(OP_ADDI, 1, 0, 12'd42);
        uut.u_inst_rom.rom[1] = enc_i12(OP_ADDI, 2, 0, 12'd1);
        uut.u_inst_rom.rom[2] = enc_i12(OP_ADDI, 3, 0, 12'd2);
        // r4 = r1 + r2 = 43: r1 相隔 3 条，r2 相隔 2 条
        uut.u_inst_rom.rom[3] = enc3r(OP_ADD, 4, 1, 2);
        // r5 = r2 + r3 = 3
        uut.u_inst_rom.rom[4] = enc3r(OP_ADD, 5, 2, 3);
        uut.u_inst_rom.rom[5] = enc_i12(OP_ADDI, 6, 0, 12'd5);
        uut.u_inst_rom.rom[6] = enc_i12(OP_ADDI, 7, 0, 12'd6);
        uut.u_inst_rom.rom[7] = enc_i12(OP_ADDI, 8, 0, 12'd7);
        uut.u_inst_rom.rom[8] = enc3r(OP_ADD, 9, 6, 7);
        // r10 = r6 + r8 = 12: r6 相隔 3 条，r8 相邻
        uut.u_inst_rom.rom[9] = enc3r(OP_ADD, 10, 6, 8);
        uut.u_inst_rom.rom[10] = enc_b26(OP_B, 26'd0);

        run_cycles(100);

        check_reg(4,  32'd43, "P2 RAW distance 2/3");
        check_reg(5,  32'd3,  "P2 RAW distance 2/1");
        check_reg(9,  32'd11, "P2 RAW distance 3/1");
        check_reg(10, 32'd12, "P2 RAW distance 3/1 again");

        // =============================================================
        // Phase 3: 分支前递、错误路径冲刷、BL 链接值
        // =============================================================
        prepare_phase;

        uut.u_inst_rom.rom[0] = enc_i12(OP_ADDI, 1, 0, 12'd5);
        uut.u_inst_rom.rom[1] = enc_i12(OP_ADDI, 2, 0, 12'd5);
        uut.u_inst_rom.rom[2] = enc_i12(OP_ADDI, 3, 0, 12'd0);
        // BEQ r1,r2,+2: r1 相隔 3 条，r2 相隔 2 条
        uut.u_inst_rom.rom[3] = enc_b16(OP_BEQ, 1, 2, 16'd2);
        uut.u_inst_rom.rom[4] = enc_i12(OP_ADDI, 10, 0, 12'd1); // wrong path
        uut.u_inst_rom.rom[5] = enc_i12(OP_ADDI, 4, 0, 12'd7);
        // BNE r1,r2,+2: equal -> not taken
        uut.u_inst_rom.rom[6] = enc_b16(OP_BNE, 1, 2, 16'd2);
        uut.u_inst_rom.rom[7] = enc_i12(OP_ADDI, 5, 0, 12'd9);
        // BLT r1,r1,+2: false -> not taken
        uut.u_inst_rom.rom[8] = enc_b16(OP_BLT, 1, 1, 16'd2);
        uut.u_inst_rom.rom[9] = enc_i12(OP_ADDI, 6, 0, 12'd9);
        uut.u_inst_rom.rom[10] = enc_i12(OP_ADDI, 7, 0, 12'hFFD); // -3
        // BLT r7,r1,+2: -3 < 5 -> taken, skip 12
        uut.u_inst_rom.rom[11] = enc_b16(OP_BLT, 7, 1, 16'd2);
        uut.u_inst_rom.rom[12] = enc_i12(OP_ADDI, 11, 0, 12'd1); // wrong path
        // B +2 -> skip 14
        uut.u_inst_rom.rom[13] = enc_b26(OP_B, 26'd2);
        uut.u_inst_rom.rom[14] = enc_i12(OP_ADDI, 12, 0, 12'd1); // wrong path
        uut.u_inst_rom.rom[15] = enc_i12(OP_ADDI, 8, 0, 12'd33);
        // BL +2 -> target 18, r1 = 16*4+4 = 68, skip 17
        uut.u_inst_rom.rom[16] = enc_b26(OP_BL, 26'd2);
        uut.u_inst_rom.rom[17] = enc_i12(OP_ADDI, 13, 0, 12'd1); // wrong path
        // r9 = r1 + 0, immediately after link -> should be 68
        uut.u_inst_rom.rom[18] = enc3r(OP_ADD, 9, 1, 0);
        uut.u_inst_rom.rom[19] = enc_b26(OP_B, 26'd0);

        run_cycles(120);

        check_reg(10, 32'd0,  "P3 BEQ flush wrong path");
        check_reg(4,  32'd7,  "P3 BEQ target");
        check_reg(5,  32'd9,  "P3 BNE not taken");
        check_reg(6,  32'd9,  "P3 BLT not taken");
        check_reg(11, 32'd0,  "P3 BLT taken flush");
        check_reg(12, 32'd0,  "P3 B flush");
        check_reg(8,  32'd33, "P3 B target");
        check_reg(13, 32'd0,  "P3 BL flush");
        check_reg(1,  32'd68, "P3 BL link value");
        check_reg(9,  32'd68, "P3 BL link forwarded");

        // =============================================================
        // Phase 4: 分支错误路径上的 store 必须被冲刷
        // =============================================================
        prepare_phase;

        uut.u_inst_rom.rom[0] = enc_i12(OP_ADDI, 1, 0, 12'd1);
        uut.u_inst_rom.rom[1] = enc_i12(OP_ADDI, 2, 0, 12'd1);
        uut.u_inst_rom.rom[2] = enc_i12(OP_ADDI, 3, 0, 12'd256);
        uut.u_inst_rom.rom[3] = enc_b16(OP_BEQ, 1, 2, 16'd2); // taken -> 5
        uut.u_inst_rom.rom[4] = enc_i12(OP_ST, 1, 3, 12'd0);   // wrong path store
        uut.u_inst_rom.rom[5] = enc_i12(OP_LD, 4, 3, 12'd0);
        uut.u_inst_rom.rom[6] = enc_b26(OP_B, 26'd0);

        run_cycles(80);

        check_mem(8'd64, 32'd0, "P4 wrong-path store flushed");
        check_reg(4, 32'd0, "P4 memory untouched");

        // =============================================================
        // Phase 5: load-use 作为 store 的基址寄存器（rs1）
        // =============================================================
        prepare_phase;

        uut.u_inst_rom.rom[0] = enc_i12(OP_ADDI, 2, 0, 12'd256);
        uut.u_inst_rom.rom[1] = enc_i12(OP_ADDI, 3, 0, 12'd512);
        uut.u_inst_rom.rom[2] = enc_i12(OP_ST, 3, 2, 12'd0);   // mem[64] = 512
        uut.u_inst_rom.rom[3] = enc_i12(OP_LD, 4, 2, 12'd0);   // r4 = 512
        uut.u_inst_rom.rom[4] = enc_i12(OP_ADDI, 1, 0, 12'd77);
        uut.u_inst_rom.rom[5] = enc_i12(OP_ST, 1, 4, 12'd0);   // base from load
        uut.u_inst_rom.rom[6] = enc_i12(OP_LD, 6, 4, 12'd0);   // r6 = 77
        uut.u_inst_rom.rom[7] = enc_b26(OP_B, 26'd0);

        run_cycles(80);

        check_reg(4, 32'd512, "P5 load base value");
        check_reg(6, 32'd77,  "P5 store/load via loaded base");
        check_mem(8'd128, 32'd77, "P5 load-use store base");

        // =============================================================
        $display("");
        $display("========== PIPELINE HAZARD TEST RESULTS ==========");
        $display("PASS = %0d", pass_count);
        $display("FAIL = %0d", fail_count);
        $display("==================================================");
        if (fail_count == 0)
            $display("PIPELINE HAZARD TEST PASSED!");
        else
            $display("PIPELINE HAZARD TEST FAILED!");

        $finish;
    end

endmodule
