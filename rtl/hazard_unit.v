`timescale 1ns/1ps

// =====================================================================
// hazard_unit.v
// 冒险检测单元
//
// 目前只产生 load-use 暂停信号:
//   EX 级是 load 指令，并且其目的寄存器非 0，
//   ID 级正在译码的指令需要读取该寄存器作为源操作数时，暂停一拍。
//
// 分支/跳转在 EX 级解析，控制冒险的冲刷与优先级在流水线顶层处理。
// =====================================================================
module hazard_unit (
    input        id_ex_valid,
    input        id_ex_mem_re,
    input  [4:0] id_ex_rd,

    input  [4:0] if_id_rs1,
    input  [4:0] if_id_rs2,

    output       load_use_stall
);

    assign load_use_stall =
        id_ex_valid && id_ex_mem_re && (id_ex_rd != 5'd0) &&
        ((if_id_rs1 == id_ex_rd) || (if_id_rs2 == id_ex_rd));

endmodule
