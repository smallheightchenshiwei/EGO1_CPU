`timescale 1ns/1ps

// =====================================================================
// forwarding_unit.v
// 数据前递控制单元（EX 级使用）
//
// forward_a / forward_b 编码:
//   2'b00 : 使用 ID/EX 中锁存的寄存器值
//   2'b10 : 使用 EX/MEM 级结果（最近一次写回）
//   2'b01 : 使用 MEM/WB 级写回数据
//
// 说明:
//   * EX/MEM 中的 load 指令正在读存储器，其 ALU 结果只是访存地址，
//     不能作为数据前递；load-use 冒险由 hazard_unit 暂停一拍解决。
//   * BL 指令写回的是 PC+4，前递值由流水线顶层根据 wb_sel 选择。
//   * R0 恒为 0，不参与前递。
// =====================================================================
module forwarding_unit (
    input  [4:0] id_ex_rs1,
    input  [4:0] id_ex_rs2,

    input        ex_mem_valid,
    input        ex_mem_reg_we,
    input        ex_mem_mem_re,
    input  [4:0] ex_mem_rd,

    input        mem_wb_valid,
    input        mem_wb_reg_we,
    input  [4:0] mem_wb_rd,

    output reg [1:0] forward_a,
    output reg [1:0] forward_b
);

    always @(*) begin
        forward_a = 2'b00;
        forward_b = 2'b00;

        // 优先级: EX/MEM（更年轻）高于 MEM/WB
        if (ex_mem_valid && ex_mem_reg_we && !ex_mem_mem_re &&
            (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs1)) begin
            forward_a = 2'b10;
        end
        else if (mem_wb_valid && mem_wb_reg_we &&
                 (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs1)) begin
            forward_a = 2'b01;
        end

        if (ex_mem_valid && ex_mem_reg_we && !ex_mem_mem_re &&
            (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs2)) begin
            forward_b = 2'b10;
        end
        else if (mem_wb_valid && mem_wb_reg_we &&
                 (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs2)) begin
            forward_b = 2'b01;
        end
    end

endmodule
