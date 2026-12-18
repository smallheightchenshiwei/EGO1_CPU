`timescale 1ns/1ps


module alu (
    input  [31:0] src1,
    input  [31:0] src2,
    input  [3:0]  alu_ctrl,
    output reg [31:0] result
);

    // ALU control codes
    localparam ALU_ADD = 4'd0;
    localparam ALU_SUB = 4'd1;
    localparam ALU_AND = 4'd2;
    localparam ALU_OR  = 4'd3;
    localparam ALU_XOR = 4'd4;
    localparam ALU_SLT = 4'd5;
    localparam ALU_SLL = 4'd6;
    localparam ALU_SRL = 4'd7;
    localparam ALU_SRA = 4'd8;
    localparam ALU_MUL = 4'd9;
    localparam ALU_SLTU = 4'd12;
    localparam ALU_NOR  = 4'd13;
    localparam ALU_ANDN = 4'd14;
    localparam ALU_ORN  = 4'd15;

    always @(*) begin
        case (alu_ctrl)

            ALU_ADD:
                result = src1 + src2;

            ALU_SUB:
                result = src1 - src2;

            ALU_AND:
                result = src1 & src2;

            ALU_OR:
                result = src1 | src2;

            ALU_XOR:
                result = src1 ^ src2;

            ALU_SLT:
                result = ($signed(src1) < $signed(src2)) ? 32'd1 : 32'd0;

            ALU_SLL:
                result = src1 << src2[4:0];

            ALU_SRL:
                result = src1 >> src2[4:0];

            ALU_SRA:
                result = $signed(src1) >>> src2[4:0];

            ALU_MUL:
                result = src1 * src2;

            ALU_SLTU:
                result = ({1'b0, src1} < {1'b0, src2}) ? 32'd1 : 32'd0;

            ALU_NOR:
                result = ~(src1 | src2);

            ALU_ANDN:
                result = src1 & ~src2;

            ALU_ORN:
                result = src1 | ~src2;

            default:
                result = 32'b0;

        endcase
    end

endmodule
