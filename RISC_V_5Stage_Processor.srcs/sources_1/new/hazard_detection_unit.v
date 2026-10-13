
`timescale 1ns / 1ps

module hazard_detection_unit (
    input wire ID_EX_MemRead,
    input wire [4:0] ID_EX_rd,

    input wire [4:0] IF_ID_rs1,
    input wire [4:0] IF_ID_rs2,
    input wire [6:0] IF_ID_opcode,

    output reg PCWrite,
    output reg IF_ID_Write,
    output reg ControlFlush
);

    reg uses_rs1;
    reg uses_rs2;

    always @(*) begin

        // Determine which source operands are used
        uses_rs1 = 1'b0;
        uses_rs2 = 1'b0;

        case (IF_ID_opcode)

            // R-type arithmetic and logical instructions
            7'b0110011: begin
                uses_rs1 = 1'b1;
                uses_rs2 = 1'b1;
            end

            // I-type arithmetic and logical instructions
            7'b0010011: begin
                uses_rs1 = 1'b1;
            end

            // Load
            7'b0000011: begin
                uses_rs1 = 1'b1;
            end

            // Store
            7'b0100011: begin
                uses_rs1 = 1'b1;
                uses_rs2 = 1'b1;
            end

            // Branch
            7'b1100011: begin
                uses_rs1 = 1'b1;
                uses_rs2 = 1'b1;
            end

            // JAL
            7'b1101111: begin
                uses_rs1 = 1'b0;
                uses_rs2 = 1'b0;
            end

            // JALR
            7'b1100111: begin
                uses_rs1 = 1'b1;
            end

            default: begin
                uses_rs1 = 1'b0;
                uses_rs2 = 1'b0;
            end

        endcase

        // Default: no stall
        PCWrite = 1'b1;
        IF_ID_Write = 1'b1;
        ControlFlush = 1'b0;

        // Detect a genuine load-use hazard
        if (ID_EX_MemRead &&
            (ID_EX_rd != 5'd0) &&
            (((uses_rs1) && (ID_EX_rd == IF_ID_rs1)) ||
             ((uses_rs2) && (ID_EX_rd == IF_ID_rs2)))) begin

            PCWrite = 1'b0;
            IF_ID_Write = 1'b0;
            ControlFlush = 1'b1;

        end

    end

endmodule
