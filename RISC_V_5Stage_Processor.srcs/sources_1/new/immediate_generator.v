
`timescale 1ns / 1ps

module immediate_generator (
    input wire [31:0] Instr,
    input wire [2:0] ImmSrc,
    output reg [31:0] ImmExt
);

    always @(*) begin
        case (ImmSrc)

            // I-type
            3'b000:
                ImmExt = {{20{Instr[31]}}, Instr[31:20]};

            // S-type
            3'b001:
                ImmExt = {{20{Instr[31]}},
                          Instr[31:25], Instr[11:7]};

            // B-type
            3'b010:
                ImmExt = {{19{Instr[31]}}, Instr[31],
                          Instr[7], Instr[30:25],
                          Instr[11:8], 1'b0};

            // J-type
            3'b011:
                ImmExt = {{11{Instr[31]}}, Instr[31],
                          Instr[19:12], Instr[20],
                          Instr[30:21], 1'b0};

            default:
                ImmExt = 32'b0;

        endcase
    end

endmodule
