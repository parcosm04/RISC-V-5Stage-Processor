
`timescale 1ns / 1ps

module if_id (
    input wire clk,
    input wire reset,
    input wire enable,
    input wire flush,

    // Inputs from Instruction Fetch stage
    input wire [31:0] PC_in,
    input wire [31:0] PCPlus4_in,
    input wire [31:0] Instruction_in,

    // Outputs to Instruction Decode stage
    output reg [31:0] PC_out,
    output reg [31:0] PCPlus4_out,
    output reg [31:0] Instruction_out
);

    always @(posedge clk) begin
        if (reset || flush) begin
            PC_out          <= 32'b0;
            PCPlus4_out     <= 32'b0;
            Instruction_out <= 32'h00000013; // NOP
        end
        else if (enable) begin
            PC_out          <= PC_in;
            PCPlus4_out     <= PCPlus4_in;
            Instruction_out <= Instruction_in;
        end
    end

endmodule
