`timescale 1ns/1ps

// =====================================================================
// fpga_top.v
// EGO1 开发板顶层：五级流水线 CPU + 慢速 CPU 时钟 + LED 结果锁存
//
// 端口约定:
//   clk     : 板载系统时钟（EGO1 既有实验工程约束为 P17, 100 MHz）
//   reset_n : 低有效复位（EGO1 既有实验工程约束为 P15 按键，按下为 0）
//   led     : 8 位结果 LED，显示 r31 签名低字节
//             （EGO1 既有实验工程中 LED 为直接驱动、高电平点亮）
//             0xA5 = 开发板自检验证全部 32 条指令通过
//             0xC1..0xE4 = 第 1..36 项自检失败（失败码 = 0xC0 + 编号）
//             完整失败码在 r31 中；板上 LED 只能观察到低 8 位
//
// CPU 时钟:
//   系统时钟经 7 位计数器 100 分频产生约 1 MHz 的 CPU 时钟，
//   使含组合逻辑除法的 CPU 能在开发板上可靠运行；自检完成后 CPU 停在
//   结尾 B 0 自循环，LED 保持显示最终签名低 8 位。
//
// 注意: 引脚分配见 constraints/EGO1_CPU.xdc，需使用实际板卡的 XDC。
// =====================================================================
module fpga_top (
    input        clk,
    input        reset_n,
    output [7:0] led
);

    // -----------------------------------------------------------------
    // 系统时钟 100 MHz -> CPU 时钟约 1 MHz (100 分频)
    // 50 个系统周期翻转一次，得到 100 个系统周期 = 1 个 CPU 周期
    // -----------------------------------------------------------------
    reg  [6:0] div_cnt;
    reg        clk_cpu_raw;
    wire       clk_cpu;

    initial begin
        div_cnt     = 7'd0;
        clk_cpu_raw = 1'b0;
    end

    always @(posedge clk) begin
        if (div_cnt == 7'd49) begin
            div_cnt     <= 7'd0;
            clk_cpu_raw <= ~clk_cpu_raw;
        end
        else begin
            div_cnt <= div_cnt + 7'd1;
        end
    end

    // 将分频时钟接入全局时钟网络
    BUFG u_clk_bufg (
        .I(clk_cpu_raw),
        .O(clk_cpu)
    );

    // -----------------------------------------------------------------
    // 复位同步（CPU 时钟域，板载按键为低有效）
    // -----------------------------------------------------------------
    wire reset = ~reset_n;

    (* ASYNC_REG = "TRUE" *) reg rst_meta;
    (* ASYNC_REG = "TRUE" *) reg rst_sync;

    initial begin
        rst_meta = 1'b0;
        rst_sync = 1'b0;
    end

    always @(posedge clk_cpu) begin
        rst_meta <= reset;
        rst_sync <= rst_meta;
    end

    // -----------------------------------------------------------------
    // 五级流水线 CPU
    // 默认指令 ROM 内容为开发板自检测试程序，自检结果写入 r31
    // -----------------------------------------------------------------
    wire [31:0] debug_pc;
    wire [31:0] debug_inst;
    wire [31:0] debug_wb_data;
    wire [4:0]  debug_wb_reg;
    wire        debug_wb_we;

    pipeline_cpu u_cpu (
        .clk          (clk_cpu),
        .reset        (rst_sync),
        .debug_pc     (debug_pc),
        .debug_inst   (debug_inst),
        .debug_wb_data(debug_wb_data),
        .debug_wb_reg (debug_wb_reg),
        .debug_wb_we  (debug_wb_we)
    );

    // -----------------------------------------------------------------
    // 当 WB 级写 r31 时锁存签名；开发板 LED 显示低 8 位
    // -----------------------------------------------------------------
    reg [31:0] signature;

    initial begin
        signature = 32'd0;
    end

    always @(posedge clk_cpu) begin
        if (rst_sync) begin
            signature <= 32'd0;
        end
        else if (debug_wb_we && (debug_wb_reg == 5'd31)) begin
            signature <= debug_wb_data;
        end
    end

    assign led = signature[7:0];

endmodule
