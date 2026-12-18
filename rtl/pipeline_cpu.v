`timescale 1ns/1ps

// =====================================================================
// pipeline_cpu.v
// 32 位五级流水线 CPU：IF -> ID -> EX -> MEM -> WB
//
// 指令编码与语义完全复用 rtl/decoder.v 的 32 条指令。
// 主要特性:
//   * IF/ID、ID/EX、EX/MEM、MEM/WB 四级流水寄存器
//   * EX/MEM 与 MEM/WB 数据前递（forwarding_unit）
//   * load-use 检测与暂停（hazard_unit）
//   * 分支/跳转在 EX 级解析，跳转成功时冲刷 IF/ID 与 ID/EX
//   * ID 级增加 MEM/WB 写回旁路，解决相隔 3 条指令的 RAW 冒险
//   * 分支解析优先于 load-use 暂停（stall 与 flush 的优先级）
// =====================================================================
module pipeline_cpu (
    input         clk,
    input         reset,

    output [31:0] debug_pc,
    output [31:0] debug_inst,
    output [31:0] debug_wb_data,
    output [4:0]  debug_wb_reg,
    output        debug_wb_we
);

    // -----------------------------------------------------------------
    // 常量定义（与 decoder.v 保持一致）
    // -----------------------------------------------------------------
    localparam [3:0] ALU_DIV = 4'd10;
    localparam [3:0] ALU_MOD = 4'd11;

    localparam [1:0] WB_ALU = 2'd0;
    localparam [1:0] WB_MEM = 2'd1;
    localparam [1:0] WB_PC4 = 2'd2;

    // -----------------------------------------------------------------
    // 流水线状态/信号声明
    // -----------------------------------------------------------------

    // ===== IF =====
    wire [31:0] if_pc;
    wire [31:0] if_pc4;
    wire [31:0] if_inst;

    // IF/ID 流水寄存器
    reg  [31:0] if_id_pc;
    reg  [31:0] if_id_pc4;
    reg  [31:0] if_id_inst;

    // ===== ID =====
    wire [4:0]  id_rd;
    wire [4:0]  id_rj;
    wire [4:0]  id_rk;
    wire [4:0]  id_raddr1;
    wire [4:0]  id_raddr2;
    wire [4:0]  id_waddr;
    wire [31:0] id_imm;
    wire [3:0]  id_alu_ctrl;
    wire        id_alu_src_imm;
    wire [1:0]  id_wb_sel;
    wire        id_reg_we;
    wire        id_mem_we;
    wire        id_mem_re;
    wire [2:0]  id_branch_type;
    wire        id_valid;

    wire [31:0] id_rf_rdata1;
    wire [31:0] id_rf_rdata2;
    wire [31:0] id_rs1_value;
    wire [31:0] id_rs2_value;

    // ID/EX 流水寄存器
    reg         idex_valid;
    reg  [31:0] idex_pc;
    reg  [31:0] idex_pc4;
    reg  [4:0]  idex_rs1;
    reg  [4:0]  idex_rs2;
    reg  [4:0]  idex_rd;
    reg  [31:0] idex_rs1_value;
    reg  [31:0] idex_rs2_value;
    reg  [31:0] idex_imm;
    reg  [3:0]  idex_alu_ctrl;
    reg         idex_alu_src_imm;
    reg  [1:0]  idex_wb_sel;
    reg         idex_reg_we;
    reg         idex_mem_we;
    reg         idex_mem_re;
    reg  [2:0]  idex_branch_type;

    // ===== EX =====
    wire [1:0]  forward_a;
    wire [1:0]  forward_b;
    wire [31:0] ex_src1;
    wire [31:0] ex_src2;
    wire [31:0] ex_alu_src2;
    wire [31:0] ex_alu_result;
    wire [31:0] ex_div_quotient;
    wire [31:0] ex_div_remainder;
    wire [31:0] ex_result;
    wire        ex_branch_redirect_en;
    wire [31:0] ex_branch_target;
    wire        redirect_taken;
    wire        load_use_stall;
    wire        stall;

    // EX/MEM 流水寄存器
    reg         ex_mem_valid;
    reg  [4:0]  ex_mem_rd;
    reg  [31:0] ex_mem_result;
    reg  [31:0] ex_mem_store_data;
    reg  [31:0] ex_mem_pc4;
    reg  [1:0]  ex_mem_wb_sel;
    reg         ex_mem_reg_we;
    reg         ex_mem_mem_we;
    reg         ex_mem_mem_re;
    wire [31:0] ex_mem_forward_data;

    // ===== MEM =====
    wire [31:0] mem_rdata;
    wire        mem_write_en;
    reg  [31:0] mem_writeback_data;

    // MEM/WB 流水寄存器
    reg         mem_wb_valid;
    reg  [4:0]  mem_wb_rd;
    reg  [31:0] mem_wb_data;
    reg         mem_wb_reg_we;
    wire        regfile_we;

    // -----------------------------------------------------------------
    // 调试输出
    // -----------------------------------------------------------------
    assign debug_pc      = if_pc;
    assign debug_inst    = if_inst;
    assign debug_wb_data = mem_wb_data;
    assign debug_wb_reg  = mem_wb_rd;
    assign debug_wb_we   = regfile_we;

    // -----------------------------------------------------------------
    // IF 阶段
    // -----------------------------------------------------------------
    assign if_pc4 = if_pc + 32'd4;

    pc u_pc (
        .clk          (clk),
        .reset        (reset),
        .stall        (stall),
        .redirect_en  (redirect_taken),
        .redirect_addr(ex_branch_target),
        .pc           (if_pc)
    );

    inst_rom u_inst_rom (
        .addr(if_pc),
        .inst(if_inst)
    );

    // IF/ID: 正常拍装入 IF 结果；stall 时保持；跳转时清空为气泡
    always @(posedge clk) begin
        if (reset) begin
            if_id_pc   <= 32'd0;
            if_id_pc4  <= 32'd0;
            if_id_inst <= 32'd0;
        end
        else if (redirect_taken) begin
            if_id_pc   <= 32'd0;
            if_id_pc4  <= 32'd0;
            if_id_inst <= 32'd0;
        end
        else if (stall) begin
            if_id_pc   <= if_id_pc;
            if_id_pc4  <= if_id_pc4;
            if_id_inst <= if_id_inst;
        end
        else begin
            if_id_pc   <= if_pc;
            if_id_pc4  <= if_pc4;
            if_id_inst <= if_inst;
        end
    end

    // -----------------------------------------------------------------
    // ID 阶段
    // -----------------------------------------------------------------
    decoder u_decoder (
        .inst        (if_id_inst),
        .rd          (id_rd),
        .rj          (id_rj),
        .rk          (id_rk),
        .raddr1      (id_raddr1),
        .raddr2      (id_raddr2),
        .waddr       (id_waddr),
        .imm         (id_imm),
        .alu_ctrl    (id_alu_ctrl),
        .alu_src_imm (id_alu_src_imm),
        .wb_sel      (id_wb_sel),
        .reg_we      (id_reg_we),
        .mem_we      (id_mem_we),
        .mem_re      (id_mem_re),
        .branch_type (id_branch_type),
        .valid       (id_valid)
    );

    // 寄存器堆: 在 WB 级写入，ID 级异步读出
    regfile u_regfile (
        .clk    (clk),
        .reset  (reset),
        .we     (regfile_we),
        .waddr  (mem_wb_rd),
        .wdata  (mem_wb_data),
        .raddr1 (id_raddr1),
        .raddr2 (id_raddr2),
        .rdata1 (id_rf_rdata1),
        .rdata2 (id_rf_rdata2)
    );

    // WB -> ID 写回旁路:
    // 相隔 3 条指令的 RAW 冒险无法在 EX 级通过 EX/MEM、MEM/WB 前递覆盖
    // （写回发生在 ID 读寄存器同一个时钟沿），因此在 ID 级直接旁路。
    assign id_rs1_value =
        (mem_wb_valid && mem_wb_reg_we && (mem_wb_rd != 5'd0) &&
         (mem_wb_rd == id_raddr1)) ? mem_wb_data : id_rf_rdata1;

    assign id_rs2_value =
        (mem_wb_valid && mem_wb_reg_we && (mem_wb_rd != 5'd0) &&
         (mem_wb_rd == id_raddr2)) ? mem_wb_data : id_rf_rdata2;

    // ID/EX: 正常拍锁存 ID 结果；stall 或跳转时插入气泡
    // stall 与 flush 同时出现时，跳转（flush）优先，由 redirect_taken 决定。
    always @(posedge clk) begin
        if (reset || redirect_taken || stall) begin
            idex_valid        <= 1'b0;
            idex_pc           <= 32'd0;
            idex_pc4          <= 32'd0;
            idex_rs1          <= 5'd0;
            idex_rs2          <= 5'd0;
            idex_rd           <= 5'd0;
            idex_rs1_value    <= 32'd0;
            idex_rs2_value    <= 32'd0;
            idex_imm          <= 32'd0;
            idex_alu_ctrl     <= 4'd0;
            idex_alu_src_imm  <= 1'b0;
            idex_wb_sel       <= 2'd0;
            idex_reg_we       <= 1'b0;
            idex_mem_we       <= 1'b0;
            idex_mem_re       <= 1'b0;
            idex_branch_type  <= 3'd0;
        end
        else begin
            idex_valid        <= id_valid;
            idex_pc           <= if_id_pc;
            idex_pc4          <= if_id_pc4;
            idex_rs1          <= id_raddr1;
            idex_rs2          <= id_raddr2;
            idex_rd           <= id_waddr;
            idex_rs1_value    <= id_rs1_value;
            idex_rs2_value    <= id_rs2_value;
            idex_imm          <= id_imm;
            idex_alu_ctrl     <= id_alu_ctrl;
            idex_alu_src_imm  <= id_alu_src_imm;
            idex_wb_sel       <= id_wb_sel;
            idex_reg_we       <= id_reg_we;
            idex_mem_we       <= id_mem_we;
            idex_mem_re       <= id_mem_re;
            idex_branch_type  <= id_branch_type;
        end
    end

    // -----------------------------------------------------------------
    // EX 阶段
    // -----------------------------------------------------------------
    forwarding_unit u_forwarding (
        .id_ex_rs1      (idex_rs1),
        .id_ex_rs2      (idex_rs2),
        .ex_mem_valid   (ex_mem_valid),
        .ex_mem_reg_we  (ex_mem_reg_we),
        .ex_mem_mem_re  (ex_mem_mem_re),
        .ex_mem_rd      (ex_mem_rd),
        .mem_wb_valid   (mem_wb_valid),
        .mem_wb_reg_we  (mem_wb_reg_we),
        .mem_wb_rd      (mem_wb_rd),
        .forward_a      (forward_a),
        .forward_b      (forward_b)
    );

    // EX 操作数选择: 00=ID/EX 锁存值, 10=EX/MEM, 01=MEM/WB
    assign ex_src1 = (forward_a == 2'b10) ? ex_mem_forward_data :
                     (forward_a == 2'b01) ? mem_wb_data :
                     idex_rs1_value;

    assign ex_src2 = (forward_b == 2'b10) ? ex_mem_forward_data :
                     (forward_b == 2'b01) ? mem_wb_data :
                     idex_rs2_value;

    // EX/MEM 级的前递值:
    // BL 的写回结果是 PC+4，其余寄存器写回指令是 ALU/乘除结果。
    // load 的 ALU 结果是访存地址，forwarding_unit 已将其排除。
    assign ex_mem_forward_data =
        (ex_mem_wb_sel == WB_PC4) ? ex_mem_pc4 : ex_mem_result;

    assign ex_alu_src2 = idex_alu_src_imm ? idex_imm : ex_src2;

    alu u_alu (
        .src1    (ex_src1),
        .src2    (ex_alu_src2),
        .alu_ctrl(idex_alu_ctrl),
        .result  (ex_alu_result)
    );

    divider u_divider (
        .dividend (ex_src1),
        .divisor  (ex_src2),
        .quotient (ex_div_quotient),
        .remainder(ex_div_remainder)
    );

    // DIV/MOD 使用 divider 的结果，其他指令使用 ALU 结果
    assign ex_result = (idex_alu_ctrl == ALU_DIV) ? ex_div_quotient :
                       (idex_alu_ctrl == ALU_MOD) ? ex_div_remainder :
                       ex_alu_result;

    // 分支/跳转在 EX 级解析，操作数使用前递后的值
    branch_unit u_branch_unit (
        .branch_type (idex_branch_type),
        .pc          (idex_pc),
        .imm         (idex_imm),
        .src1        (ex_src1),
        .src2        (ex_src2),
        .redirect_en (ex_branch_redirect_en),
        .redirect_addr(ex_branch_target)
    );

    // 只有有效指令的跳转请求才生效
    assign redirect_taken = idex_valid && ex_branch_redirect_en && !reset;

    hazard_unit u_hazard (
        .id_ex_valid  (idex_valid),
        .id_ex_mem_re (idex_mem_re),
        .id_ex_rd     (idex_rd),
        .if_id_rs1    (id_raddr1),
        .if_id_rs2    (id_raddr2),
        .load_use_stall(load_use_stall)
    );

    // 优先级: 跳转 > load-use 暂停
    // PC 的优先级为 reset > stall > redirect，因此跳转时 stall 必须拉低。
    assign stall = load_use_stall && !redirect_taken && !reset;

    // EX/MEM 流水寄存器
    always @(posedge clk) begin
        if (reset) begin
            ex_mem_valid      <= 1'b0;
            ex_mem_rd         <= 5'd0;
            ex_mem_result     <= 32'd0;
            ex_mem_store_data <= 32'd0;
            ex_mem_pc4        <= 32'd0;
            ex_mem_wb_sel     <= 2'd0;
            ex_mem_reg_we     <= 1'b0;
            ex_mem_mem_we     <= 1'b0;
            ex_mem_mem_re     <= 1'b0;
        end
        else begin
            ex_mem_valid      <= idex_valid;
            ex_mem_rd         <= idex_rd;
            ex_mem_result     <= ex_result;
            ex_mem_store_data <= ex_src2;
            ex_mem_pc4        <= idex_pc4;
            ex_mem_wb_sel     <= idex_wb_sel;
            ex_mem_reg_we     <= idex_reg_we;
            ex_mem_mem_we     <= idex_mem_we;
            ex_mem_mem_re     <= idex_mem_re;
        end
    end

    // -----------------------------------------------------------------
    // MEM 阶段
    // -----------------------------------------------------------------
    assign mem_write_en = ex_mem_valid && ex_mem_mem_we && !reset;

    data_ram u_data_ram (
        .clk  (clk),
        .we   (mem_write_en),
        .addr (ex_mem_result),
        .wdata(ex_mem_store_data),
        .rdata(mem_rdata)
    );

    // 写回数据选择（在 MEM 级完成，再锁存进 MEM/WB）
    always @(*) begin
        case (ex_mem_wb_sel)
            WB_ALU:  mem_writeback_data = ex_mem_result;
            WB_MEM:  mem_writeback_data = mem_rdata;
            WB_PC4:  mem_writeback_data = ex_mem_pc4;
            default: mem_writeback_data = 32'd0;
        endcase
    end

    // MEM/WB 流水寄存器
    always @(posedge clk) begin
        if (reset) begin
            mem_wb_valid  <= 1'b0;
            mem_wb_rd     <= 5'd0;
            mem_wb_data   <= 32'd0;
            mem_wb_reg_we <= 1'b0;
        end
        else begin
            mem_wb_valid  <= ex_mem_valid;
            mem_wb_rd     <= ex_mem_rd;
            mem_wb_data   <= mem_writeback_data;
            mem_wb_reg_we <= ex_mem_reg_we;
        end
    end

    // -----------------------------------------------------------------
    // WB 阶段
    // -----------------------------------------------------------------
    assign regfile_we = mem_wb_valid && mem_wb_reg_we && !reset;

endmodule
