
`timescale 1ns / 1ps

module control_unit (
    input wire [6:0] opcode,
    input wire [2:0] funct3,
    input wire [6:0] funct7,

    output reg RegWrite,
    output reg ALUSrc,
    output reg [3:0] ALUControl,
    output reg [2:0] ImmSrc,
    output reg MemRead,
    output reg MemWrite,
    output reg [1:0] ResultSrc,
    output reg Branch,
    output reg Jump,
    output reg JALRSrc
);

    always @(*) begin

        // Safe default control signals
        RegWrite   = 1'b0;
        ALUSrc     = 1'b0;
        ALUControl = 4'b0000;
        ImmSrc     = 3'b000;
        MemRead    = 1'b0;
        MemWrite   = 1'b0;
        ResultSrc  = 2'b00;
        Branch     = 1'b0;
        Jump       = 1'b0;
        JALRSrc    = 1'b0;

        case (opcode)

            // R-type: ADD, SUB, AND, OR, XOR, SLL, SRL
            7'b0110011: begin
                case (funct3)

                    // ADD and SUB
                    3'b000: begin
                        if (funct7 == 7'b0000000) begin
                            ALUControl = 4'b0000;
                            RegWrite = 1'b1;
                        end
                        else if (funct7 == 7'b0100000) begin
                            ALUControl = 4'b0001;
                            RegWrite = 1'b1;
                        end
                    end

                    // AND
                    3'b111: begin
                        if (funct7 == 7'b0000000) begin
                            ALUControl = 4'b0010;
                            RegWrite = 1'b1;
                        end
                    end

                    // OR
                    3'b110: begin
                        if (funct7 == 7'b0000000) begin
                            ALUControl = 4'b0011;
                            RegWrite = 1'b1;
                        end
                    end

                    // XOR
                    3'b100: begin
                        if (funct7 == 7'b0000000) begin
                            ALUControl = 4'b0100;
                            RegWrite = 1'b1;
                        end
                    end

                    // SLL
                    3'b001: begin
                        if (funct7 == 7'b0000000) begin
                            ALUControl = 4'b0101;
                            RegWrite = 1'b1;
                        end
                    end

                    // SRL
                    3'b101: begin
                        if (funct7 == 7'b0000000) begin
                            ALUControl = 4'b0110;
                            RegWrite = 1'b1;
                        end
                    end

                    // Unsupported funct3
                    default: begin
                    end

                endcase
            end

            // I-type: ADDI, ANDI, ORI, XORI
            7'b0010011: begin
                case (funct3)

                    // ADDI
                    3'b000: begin
                        ALUSrc = 1'b1;
                        ALUControl = 4'b0000;
                        RegWrite = 1'b1;
                    end

                    // ANDI
                    3'b111: begin
                        ALUSrc = 1'b1;
                        ALUControl = 4'b0010;
                        RegWrite = 1'b1;
                    end

                    // ORI
                    3'b110: begin
                        ALUSrc = 1'b1;
                        ALUControl = 4'b0011;
                        RegWrite = 1'b1;
                    end

                    // XORI
                    3'b100: begin
                        ALUSrc = 1'b1;
                        ALUControl = 4'b0100;
                        RegWrite = 1'b1;
                    end

                    // Unsupported funct3
                    default: begin
                    end

                endcase
            end

            // LW
            7'b0000011: begin
                if (funct3 == 3'b010) begin
                    RegWrite = 1'b1;
                    ALUSrc = 1'b1;
                    MemRead = 1'b1;
                    ResultSrc = 2'b01;
                end
            end

            // SW
            7'b0100011: begin
                if (funct3 == 3'b010) begin
                    ALUSrc = 1'b1;
                    ImmSrc = 3'b001;
                    MemWrite = 1'b1;
                end
            end

            // BEQ and BNE
            7'b1100011: begin
                if (funct3 == 3'b000 ||
                    funct3 == 3'b001) begin

                    ALUControl = 4'b0001;
                    ImmSrc = 3'b010;
                    Branch = 1'b1;
                end
            end

            // JAL
            7'b1101111: begin
                RegWrite = 1'b1;
                ResultSrc = 2'b10;
                ImmSrc = 3'b011;
                Jump = 1'b1;
            end

            // JALR
            7'b1100111: begin
                if (funct3 == 3'b000) begin
                    RegWrite = 1'b1;
                    ResultSrc = 2'b10;
                    ImmSrc = 3'b000;
                    Jump = 1'b1;
                    JALRSrc = 1'b1;
                end
            end

            // Unsupported opcode
            default: begin
            end

        endcase
    end

endmodule
