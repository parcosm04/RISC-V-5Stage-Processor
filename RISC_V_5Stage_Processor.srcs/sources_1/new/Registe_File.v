
`timescale 1ns / 1ps

module Register_File (
    input wire clk,
    input wire RegWrite,

    input wire [4:0] rs1,
    input wire [4:0] rs2,
    input wire [4:0] rd,

    input wire [31:0] write_data,

    output wire [31:0] read_data1,
    output wire [31:0] read_data2,

    input wire [4:0] debug_addr,
    output wire [31:0] debug_data
);

    // 32 registers, each 32 bits wide
    reg [31:0] registers [0:31];

    integer i;

    // Initialize all registers to zero
    initial begin
        for (i = 0; i < 32; i = i + 1)
            registers[i] = 32'b0;
    end

    // Asynchronous normal read ports
    // x0 always reads as zero
    assign read_data1 = (rs1 == 5'd0)
                      ? 32'b0 : registers[rs1];

    assign read_data2 = (rs2 == 5'd0)
                      ? 32'b0 : registers[rs2];

    // Asynchronous debug read port
    assign debug_data = (debug_addr == 5'd0)
                      ? 32'b0 : registers[debug_addr];

    // Synchronous write port
    // x0 cannot be modified
    always @(posedge clk) begin
        if (RegWrite && (rd != 5'd0))
            registers[rd] <= write_data;
    end

endmodule
