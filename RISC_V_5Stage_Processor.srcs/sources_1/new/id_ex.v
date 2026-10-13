
`timescale 1ns / 1ps

module id_ex (
    input wire clk,
    input wire reset,
    input wire enable,
    input wire flush,

    // Data inputs
    input wire [31:0] PC_in,
    input wire [31:0] ReadData1_in,
    input wire [31:0] ReadData2_in,
    input wire [31:0] Immediate_in,

    // Register addresses and instruction fields
    input wire [4:0] rs1_in,
    input wire [4:0] rs2_in,
    input wire [4:0] rd_in,
    input wire [2:0] funct3_in,

    // Control signals
    input wire RegWrite_in,
    input wire ALUSrc_in,
    input wire [3:0] ALUControl_in,
    input wire MemRead_in,
    input wire MemWrite_in,
    input wire [1:0] ResultSrc_in,
    input wire Branch_in,
    input wire Jump_in,
    input wire JALRSrc_in,

    // Registered outputs
    output reg [31:0] PC_out,
    output reg [31:0] ReadData1_out,
    output reg [31:0] ReadData2_out,
    output reg [31:0] Immediate_out,

    output reg [4:0] rs1_out,
    output reg [4:0] rs2_out,
    output reg [4:0] rd_out,
    output reg [2:0] funct3_out,

    output reg RegWrite_out,
    output reg ALUSrc_out,
    output reg [3:0] ALUControl_out,
    output reg MemRead_out,
    output reg MemWrite_out,
    output reg [1:0] ResultSrc_out,
    output reg Branch_out,
    output reg Jump_out,
    output reg JALRSrc_out
);

    always @(posedge clk) begin
        if (reset || flush) begin
            PC_out         <= 32'b0;
            ReadData1_out  <= 32'b0;
            ReadData2_out  <= 32'b0;
            Immediate_out  <= 32'b0;

            rs1_out        <= 5'b0;
            rs2_out        <= 5'b0;
            rd_out         <= 5'b0;
            funct3_out     <= 3'b0;

            RegWrite_out   <= 1'b0;
            ALUSrc_out     <= 1'b0;
            ALUControl_out <= 4'b0;
            MemRead_out    <= 1'b0;
            MemWrite_out   <= 1'b0;
            ResultSrc_out  <= 2'b0;
            Branch_out     <= 1'b0;
            Jump_out       <= 1'b0;
            JALRSrc_out    <= 1'b0;
        end
        else if (enable) begin
            PC_out         <= PC_in;
            ReadData1_out  <= ReadData1_in;
            ReadData2_out  <= ReadData2_in;
            Immediate_out  <= Immediate_in;

            rs1_out        <= rs1_in;
            rs2_out        <= rs2_in;
            rd_out         <= rd_in;
            funct3_out     <= funct3_in;

            RegWrite_out   <= RegWrite_in;
            ALUSrc_out     <= ALUSrc_in;
            ALUControl_out <= ALUControl_in;
            MemRead_out    <= MemRead_in;
            MemWrite_out   <= MemWrite_in;
            ResultSrc_out  <= ResultSrc_in;
            Branch_out     <= Branch_in;
            Jump_out       <= Jump_in;
            JALRSrc_out    <= JALRSrc_in;
        end
    end

endmodule
