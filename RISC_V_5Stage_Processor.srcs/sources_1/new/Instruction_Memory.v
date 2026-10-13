`timescale 1ns / 1ps

module Instruction_Memory (
    input wire [31:0] address,
    output wire [31:0] instruction
);

    reg [31:0] memory [0:255];
    integer i;

    initial begin
        // Initialize all locations to NOP
        for (i = 0; i < 256; i = i + 1)
            memory[i] = 32'h00000013;

        // Original program
        memory[0]  = 32'h01400113; // ADDI x2, x0, 20
        memory[1]  = 32'h00A00193; // ADDI x3, x0, 10
        memory[2]  = 32'h00312023; // SW   x3, 0(x2)
        memory[3]  = 32'h00012203; // LW   x4, 0(x2)
        memory[4]  = 32'h003202B3; // ADD  x5, x4, x3

        // R-type ALU tests
        memory[5]  = 32'h403182B3; // SUB x5, x3, x3
        memory[6]  = 32'h00317333; // AND x6, x2, x3
        memory[7]  = 32'h003163B3; // OR  x7, x2, x3
        memory[8]  = 32'h00314433; // XOR x8, x2, x3
        memory[9]  = 32'h003114B3; // SLL x9, x2, x3
        memory[10] = 32'h00315533; // SRL x10, x2, x3

        // I-type logical tests
        memory[11] = 32'h00A17313; // ANDI x6, x2, 10
        memory[12] = 32'h00A16393; // ORI  x7, x2, 10
        memory[13] = 32'h00A14413; // XORI x8, x2, 10

        // BEQ tests
        memory[14] = 32'h00210463; // BEQ x2, x2, +8 (taken)
        memory[15] = 32'h06300593; // ADDI x11, x0, 99 (skip)
        memory[16] = 32'h00100593; // ADDI x11, x0, 1
        memory[17] = 32'h00310463; // BEQ x2, x3, +8 (not taken)
        memory[18] = 32'h00200613; // ADDI x12, x0, 2

        // BNE tests
        memory[19] = 32'h00311463; // BNE x2, x3, +8 (taken)
        memory[20] = 32'h06300693; // ADDI x13, x0, 99 (skip)
        memory[21] = 32'h00300693; // ADDI x13, x0, 3
        memory[22] = 32'h00211463; // BNE x2, x2, +8 (not taken)
        memory[23] = 32'h00400713; // ADDI x14, x0, 4

        // JAL test
        memory[24] = 32'h008003EF; // JAL x7, +8
        memory[25] = 32'h06300793; // ADDI x15, x0, 99 (skip)
        memory[26] = 32'h00500793; // ADDI x15, x0, 5 (target)

        // JALR test
        memory[27] = 32'h08800413; // ADDI x8, x0, 136
        memory[28] = 32'h008404E7; // JALR x9, 8(x8)
        memory[29] = 32'h06300813; // ADDI x16, x0, 99 (skip)
        memory[30] = 32'h00000013; // NOP
        memory[31] = 32'h00000013; // NOP
        memory[32] = 32'h00000013; // NOP
        memory[33] = 32'h00000013; // NOP
        memory[34] = 32'h00000013; // NOP
        memory[35] = 32'h00000013; // NOP
        memory[36] = 32'h00600813; // ADDI x16, x0, 6 (target)

        // Existing forwarding and load-use tests
        memory[37] = 32'h00012883; // LW   x17, 0(x2)
        memory[38] = 32'h00388933; // ADD  x18, x17, x3
        memory[39] = 32'h00500993; // ADDI x19, x0, 5
        memory[40] = 32'h00198A13; // ADDI x20, x19, 1
        memory[41] = 32'h001A0A93; // ADDI x21, x20, 1
        memory[42] = 32'h00700B13; // ADDI x22, x0, 7
        memory[43] = 32'h016B0463; // BEQ  x22, x22, +8
        memory[44] = 32'h06300B93; // ADDI x23, x0, 99 (skip)
        memory[45] = 32'h00900B93; // ADDI x23, x0, 9 (target)

        // =================================================
        // NEW TARGETED FORWARDING AND HAZARD TESTS
        // =================================================

        memory[46] = 32'h00A00C13; // ADDI x24, x0, 10
        memory[47] = 32'h005C0C93; // ADDI x25, x24, 5 -> x25=15 (EX/MEM)

        // Two writes to x26 followed by a consumer.
        // Consumer must use the newest value (2), not stale value (1).
        memory[48] = 32'h00100D13; // ADDI x26, x0, 1
        memory[49] = 32'h00200D13; // ADDI x26, x0, 2
        memory[50] = 32'h018D0DB3; // ADD  x27, x26, x24 -> x27=12

        // Load-to-store dependency: store loaded x28 to address 24.
        memory[51] = 32'h00012E03; // LW   x28, 0(x2) -> x28=10
        memory[52] = 32'h01C12223; // SW   x28, 4(x2) -> DMEM word 6=10

        // Branch uses x29 immediately after it is produced.
        memory[53] = 32'h00700E93; // ADDI x29, x0, 7
        memory[54] = 32'h016E8463; // BEQ  x29, x22, +8 (taken)
        memory[55] = 32'h06300F13; // ADDI x30, x0, 99 (skip)
        memory[56] = 32'h03700F13; // ADDI x30, x0, 55 (branch target)

        // JALR base is produced immediately before JALR.
        // Target address 256 = instruction index 64.
        memory[57] = 32'h10000F93; // ADDI x31, x0, 256
        memory[58] = 32'h000F80E7; // JALR x1, 0(x31) -> target 256
        memory[59] = 32'h05800F13; // ADDI x30, x0, 88 (skip)
        memory[60] = 32'h00000013; // NOP
        memory[61] = 32'h00000013; // NOP
        memory[62] = 32'h00000013; // NOP
        memory[63] = 32'h00000013; // NOP
        memory[64] = 32'h04000F13; // ADDI x30, x0, 64 (JALR target)

        // Halt: infinite loop (JAL x0, 0) so the program doesn't wrap and re-run
        memory[65] = 32'h0000006F;
    end

    // Word-aligned instruction fetch
    assign instruction = memory[address[9:2]];

endmodule
