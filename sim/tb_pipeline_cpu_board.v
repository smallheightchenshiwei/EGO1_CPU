`timescale 1ns / 1ps

// =====================================================================
// tb_pipeline_cpu_board.v
// 使用 rtl/inst_rom.v 中默认的 EGO1 开发板自检测试程序，
// 对五级流水线 CPU 做整机验证。
//
// 通过判据:
//   1. 全部 32 条指令自检通过后 r31 应为 0xA5A5A5A5；
//      失败时为 0xC0 + 失败的测试编号（低 8 位通过 LED 可见）。
//   2. ST.W/LD.W 测试写入的数据 RAM 字 65 应为 0x00000123。
// 该 Testbench 不清空 ROM，直接运行开发板上将要运行的同一份程序。
// =====================================================================
module tb_pipeline_cpu_board;

    reg clk;
    reg reset;

    wire [31:0] debug_pc;
    wire [31:0] debug_inst;
    wire [31:0] debug_wb_data;
    wire [4:0]  debug_wb_reg;
    wire        debug_wb_we;

    integer pass_count;
    integer fail_count;

    pipeline_cpu uut (
        .clk(clk),
        .reset(reset),
        .debug_pc(debug_pc),
        .debug_inst(debug_inst),
        .debug_wb_data(debug_wb_data),
        .debug_wb_reg(debug_wb_reg),
        .debug_wb_we(debug_wb_we)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin
        pass_count = 0;
        fail_count = 0;
        reset = 1'b1;

        // 保持复位两个时钟周期
        repeat (2) @(posedge clk);
        @(negedge clk);
        reset = 1'b0;

        // 当前自检程序共 208 条指令、36 项检查；分支/load-use 会带来额外周期。
        // 运行 4000 周期足够让程序执行完并停在结尾 B 0 自循环。
        repeat (4000) begin
            @(posedge clk);
            #1;
        end

        $display("");
        $display("===== BOARD SELF-TEST PROGRAM RESULTS =====");
        $display("r31 (signature) = %h", uut.u_regfile.registers[31]);

        if (uut.u_regfile.registers[31] === 32'hA5A5A5A5) begin
            $display("[PASS] board self-test signature (all 32 instructions)");
            pass_count = pass_count + 1;
        end
        else begin
            $display("[FAIL] board self-test signature expected=a5a5a5a5 actual=%h",
                     uut.u_regfile.registers[31]);
            $display("       fail code low byte = %h (0xC0 + failed test id)",
                     uut.u_regfile.registers[31][7:0]);
            fail_count = fail_count + 1;
        end

        if (uut.u_data_ram.mem[65] === 32'h00000123) begin
            $display("[PASS] ST.W/LD.W data RAM word 65 = 00000123");
            pass_count = pass_count + 1;
        end
        else begin
            $display("[FAIL] data RAM word 65 expected=00000123 actual=%h",
                     uut.u_data_ram.mem[65]);
            fail_count = fail_count + 1;
        end

        $display("-------------------------------------------");
        $display("PASS = %0d", pass_count);
        $display("FAIL = %0d", fail_count);
        $display("===========================================");
        if (fail_count == 0)
            $display("BOARD SELF-TEST PROGRAM PASSED!");
        else
            $display("BOARD SELF-TEST PROGRAM FAILED!");

        $finish;
    end

endmodule
