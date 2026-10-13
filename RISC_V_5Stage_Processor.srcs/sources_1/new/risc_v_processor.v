
`timescale 1ns / 1ps

module risc_v_processor(
    input  wire        clk,
    input  wire        reset,
    input  wire [4:0]  debug_reg_addr,
    output wire [31:0] debug_pc,
    output wire [31:0] debug_instruction,
    output wire [31:0] debug_reg_data
);

    // =====================================================
    // 1. PROGRAM COUNTER AND INSTRUCTION FETCH
    // =====================================================

    reg [31:0] pc;

    wire [31:0] instruction;
    wire [31:0] pc_plus4;
    wire [31:0] next_pc;

    wire PCWrite;
    wire IF_ID_Write;
    wire ControlFlush;

    wire branch_taken;
    wire pc_redirect;
    wire [31:0] branch_target;

    assign pc_plus4 = pc + 32'd4;

    // A branch redirect takes priority over a normal PC update.
    always @(posedge clk) begin
        if (reset)
            pc <= 32'b0;
        else if (pc_redirect)
            pc <= next_pc;
        else if (PCWrite)
            pc <= pc_plus4;
    end

    Instruction_Memory IMEM (
        .address(pc),
        .instruction(instruction)
    );

    // =====================================================
    // 2. IF/ID PIPELINE REGISTER
    // =====================================================

    wire [31:0] ifid_pc;
    wire [31:0] ifid_pc_plus4;
    wire [31:0] ifid_instruction;

    if_id IF_ID (
        .clk(clk),
        .reset(reset),
        .enable(IF_ID_Write),
        .flush(pc_redirect),
        .PC_in(pc),
        .PCPlus4_in(pc_plus4),
        .Instruction_in(instruction),
        .PC_out(ifid_pc),
        .PCPlus4_out(ifid_pc_plus4),
        .Instruction_out(ifid_instruction)
    );

    // =====================================================
    // 3. INSTRUCTION DECODING
    // =====================================================

    wire [6:0] id_opcode;
    wire [2:0] id_funct3;
    wire [6:0] id_funct7;

    wire [4:0] id_rs1;
    wire [4:0] id_rs2;
    wire [4:0] id_rd;

    assign id_opcode = ifid_instruction[6:0];
    assign id_rd     = ifid_instruction[11:7];
    assign id_funct3 = ifid_instruction[14:12];
    assign id_rs1    = ifid_instruction[19:15];
    assign id_rs2    = ifid_instruction[24:20];
    assign id_funct7 = ifid_instruction[31:25];

    // =====================================================
    // 4. CONTROL UNIT
    // =====================================================

    wire id_RegWrite;
    wire id_ALUSrc;
    wire [3:0] id_ALUControl;
    wire [2:0] id_ImmSrc;
    wire id_MemRead;
    wire id_MemWrite;
    wire [1:0] id_ResultSrc;
    wire id_Branch;
    wire id_Jump;
    wire id_JALRSrc;

    control_unit CU (
        .opcode(id_opcode),
        .funct3(id_funct3),
        .funct7(id_funct7),
        .RegWrite(id_RegWrite),
        .ALUSrc(id_ALUSrc),
        .ALUControl(id_ALUControl),
        .ImmSrc(id_ImmSrc),
        .MemRead(id_MemRead),
        .MemWrite(id_MemWrite),
        .ResultSrc(id_ResultSrc),
        .Branch(id_Branch),
        .Jump(id_Jump),
        .JALRSrc(id_JALRSrc)
    );

    // =====================================================
    // 5. REGISTER FILE AND WRITE-BACK BYPASS
    // =====================================================

    wire [31:0] id_read_data1;
    wire [31:0] id_read_data2;

    wire [31:0] rf_read_data1;
    wire [31:0] rf_read_data2;
    wire [31:0] rf_debug_data;

    wire [4:0] wb_rd;
    wire wb_RegWrite;
    wire [31:0] wb_result;

    Register_File RF (
        .clk(clk),
        .RegWrite(wb_RegWrite),
        .rs1(id_rs1),
        .rs2(id_rs2),
        .rd(wb_rd),
        .write_data(wb_result),
        .read_data1(rf_read_data1),
        .read_data2(rf_read_data2),
        .debug_addr(debug_reg_addr),
        .debug_data(rf_debug_data)
    );

    assign id_read_data1 =
        (wb_RegWrite && (wb_rd != 5'd0) &&
         (wb_rd == id_rs1))
        ? wb_result : rf_read_data1;

    assign id_read_data2 =
        (wb_RegWrite && (wb_rd != 5'd0) &&
         (wb_rd == id_rs2))
        ? wb_result : rf_read_data2;

    // =====================================================
    // 6. IMMEDIATE GENERATOR
    // =====================================================

    wire [31:0] id_immediate;

    immediate_generator IMM_GEN (
        .Instr(ifid_instruction),
        .ImmSrc(id_ImmSrc),
        .ImmExt(id_immediate)
    );

    // =====================================================
    // 7. ID/EX PIPELINE REGISTER
    // =====================================================

    wire [31:0] ex_pc;
    wire [31:0] ex_read_data1;
    wire [31:0] ex_read_data2;
    wire [31:0] ex_immediate;

    wire [4:0] ex_rs1;
    wire [4:0] ex_rs2;
    wire [4:0] ex_rd;
    wire [2:0] ex_funct3;

    wire ex_RegWrite;
    wire ex_ALUSrc;
    wire [3:0] ex_ALUControl;
    wire ex_MemRead;
    wire ex_MemWrite;
    wire [1:0] ex_ResultSrc;
    wire ex_Branch;
    wire ex_Jump;
    wire ex_JALRSrc;

    id_ex ID_EX (
        .clk(clk),
        .reset(reset),
        .enable(1'b1),
        .flush(ControlFlush || pc_redirect),

        .PC_in(ifid_pc),
        .ReadData1_in(id_read_data1),
        .ReadData2_in(id_read_data2),
        .Immediate_in(id_immediate),

        .rs1_in(id_rs1),
        .rs2_in(id_rs2),
        .rd_in(id_rd),
        .funct3_in(id_funct3),

        .RegWrite_in(id_RegWrite),
        .ALUSrc_in(id_ALUSrc),
        .ALUControl_in(id_ALUControl),
        .MemRead_in(id_MemRead),
        .MemWrite_in(id_MemWrite),
        .ResultSrc_in(id_ResultSrc),
        .Branch_in(id_Branch),
        .Jump_in(id_Jump),
        .JALRSrc_in(id_JALRSrc),

        .PC_out(ex_pc),
        .ReadData1_out(ex_read_data1),
        .ReadData2_out(ex_read_data2),
        .Immediate_out(ex_immediate),

        .rs1_out(ex_rs1),
        .rs2_out(ex_rs2),
        .rd_out(ex_rd),
        .funct3_out(ex_funct3),

        .RegWrite_out(ex_RegWrite),
        .ALUSrc_out(ex_ALUSrc),
        .ALUControl_out(ex_ALUControl),
        .MemRead_out(ex_MemRead),
        .MemWrite_out(ex_MemWrite),
        .ResultSrc_out(ex_ResultSrc),
        .Branch_out(ex_Branch),
        .Jump_out(ex_Jump),
        .JALRSrc_out(ex_JALRSrc)
    );

    // =====================================================
    // 8. LOAD-USE HAZARD DETECTION
    // =====================================================

    hazard_detection_unit HDU (
        .ID_EX_MemRead(ex_MemRead),
        .ID_EX_rd(ex_rd),
        .IF_ID_rs1(id_rs1),
        .IF_ID_rs2(id_rs2),
        .IF_ID_opcode(id_opcode),
        .PCWrite(PCWrite),
        .IF_ID_Write(IF_ID_Write),
        .ControlFlush(ControlFlush)
    );

    // =====================================================
    // 9. EX/MEM PIPELINE SIGNALS
    // =====================================================

    wire [31:0] mem_alu_result;
    wire [31:0] mem_write_data;
    wire [31:0] mem_pc_plus4;
    wire [31:0] mem_read_data;

    wire [4:0] mem_rd;

    wire mem_RegWrite;
    wire mem_MemRead;
    wire mem_MemWrite;
    wire [1:0] mem_ResultSrc;

    // =====================================================
    // 10. FORWARDING UNIT
    // =====================================================

    wire [1:0] forwardA;
    wire [1:0] forwardB;

    wire [31:0] forward_memwb_result;
    wire [31:0] ex_forwarded_A;
    wire [31:0] ex_forwarded_B;

    forwarding_unit FU (
        .ID_EX_rs1(ex_rs1),
        .ID_EX_rs2(ex_rs2),
        .EX_MEM_rd(mem_rd),
        .EX_MEM_RegWrite(mem_RegWrite),
        .MEM_WB_rd(wb_rd),
        .MEM_WB_RegWrite(wb_RegWrite),
        .ForwardA(forwardA),
        .ForwardB(forwardB)
    );

    // =====================================================
    // 11. WRITE-BACK FORWARDING
    // =====================================================

    wire [31:0] wb_alu_result;
    wire [31:0] wb_read_data;
    wire [31:0] wb_pc_plus4;
    wire [1:0] wb_ResultSrc;

    assign forward_memwb_result =
        (wb_ResultSrc == 2'b01) ? wb_read_data :
        (wb_ResultSrc == 2'b10) ? wb_pc_plus4 :
                                  wb_alu_result;

    assign ex_forwarded_A =
        (forwardA == 2'b10) ?
            ((mem_ResultSrc == 2'b01) ?
                mem_read_data : mem_alu_result) :
        (forwardA == 2'b01) ?
            forward_memwb_result :
            ex_read_data1;

    assign ex_forwarded_B =
        (forwardB == 2'b10) ?
            ((mem_ResultSrc == 2'b01) ?
                mem_read_data : mem_alu_result) :
        (forwardB == 2'b01) ?
            forward_memwb_result :
            ex_read_data2;

    // =====================================================
    // 12. ALU INPUT MULTIPLEXER
    // =====================================================

    wire [31:0] ex_operandB;

    alu_operand_mux ALU_MUX (
        .ReadData2(ex_forwarded_B),
        .Immediate(ex_immediate),
        .ALUSrc(ex_ALUSrc),
        .OperandB(ex_operandB)
    );

    // =====================================================
    // 13. ALU
    // =====================================================

    wire [31:0] ex_alu_result;
    wire ex_zero;

    alu ALU (
        .A(ex_forwarded_A),
        .B(ex_operandB),
        .ALUControl(ex_ALUControl),
        .Result(ex_alu_result),
        .Zero(ex_zero)
    );

    // =====================================================
    // 14. BEQ / BNE BRANCH LOGIC
    // =====================================================

    // BEQ: funct3 = 000
    // BNE: funct3 = 001
    assign branch_taken =
        ex_Branch &&
        (
            ((ex_funct3 == 3'b000) &&
             (ex_forwarded_A == ex_forwarded_B))
            ||
            ((ex_funct3 == 3'b001) &&
             (ex_forwarded_A != ex_forwarded_B))
        );

wire jump_taken;
wire [31:0] jalr_target;

assign jump_taken = ex_Jump;

assign branch_target = ex_pc + ex_immediate;

// JALR target: forwarded rs1 + immediate, with bit 0 cleared
assign jalr_target = (ex_forwarded_A + ex_immediate) & 32'hFFFFFFFE;

// Redirect for a taken branch or any jump
assign pc_redirect = branch_taken || jump_taken;

// Select the correct destination address
assign next_pc =
    (jump_taken && ex_JALRSrc) ? jalr_target :
    (jump_taken)                ? branch_target :
    (branch_taken)              ? branch_target :
                                  pc_plus4;

    // =====================================================
    // 15. EX/MEM PIPELINE REGISTER
    // =====================================================

    ex_mem EX_MEM (
        .clk(clk),
        .reset(reset),
        .enable(1'b1),
        .flush(1'b0),

        .ALUResult_in(ex_alu_result),
        .WriteData_in(ex_forwarded_B),
        .PCPlus4_in(ex_pc + 32'd4),
        .rd_in(ex_rd),

        .RegWrite_in(ex_RegWrite),
        .MemRead_in(ex_MemRead),
        .MemWrite_in(ex_MemWrite),
        .ResultSrc_in(ex_ResultSrc),

        .ALUResult_out(mem_alu_result),
        .WriteData_out(mem_write_data),
        .PCPlus4_out(mem_pc_plus4),
        .rd_out(mem_rd),

        .RegWrite_out(mem_RegWrite),
        .MemRead_out(mem_MemRead),
        .MemWrite_out(mem_MemWrite),
        .ResultSrc_out(mem_ResultSrc)
    );

    // =====================================================
    // 16. DATA MEMORY
    // =====================================================

    data_memory DMEM (
        .clk(clk),
        .MemRead(mem_MemRead),
        .MemWrite(mem_MemWrite),
        .address(mem_alu_result),
        .write_data(mem_write_data),
        .read_data(mem_read_data)
    );

    // =====================================================
    // 17. MEM/WB PIPELINE REGISTER
    // =====================================================

    mem_wb MEM_WB (
        .clk(clk),
        .reset(reset),
        .enable(1'b1),
        .flush(1'b0),

        .ALUResult_in(mem_alu_result),
        .ReadData_in(mem_read_data),
        .PCPlus4_in(mem_pc_plus4),
        .rd_in(mem_rd),

        .RegWrite_in(mem_RegWrite),
        .ResultSrc_in(mem_ResultSrc),

        .ALUResult_out(wb_alu_result),
        .ReadData_out(wb_read_data),
        .PCPlus4_out(wb_pc_plus4),
        .rd_out(wb_rd),

        .RegWrite_out(wb_RegWrite),
        .ResultSrc_out(wb_ResultSrc)
    );

    // =====================================================
    // 18. WRITE-BACK MULTIPLEXER
    // =====================================================

    writeback_mux WB_MUX (
        .ALUResult(wb_alu_result),
        .ReadData(wb_read_data),
        .PCPlus4(wb_pc_plus4),
        .ResultSrc(wb_ResultSrc),
        .Result(wb_result)
    );
    // =====================================================
    // 19. DEBUG OUTPUTS
    // =====================================================
    // These outputs make internal processor state observable.
    // debug_reg_addr selects one register from the register file.

    assign debug_pc          = pc;
    assign debug_instruction = instruction;
    assign debug_reg_data    = rf_debug_data;

endmodule
