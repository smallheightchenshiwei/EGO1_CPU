
`timescale 1 ns / 1 ps

// =====================================================================
// tb_extended_instr.v
// 专项验证 32 条指令扩展中的 8 条新指令：
//   SLTU、SLTI、NOR、ANDN、ORN、XORI、SRLI.W、SRAI.W
// 同一段程序同时运行在单周期 CPU 和五级流水线 CPU 上，
// 每个结果都用明确期望值检查，不以两个 CPU 结果一致作为正确性判据。
// =====================================================================
module tb_extended_instr;

    reg clk;
    reg reset;

    wire [31:0] ref_pc;
    wire [31:0] ref_inst;
    wire [31:0] pipe_pc;
    wire [31:0] pipe_inst;
    wire [31:0] pipe_wb_data;
    wire [4:0]  pipe_wb_reg;
    wire        pipe_wb_we;

    integer pass_count;
    integer fail_count;

    // 新指令的固定 opcode
    localparam [16:0] OP_SLTU = 17'b00000000000100101;
    localparam [16:0] OP_NOR  = 17'b00000000000101000;
    localparam [16:0] OP_ANDN = 17'b00000000000101101;
    localparam [16:0] OP_ORN  = 17'b00000000000101100;
    localparam [16:0] OP_SRLI = 17'b00000000010001001;
    localparam [16:0] OP_SRAI = 17'b00000000010010001;

    localparam [9:0] OP_ADDI = 10'b0000001010;
    localparam [9:0] OP_ORI  = 10'b0000001110;
    localparam [9:0] OP_SLTI = 10'b0000001000;
    localparam [9:0] OP_XORI = 10'b0000001111;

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
        .debug_wb_reg(pipe_wb_reg),
        .debug_wb_we(pipe_wb_we)
    );

    // 10 ns 时钟
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // 3R 编码
    function [31:0] enc3r;
        input [16:0] op;
        input [4:0] rd;
        input [4:0] rj;
        input [4:0] rk;
        begin
            enc3r = {op, rk, rj, rd};
        end
    endfunction

    // 12 位立即数编码
    function [31:0] enc_i12;
        input [9:0] op;
        input [4:0] rd;
        input [4:0] rj;
        input [11:0] imm;
        begin
            enc_i12 = {op, imm, rj, rd};
        end
    endfunction

    // LU12I.W 编码
    function [31:0] enc_lu12i;
        input [4:0] rd;
        input [19:0] imm20;
        begin
            enc_lu12i = {7'b0001010, imm20, rd};
        end
    endfunction

    // 5 位移位立即数编码
    function [31:0] enc_2ri5;
        input [16:0] op;
        input [4:0] rd;
        input [4:0] rj;
        input [4:0] ui5;
        begin
            enc_2ri5 = {op, ui5, rj, rd};
        end
    endfunction

    task check_both;
        input [4:0] reg_addr;
        input [31:0] expected;
        input [511:0] test_name;
        reg [31:0] ref_value;
        reg [31:0] pipe_value;
        begin
            ref_value = u_ref.u_regfile.registers[reg_addr];
            pipe_value = u_pipe.u_regfile.registers[reg_addr];

            if ((ref_value === expected) && (pipe_value === expected)) begin
                $display("[PASS] %0s", test_name);
                pass_count = pass_count + 1;
            end
            else begin
                $display("[FAIL] %0s expected=%h single=%h pipe=%h",
                         test_name, expected, ref_value, pipe_value);
                fail_count = fail_count + 1;
            end
        end
    endtask

    initial begin
        pass_count = 0;
        fail_count = 0;
        reset = 1'b1;

        // 等 inst_rom 的 initial 块把数组清零后，再写入本测试程序
        #1;

        // 0~1: r4 = 0x0F0F0F0F
        u_ref.u_inst_rom.rom[0] = enc_lu12i(5'd4, 20'h0F0F0);
        u_pipe.u_inst_rom.rom[0] = enc_lu12i(5'd4, 20'h0F0F0);
        u_ref.u_inst_rom.rom[1] = enc_i12(OP_ORI, 5'd4, 5'd4, 12'hF0F);
        u_pipe.u_inst_rom.rom[1] = enc_i12(OP_ORI, 5'd4, 5'd4, 12'hF0F);

        // 2~3: r5 = 0x00FF00FF
        u_ref.u_inst_rom.rom[2] = enc_lu12i(5'd5, 20'h00FF0);
        u_pipe.u_inst_rom.rom[2] = enc_lu12i(5'd5, 20'h00FF0);
        u_ref.u_inst_rom.rom[3] = enc_i12(OP_ORI, 5'd5, 5'd5, 12'h0FF);
        u_pipe.u_inst_rom.rom[3] = enc_i12(OP_ORI, 5'd5, 5'd5, 12'h0FF);

        // 4~5: r6 = 0xFFFFFFFF
        u_ref.u_inst_rom.rom[4] = enc_lu12i(5'd6, 20'hFFFFF);
        u_pipe.u_inst_rom.rom[4] = enc_lu12i(5'd6, 20'hFFFFF);
        u_ref.u_inst_rom.rom[5] = enc_i12(OP_ORI, 5'd6, 5'd6, 12'hFFF);
        u_pipe.u_inst_rom.rom[5] = enc_i12(OP_ORI, 5'd6, 5'd6, 12'hFFF);

        // 6: r7 = 0x80000000
        u_ref.u_inst_rom.rom[6] = enc_lu12i(5'd7, 20'h80000);
        u_pipe.u_inst_rom.rom[6] = enc_lu12i(5'd7, 20'h80000);

        // 7: r8 = 1
        u_ref.u_inst_rom.rom[7] = enc_i12(OP_ADDI, 5'd8, 5'd0, 12'd1);
        u_pipe.u_inst_rom.rom[7] = enc_i12(OP_ADDI, 5'd8, 5'd0, 12'd1);

        // 8: SLTU r11, r6, r8     -1(无符号=0xFFFFFFFF) < 1 -> 0
        u_ref.u_inst_rom.rom[8] = enc3r(OP_SLTU, 5'd11, 5'd6, 5'd8);
        u_pipe.u_inst_rom.rom[8] = enc3r(OP_SLTU, 5'd11, 5'd6, 5'd8);

        // 9: SLTU r12, r8, r6     1 < 0xFFFFFFFF -> 1
        u_ref.u_inst_rom.rom[9] = enc3r(OP_SLTU, 5'd12, 5'd8, 5'd6);
        u_pipe.u_inst_rom.rom[9] = enc3r(OP_SLTU, 5'd12, 5'd8, 5'd6);

        // 10: SLTI r13, r0, -1    0 < -1 -> 0（检验 si12 符号扩展和有符号比较）
        u_ref.u_inst_rom.rom[10] = enc_i12(OP_SLTI, 5'd13, 5'd0, 12'hFFF);
        u_pipe.u_inst_rom.rom[10] = enc_i12(OP_SLTI, 5'd13, 5'd0, 12'hFFF);

        // 11: SLTI r14, r6, 1     -1 < 1 -> 1
        u_ref.u_inst_rom.rom[11] = enc_i12(OP_SLTI, 5'd14, 5'd6, 12'd1);
        u_pipe.u_inst_rom.rom[11] = enc_i12(OP_SLTI, 5'd14, 5'd6, 12'd1);

        // 12: NOR r15, r4, r5     ~(0x0F0F0F0F | 0x00FF00FF) = 0xF000F000
        u_ref.u_inst_rom.rom[12] = enc3r(OP_NOR, 5'd15, 5'd4, 5'd5);
        u_pipe.u_inst_rom.rom[12] = enc3r(OP_NOR, 5'd15, 5'd4, 5'd5);

        // 13: ANDN r16, r4, r5    r4 & ~r5 = 0x0F000F00
        u_ref.u_inst_rom.rom[13] = enc3r(OP_ANDN, 5'd16, 5'd4, 5'd5);
        u_pipe.u_inst_rom.rom[13] = enc3r(OP_ANDN, 5'd16, 5'd4, 5'd5);

        // 14: ORN r17, r4, r5     r4 | ~r5 = 0xFF0FFF0F
        u_ref.u_inst_rom.rom[14] = enc3r(OP_ORN, 5'd17, 5'd4, 5'd5);
        u_pipe.u_inst_rom.rom[14] = enc3r(OP_ORN, 5'd17, 5'd4, 5'd5);

        // 15: XORI r18, r4, 0x800  0x0F0F0F0F ^ 0x00000800 = 0x0F0F070F
        u_ref.u_inst_rom.rom[15] = enc_i12(OP_XORI, 5'd18, 5'd4, 12'h800);
        u_pipe.u_inst_rom.rom[15] = enc_i12(OP_XORI, 5'd18, 5'd4, 12'h800);

        // 16: SRLI.W r19, r7, 31  0x80000000 >> 31 = 1
        u_ref.u_inst_rom.rom[16] = enc_2ri5(OP_SRLI, 5'd19, 5'd7, 5'd31);
        u_pipe.u_inst_rom.rom[16] = enc_2ri5(OP_SRLI, 5'd19, 5'd7, 5'd31);

        // 17: SRAI.W r20, r7, 31  0x80000000 >>> 31 = 0xFFFFFFFF
        u_ref.u_inst_rom.rom[17] = enc_2ri5(OP_SRAI, 5'd20, 5'd7, 5'd31);
        u_pipe.u_inst_rom.rom[17] = enc_2ri5(OP_SRAI, 5'd20, 5'd7, 5'd31);

        // 18: SRLI.W r21, r7, 0   逻辑右移 0 位 = 0x80000000
        u_ref.u_inst_rom.rom[18] = enc_2ri5(OP_SRLI, 5'd21, 5'd7, 5'd0);
        u_pipe.u_inst_rom.rom[18] = enc_2ri5(OP_SRLI, 5'd21, 5'd7, 5'd0);

        // 19: SRAI.W r22, r7, 0   算术右移 0 位 = 0x80000000
        u_ref.u_inst_rom.rom[19] = enc_2ri5(OP_SRAI, 5'd22, 5'd7, 5'd0);
        u_pipe.u_inst_rom.rom[19] = enc_2ri5(OP_SRAI, 5'd22, 5'd7, 5'd0);

        // 20: B 0
        u_ref.u_inst_rom.rom[20] = {6'b010100, 26'b0};
        u_pipe.u_inst_rom.rom[20] = {6'b010100, 26'b0};

        // 复位并运行
        repeat (2) @(posedge clk);
        @(negedge clk);
        reset = 1'b0;

        repeat (120) @(posedge clk);
        #1;

        $display("");
        $display("=== EXTENDED INSTRUCTION TEST RESULTS ===");

        check_both(5'd11, 32'h00000000, "SLTU: 0xFFFFFFFF < 1 (unsigned)");
        check_both(5'd12, 32'h00000001, "SLTU: 1 < 0xFFFFFFFF (unsigned)");
        check_both(5'd13, 32'h00000000, "SLTI: 0 < -1 (signed, sign-extended)");
        check_both(5'd14, 32'h00000001, "SLTI: -1 < 1 (signed)");
        check_both(5'd15, 32'hF000F000, "NOR");
        check_both(5'd16, 32'h0F000F00, "ANDN");
        check_both(5'd17, 32'hFF0FFF0F, "ORN");
        check_both(5'd18, 32'h0F0F070F, "XORI: zero-extended ui12");
        check_both(5'd19, 32'h00000001, "SRLI.W: shift 31");
        check_both(5'd20, 32'hFFFFFFFF, "SRAI.W: shift 31, sign fill");
        check_both(5'd21, 32'h80000000, "SRLI.W: shift 0");
        check_both(5'd22, 32'h80000000, "SRAI.W: shift 0");

        $display("-------------------------------------------");
        $display("PASS = %0d", pass_count);
        $display("FAIL = %0d", fail_count);
        $display("===========================================");

        if (fail_count == 0)
            $display("EXTENDED INSTRUCTION TEST PASSED!");
        else
            $display("EXTENDED INSTRUCTION TEST FAILED!");

        $finish;
    end

endmodule
