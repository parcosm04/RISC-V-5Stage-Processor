
`timescale 1ns / 1ps

module data_memory (
    input wire clk,
    input wire MemRead,
    input wire MemWrite,

    input wire [31:0] address,
    input wire [31:0] write_data,

    output wire [31:0] read_data
);

    // 256 words, each 32 bits wide
    reg [31:0] memory [0:255];

    integer i;

    initial begin
        for (i = 0; i < 256; i = i + 1)
            memory[i] = 32'b0;
    end

    // Word-aligned memory access
    wire [7:0] word_address;
    assign word_address = address[9:2];

    // Read operation
    assign read_data = MemRead
                     ? memory[word_address]
                     : 32'b0;

    // Write operation
    always @(posedge clk) begin
        if (MemWrite)
            memory[word_address] <= write_data;
    end

endmodule
