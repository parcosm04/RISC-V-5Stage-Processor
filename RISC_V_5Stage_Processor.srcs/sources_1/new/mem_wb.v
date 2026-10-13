`timescale 1ns / 1ps

module mem_wb (
    input wire clk,
    input wire reset,
    input wire enable,
    input wire flush,

    // Data from Memory stage
    input wire [31:0] ALUResult_in,
    input wire [31:0] ReadData_in,
    input wire [31:0] PCPlus4_in,

    // Destination register
    input wire [4:0] rd_in,

    // Control signals
    input wire RegWrite_in,
    input wire [1:0] ResultSrc_in,

    // Outputs to Write Back stage
    output reg [31:0] ALUResult_out,
    output reg [31:0] ReadData_out,
    output reg [31:0] PCPlus4_out,

    output reg [4:0] rd_out,

    output reg RegWrite_out,
    output reg [1:0] ResultSrc_out
);

    always @(posedge clk) begin
        if (reset || flush) begin
            ALUResult_out <= 32'b0;
            ReadData_out  <= 32'b0;
            PCPlus4_out   <= 32'b0;

            rd_out <= 5'b0;

            RegWrite_out  <= 1'b0;
            ResultSrc_out <= 2'b0;
        end
        else if (enable) begin
            ALUResult_out <= ALUResult_in;
            ReadData_out  <= ReadData_in;
            PCPlus4_out   <= PCPlus4_in;

            rd_out <= rd_in;

            RegWrite_out  <= RegWrite_in;
            ResultSrc_out <= ResultSrc_in;
        end
    end

endmodule
