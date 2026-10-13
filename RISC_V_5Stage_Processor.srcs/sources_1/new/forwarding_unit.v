
`timescale 1ns / 1ps

module forwarding_unit (
    input wire [4:0] ID_EX_rs1,
    input wire [4:0] ID_EX_rs2,

    input wire [4:0] EX_MEM_rd,
    input wire EX_MEM_RegWrite,

    input wire [4:0] MEM_WB_rd,
    input wire MEM_WB_RegWrite,

    output reg [1:0] ForwardA,
    output reg [1:0] ForwardB
);

    always @(*) begin

        // Default: use register-file values
        ForwardA = 2'b00;
        ForwardB = 2'b00;

        // Forward operand A from EX/MEM
        if (EX_MEM_RegWrite &&
            (EX_MEM_rd != 5'd0) &&
            (EX_MEM_rd == ID_EX_rs1))
            ForwardA = 2'b10;

        // Forward operand B from EX/MEM
        if (EX_MEM_RegWrite &&
            (EX_MEM_rd != 5'd0) &&
            (EX_MEM_rd == ID_EX_rs2))
            ForwardB = 2'b10;

        // MEM/WB forwarding (lower priority)
        if (MEM_WB_RegWrite &&
            (MEM_WB_rd != 5'd0) &&
            (MEM_WB_rd == ID_EX_rs1) &&
            !(EX_MEM_RegWrite &&
              (EX_MEM_rd != 5'd0) &&
              (EX_MEM_rd == ID_EX_rs1)))
            ForwardA = 2'b01;

        if (MEM_WB_RegWrite &&
            (MEM_WB_rd != 5'd0) &&
            (MEM_WB_rd == ID_EX_rs2) &&
            !(EX_MEM_RegWrite &&
              (EX_MEM_rd != 5'd0) &&
              (EX_MEM_rd == ID_EX_rs2)))
            ForwardB = 2'b01;

    end

endmodule
