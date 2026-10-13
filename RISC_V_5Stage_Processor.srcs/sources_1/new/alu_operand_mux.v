
`timescale 1ns / 1ps

module alu_operand_mux (
    input wire [31:0] ReadData2,
    input wire [31:0] Immediate,
    input wire ALUSrc,

    output wire [31:0] OperandB
);

    assign OperandB = (ALUSrc == 1'b1)
                    ? Immediate
                    : ReadData2;

endmodule
