`timescale 1ns / 1ps

// =============================================================================
//  FULL REGRESSION TESTBENCH - 5-stage pipelined RV32 processor
//
//  PART 1 : Direct ALU tests (+ Zero flag)
//  PART 2 : Built-in program in Instruction_Memory (hard-coded expected values)
//  PART 3 : Directed hazard / forwarding / branch / jump tests
//  PART 4 : Random regression (hazard-heavy programs) vs. reference model
//  PART 5 : Reset behaviour (power-up + mid-run reset)
//  Always-on monitors: x0 stays zero, PC / IF-ID hold during a stall,
//                      debug port consistency, functional coverage.
//
//  Result: prints "ALL TESTS PASSED" or "REGRESSION FAILED".
// =============================================================================

module risc_v_processor_tb;

    parameter N_RANDOM = 1000;   // number of random programs

    // -------------------------------------------------------------------------
    // DUT
    // -------------------------------------------------------------------------
    reg         clk = 1'b0;
    reg         reset = 1'b1;
    reg  [4:0]  debug_reg_addr = 5'd0;
    wire [31:0] debug_pc;
    wire [31:0] debug_instruction;
    wire [31:0] debug_reg_data;

    risc_v_processor dut (
        .clk(clk),
        .reset(reset),
        .debug_reg_addr(debug_reg_addr),
        .debug_pc(debug_pc),
        .debug_instruction(debug_instruction),
        .debug_reg_data(debug_reg_data)
    );

    // Independent ALU instance for direct tests
    reg  [31:0] test_A = 32'b0;
    reg  [31:0] test_B = 32'b0;
    reg  [3:0]  test_ALUControl = 4'b0;
    wire [31:0] test_Result;
    wire        test_Zero;

    alu ALU_TEST (
        .A(test_A), .B(test_B), .ALUControl(test_ALUControl),
        .Result(test_Result), .Zero(test_Zero)
    );

    // Independent immediate generator for direct tests
    reg  [31:0] imm_instr = 32'b0;
    reg  [2:0]  imm_sel   = 3'b0;
    wire [31:0] imm_out;

    immediate_generator IMM_TEST (.Instr(imm_instr), .ImmSrc(imm_sel), .ImmExt(imm_out));

    // Independent control unit for decode-table tests (spec Section 8)
    reg  [31:0] cu_instr = 32'b0;
    wire        cu_RegWrite, cu_ALUSrc, cu_MemRead, cu_MemWrite;
    wire        cu_Branch, cu_Jump, cu_JALRSrc;
    wire [3:0]  cu_ALUControl;
    wire [2:0]  cu_ImmSrc;
    wire [1:0]  cu_ResultSrc;

    control_unit CU_TEST (
        .opcode(cu_instr[6:0]), .funct3(cu_instr[14:12]), .funct7(cu_instr[31:25]),
        .RegWrite(cu_RegWrite), .ALUSrc(cu_ALUSrc), .ALUControl(cu_ALUControl),
        .ImmSrc(cu_ImmSrc), .MemRead(cu_MemRead), .MemWrite(cu_MemWrite),
        .ResultSrc(cu_ResultSrc), .Branch(cu_Branch), .Jump(cu_Jump),
        .JALRSrc(cu_JALRSrc)
    );

    // {RegWrite, ALUSrc, ALUControl, MemRead, MemWrite, ResultSrc, Branch, Jump, ImmSrc, JALRSrc}
    wire [15:0] cu_vec = {cu_RegWrite, cu_ALUSrc, cu_ALUControl, cu_MemRead,
                          cu_MemWrite, cu_ResultSrc, cu_Branch, cu_Jump,
                          cu_ImmSrc, cu_JALRSrc};

    always #5 clk = ~clk;   // 100 MHz

    // -------------------------------------------------------------------------
    // Global state
    // -------------------------------------------------------------------------
    integer errors       = 0;
    integer tests_run    = 0;
    integer seed         = 32'h1BADB002;

    reg [31:0] prog     [0:255];   // program under test
    reg [31:0] ref_regs [0:31];    // reference model results
    reg [31:0] ref_mem  [0:255];
    integer    ref_steps;

    localparam [31:0] NOP = 32'h00000013;

    // -------------------------------------------------------------------------
    // Instruction encoders
    // -------------------------------------------------------------------------
    function [31:0] enc_r(input [6:0] f7, input [4:0] rs2, input [4:0] rs1,
                          input [2:0] f3, input [4:0] rd);
        enc_r = {f7, rs2, rs1, f3, rd, 7'b0110011};
    endfunction

    function [31:0] enc_i(input [11:0] imm, input [4:0] rs1, input [2:0] f3,
                          input [4:0] rd, input [6:0] op);
        enc_i = {imm, rs1, f3, rd, op};
    endfunction

    function [31:0] enc_s(input [11:0] imm, input [4:0] rs2, input [4:0] rs1);
        enc_s = {imm[11:5], rs2, rs1, 3'b010, imm[4:0], 7'b0100011};
    endfunction

    function [31:0] enc_b(input [12:0] off, input [4:0] rs1, input [4:0] rs2,
                          input [2:0] f3);
        enc_b = {off[12], off[10:5], rs2, rs1, f3, off[4:1], off[11], 7'b1100011};
    endfunction

    function [31:0] enc_j(input [20:0] off, input [4:0] rd);
        enc_j = {off[20], off[10:1], off[11], off[19:12], rd, 7'b1101111};
    endfunction

    function [31:0] op_add (input [4:0] rd, input [4:0] rs1, input [4:0] rs2);
        op_add = enc_r(7'b0000000, rs2, rs1, 3'b000, rd);
    endfunction
    function [31:0] op_sub (input [4:0] rd, input [4:0] rs1, input [4:0] rs2);
        op_sub = enc_r(7'b0100000, rs2, rs1, 3'b000, rd);
    endfunction
    function [31:0] op_and (input [4:0] rd, input [4:0] rs1, input [4:0] rs2);
        op_and = enc_r(7'b0000000, rs2, rs1, 3'b111, rd);
    endfunction
    function [31:0] op_or  (input [4:0] rd, input [4:0] rs1, input [4:0] rs2);
        op_or  = enc_r(7'b0000000, rs2, rs1, 3'b110, rd);
    endfunction
    function [31:0] op_xor (input [4:0] rd, input [4:0] rs1, input [4:0] rs2);
        op_xor = enc_r(7'b0000000, rs2, rs1, 3'b100, rd);
    endfunction
    function [31:0] op_sll (input [4:0] rd, input [4:0] rs1, input [4:0] rs2);
        op_sll = enc_r(7'b0000000, rs2, rs1, 3'b001, rd);
    endfunction
    function [31:0] op_srl (input [4:0] rd, input [4:0] rs1, input [4:0] rs2);
        op_srl = enc_r(7'b0000000, rs2, rs1, 3'b101, rd);
    endfunction

    function [31:0] op_addi(input [4:0] rd, input [4:0] rs1, input integer imm);
        op_addi = enc_i(imm[11:0], rs1, 3'b000, rd, 7'b0010011);
    endfunction
    function [31:0] op_andi(input [4:0] rd, input [4:0] rs1, input integer imm);
        op_andi = enc_i(imm[11:0], rs1, 3'b111, rd, 7'b0010011);
    endfunction
    function [31:0] op_ori (input [4:0] rd, input [4:0] rs1, input integer imm);
        op_ori  = enc_i(imm[11:0], rs1, 3'b110, rd, 7'b0010011);
    endfunction
    function [31:0] op_xori(input [4:0] rd, input [4:0] rs1, input integer imm);
        op_xori = enc_i(imm[11:0], rs1, 3'b100, rd, 7'b0010011);
    endfunction

    function [31:0] op_lw  (input [4:0] rd, input [4:0] rs1, input integer imm);
        op_lw   = enc_i(imm[11:0], rs1, 3'b010, rd, 7'b0000011);
    endfunction
    function [31:0] op_sw  (input [4:0] rs2, input [4:0] rs1, input integer imm);
        op_sw   = enc_s(imm[11:0], rs2, rs1);
    endfunction
    function [31:0] op_beq (input [4:0] rs1, input [4:0] rs2, input integer off);
        op_beq  = enc_b(off[12:0], rs1, rs2, 3'b000);
    endfunction
    function [31:0] op_bne (input [4:0] rs1, input [4:0] rs2, input integer off);
        op_bne  = enc_b(off[12:0], rs1, rs2, 3'b001);
    endfunction
    function [31:0] op_jal (input [4:0] rd, input integer off);
        op_jal  = enc_j(off[20:0], rd);
    endfunction
    function [31:0] op_jalr(input [4:0] rd, input [4:0] rs1, input integer imm);
        op_jalr = enc_i(imm[11:0], rs1, 3'b000, rd, 7'b1100111);
    endfunction

    localparam [31:0] HALT = 32'h0000006F;   // JAL x0, 0  (infinite loop)

    // -------------------------------------------------------------------------
    // Random helper
    // -------------------------------------------------------------------------
    function integer rnd(input integer n);
        begin
            rnd = ({$random(seed)} % n);
        end
    endfunction

    // -------------------------------------------------------------------------
    // Reference model (instruction-set simulator, independent of the DUT)
    // -------------------------------------------------------------------------
    task run_ref;
        integer k;
        reg [31:0] pc, w, a, b, npc, wr, addr;
        reg [31:0] imm_i, imm_s, imm_b, imm_j;
        reg [6:0]  op, f7;
        reg [4:0]  rd, rs1, rs2;
        reg [2:0]  f3;
        reg        do_wr, done;
        begin
            for (k = 0; k < 32;  k = k + 1) ref_regs[k] = 32'b0;
            for (k = 0; k < 256; k = k + 1) ref_mem[k]  = 32'b0;
            pc = 32'b0; done = 1'b0; ref_steps = 0;

            while (!done && ref_steps < 50000) begin
                w   = prog[pc[9:2]];
                op  = w[6:0];   rd  = w[11:7];  f3 = w[14:12];
                rs1 = w[19:15]; rs2 = w[24:20]; f7 = w[31:25];
                a   = ref_regs[rs1];
                b   = ref_regs[rs2];
                imm_i = {{20{w[31]}}, w[31:20]};
                imm_s = {{20{w[31]}}, w[31:25], w[11:7]};
                imm_b = {{19{w[31]}}, w[31], w[7], w[30:25], w[11:8], 1'b0};
                imm_j = {{11{w[31]}}, w[31], w[19:12], w[20], w[30:21], 1'b0};
                npc = pc + 32'd4; do_wr = 1'b0; wr = 32'b0;

                case (op)
                    7'b0110011: begin
                        do_wr = 1'b1;
                        case ({f7, f3})
                            10'b0000000_000: wr = a + b;
                            10'b0100000_000: wr = a - b;
                            10'b0000000_111: wr = a & b;
                            10'b0000000_110: wr = a | b;
                            10'b0000000_100: wr = a ^ b;
                            10'b0000000_001: wr = a << b[4:0];
                            10'b0000000_101: wr = a >> b[4:0];
                            default:         do_wr = 1'b0;
                        endcase
                    end
                    7'b0010011: begin
                        do_wr = 1'b1;
                        case (f3)
                            3'b000:  wr = a + imm_i;
                            3'b111:  wr = a & imm_i;
                            3'b110:  wr = a | imm_i;
                            3'b100:  wr = a ^ imm_i;
                            default: do_wr = 1'b0;
                        endcase
                    end
                    7'b0000011: begin
                        if (f3 == 3'b010) begin
                            addr = a + imm_i;
                            wr = ref_mem[addr[9:2]];
                            do_wr = 1'b1;
                        end
                    end
                    7'b0100011: begin
                        if (f3 == 3'b010) begin
                            addr = a + imm_s;
                            ref_mem[addr[9:2]] = b;
                        end
                    end
                    7'b1100011: begin
                        if ((f3 == 3'b000 && a == b) || (f3 == 3'b001 && a != b))
                            npc = pc + imm_b;
                    end
                    7'b1101111: begin
                        do_wr = 1'b1; wr = pc + 32'd4; npc = pc + imm_j;
                        if (imm_j == 32'b0 && rd == 5'd0) done = 1'b1;
                    end
                    7'b1100111: begin
                        if (f3 == 3'b000) begin
                            do_wr = 1'b1; wr = pc + 32'd4;
                            npc = (a + imm_i) & 32'hFFFFFFFE;
                        end
                    end
                    default: ;
                endcase

                if (do_wr && rd != 5'd0) ref_regs[rd] = wr;
                pc = npc;
                ref_steps = ref_steps + 1;
            end

            if (!done) begin
                $display("TB ERROR: reference model did not reach HALT");
                errors = errors + 1;
            end
        end
    endtask

    // -------------------------------------------------------------------------
    // Always-on monitors and coverage
    // -------------------------------------------------------------------------
    integer t_stalls = 0;      // per-test counters
    integer t_redirects = 0;

    integer cov_stall = 0, cov_taken = 0, cov_not_taken = 0, cov_jal = 0, cov_jalr = 0;
    integer cov_fwdA_exmem = 0, cov_fwdA_memwb = 0, cov_fwdB_exmem = 0, cov_fwdB_memwb = 0;
    integer cov_wb_bypass = 0, cov_lw = 0, cov_sw = 0;

    reg [31:0] mon_pc_prev, mon_ifid_prev;
    reg        mon_stall_prev = 1'b0, mon_valid = 1'b0;

    always @(posedge clk) begin
        if (reset) begin
            mon_valid <= 1'b0;
        end else begin
            // PC and IF/ID must hold during a stall (unless a redirect happens)
            if (mon_valid && mon_stall_prev) begin
                if (dut.pc !== mon_pc_prev) begin
                    errors = errors + 1;
                    $display("[FAIL] PC changed during stall at %0t", $time);
                end
                if (dut.ifid_instruction !== mon_ifid_prev) begin
                    errors = errors + 1;
                    $display("[FAIL] IF/ID changed during stall at %0t", $time);
                end
            end
            mon_pc_prev    <= dut.pc;
            mon_ifid_prev  <= dut.ifid_instruction;
            mon_stall_prev <= (!dut.PCWrite && !dut.pc_redirect);
            mon_valid      <= 1'b1;

            // counters
            if (!dut.PCWrite)      begin t_stalls = t_stalls + 1; cov_stall = cov_stall + 1; end
            if (dut.pc_redirect)   t_redirects = t_redirects + 1;
            if (dut.branch_taken)  cov_taken = cov_taken + 1;
            if (dut.ex_Branch && !dut.branch_taken) cov_not_taken = cov_not_taken + 1;
            if (dut.ex_Jump && !dut.ex_JALRSrc) cov_jal  = cov_jal  + 1;
            if (dut.ex_Jump &&  dut.ex_JALRSrc) cov_jalr = cov_jalr + 1;
            if (dut.forwardA == 2'b10) cov_fwdA_exmem = cov_fwdA_exmem + 1;
            if (dut.forwardA == 2'b01) cov_fwdA_memwb = cov_fwdA_memwb + 1;
            if (dut.forwardB == 2'b10) cov_fwdB_exmem = cov_fwdB_exmem + 1;
            if (dut.forwardB == 2'b01) cov_fwdB_memwb = cov_fwdB_memwb + 1;
            if (dut.wb_RegWrite && dut.wb_rd != 5'd0 &&
                (dut.wb_rd == dut.id_rs1 || dut.wb_rd == dut.id_rs2))
                cov_wb_bypass = cov_wb_bypass + 1;
            if (dut.ex_MemRead)  cov_lw = cov_lw + 1;
            if (dut.ex_MemWrite) cov_sw = cov_sw + 1;
        end
    end

    // x0 must always be zero
    always @(negedge clk) begin
        if (dut.RF.registers[0] !== 32'b0) begin
            errors = errors + 1;
            $display("[FAIL] x0 is not zero at %0t", $time);
        end
    end

    // -------------------------------------------------------------------------
    // Helper tasks
    // -------------------------------------------------------------------------
    task clear_prog;
        integer k;
        begin
            for (k = 0; k < 256; k = k + 1) prog[k] = NOP;
        end
    endtask

    task clear_state;
        integer k;
        begin
            for (k = 0; k < 32;  k = k + 1) dut.RF.registers[k] = 32'b0;
            for (k = 0; k < 256; k = k + 1) dut.DMEM.memory[k]  = 32'b0;
        end
    endtask

    task check_reset_state(input [255:0] name);
        begin
            if (dut.pc !== 32'b0 ||
                dut.ex_RegWrite !== 1'b0 || dut.ex_MemWrite !== 1'b0 ||
                dut.ex_MemRead  !== 1'b0 || dut.ex_Branch   !== 1'b0 ||
                dut.ex_Jump     !== 1'b0 || dut.mem_RegWrite !== 1'b0 ||
                dut.mem_MemWrite !== 1'b0 || dut.wb_RegWrite !== 1'b0 ||
                dut.ifid_instruction !== NOP) begin
                errors = errors + 1;
                $display("[FAIL] %0s: pipeline not clean during reset", name);
            end
        end
    endtask

    // Hold reset, clear architectural state, optionally load prog[], release.
    task apply_reset(input load_prog, input [255:0] name);
        integer k;
        begin
            reset = 1'b1;
            @(negedge clk);
            clear_state;
            if (load_prog)
                for (k = 0; k < 256; k = k + 1) dut.IMEM.memory[k] = prog[k];
            repeat (2) @(negedge clk);
            check_reset_state(name);
            t_stalls = 0; t_redirects = 0;
            reset = 1'b0;
        end
    endtask

    task run_cycles(input integer n);
        begin
            repeat (n) @(posedge clk);
            @(negedge clk);
        end
    endtask

    task compare_state(input [255:0] name);
        integer k;
        begin
            for (k = 0; k < 32; k = k + 1)
                if (dut.RF.registers[k] !== ref_regs[k]) begin
                    errors = errors + 1;
                    $display("[FAIL] %0s: x%0d = 0x%08h, expected 0x%08h",
                             name, k, dut.RF.registers[k], ref_regs[k]);
                end
            for (k = 0; k < 256; k = k + 1)
                if (dut.DMEM.memory[k] !== ref_mem[k]) begin
                    errors = errors + 1;
                    $display("[FAIL] %0s: dmem[%0d] = 0x%08h, expected 0x%08h",
                             name, k, dut.DMEM.memory[k], ref_mem[k]);
                end
        end
    endtask

    // Debug port must match the real state
    task check_debug_port(input [255:0] name);
        integer k;
        begin
            for (k = 0; k < 32; k = k + 1) begin
                debug_reg_addr = k[4:0];
                #1;
                if (debug_reg_data !== dut.RF.registers[k]) begin
                    errors = errors + 1;
                    $display("[FAIL] %0s: debug_reg_data x%0d mismatch", name, k);
                end
            end
            if (debug_pc !== dut.pc) begin
                errors = errors + 1;
                $display("[FAIL] %0s: debug_pc mismatch", name);
            end
            if (debug_instruction !== dut.IMEM.memory[dut.pc[9:2]]) begin
                errors = errors + 1;
                $display("[FAIL] %0s: debug_instruction mismatch", name);
            end
        end
    endtask

    task expect_reg(input [255:0] name, input integer r, input [31:0] val);
        begin
            if (dut.RF.registers[r] !== val) begin
                errors = errors + 1;
                $display("[FAIL] %0s: x%0d = 0x%08h, expected 0x%08h",
                         name, r, dut.RF.registers[r], val);
            end
        end
    endtask

    task expect_mem(input [255:0] name, input integer idx, input [31:0] val);
        begin
            if (dut.DMEM.memory[idx] !== val) begin
                errors = errors + 1;
                $display("[FAIL] %0s: dmem[%0d] = 0x%08h, expected 0x%08h",
                         name, idx, dut.DMEM.memory[idx], val);
            end
        end
    endtask

    task expect_int(input [255:0] name, input integer got, input integer exp);
        begin
            if (got !== exp) begin
                errors = errors + 1;
                $display("[FAIL] %0s: got %0d, expected %0d", name, got, exp);
            end
        end
    endtask

    task dump_program;
        integer k;
        begin
            $display("  --- failing program ---");
            for (k = 0; k < 80; k = k + 1) begin
                $display("  [%0d] %08h", k, prog[k]);
                if (prog[k] == HALT) k = 1000;
            end
        end
    endtask

    // Run prog[] on the DUT and compare against the reference model
    task run_and_check(input [255:0] name);
        integer err_before;
        begin
            err_before = errors;
            run_ref;
            apply_reset(1'b1, name);
            run_cycles(ref_steps * 4 + 40);
            compare_state(name);
            check_debug_port(name);
            tests_run = tests_run + 1;
            if (errors != err_before) dump_program;
        end
    endtask

    // Verify one ALU operation + Zero flag
    task check_alu(input [31:0] A, input [31:0] B, input [3:0] control,
                   input [31:0] expected, input [8*20-1:0] name);
        begin
            test_A = A; test_B = B; test_ALUControl = control;
            #1;
            if (test_Result !== expected) begin
                errors = errors + 1;
                $display("[FAIL] ALU %0s: got 0x%08h, expected 0x%08h",
                         name, test_Result, expected);
            end
            if ((test_Result === 32'b0) && (test_Zero !== 1'b1)) begin
                errors = errors + 1; $display("[FAIL] ALU %0s: Zero should be 1", name);
            end
            if ((test_Result !== 32'b0) && (test_Zero !== 1'b0)) begin
                errors = errors + 1; $display("[FAIL] ALU %0s: Zero should be 0", name);
            end
            tests_run = tests_run + 1;
        end
    endtask

    task check_imm(input [255:0] name, input [31:0] instr, input [2:0] sel,
                   input [31:0] expected);
        begin
            imm_instr = instr; imm_sel = sel;
            #1;
            if (imm_out !== expected) begin
                errors = errors + 1;
                $display("[FAIL] IMM %0s: instr %08h got 0x%08h, expected 0x%08h",
                         name, instr, imm_out, expected);
            end
            tests_run = tests_run + 1;
        end
    endtask

    task check_word(input [255:0] name, input [31:0] got, input [31:0] exp);
        begin
            if (got !== exp) begin
                errors = errors + 1;
                $display("[FAIL] ENCODING %0s: got 0x%08h, spec says 0x%08h", name, got, exp);
            end
            tests_run = tests_run + 1;
        end
    endtask

    // Decode check against the spec's Section 8 table (with Section 13.3 A2 defaults)
    task check_ctrl(input [255:0] name, input [31:0] instr, input [15:0] exp);
        begin
            cu_instr = instr;
            #1;
            if (cu_vec !== exp) begin
                errors = errors + 1;
                $display("[FAIL] CTRL %0s: got %b, expected %b", name, cu_vec, exp);
            end
            tests_run = tests_run + 1;
        end
    endtask

    // Encodings outside the 17 operations: no state-changing control may be asserted (A7)
    task check_ctrl_inert(input [255:0] name, input [31:0] instr);
        begin
            cu_instr = instr;
            #1;
            if (cu_RegWrite !== 1'b0 || cu_MemRead !== 1'b0 || cu_MemWrite !== 1'b0 ||
                cu_Branch   !== 1'b0 || cu_Jump    !== 1'b0 || cu_JALRSrc  !== 1'b0) begin
                errors = errors + 1;
                $display("[FAIL] CTRL %0s: unrecognised encoding asserts a control", name);
            end
            tests_run = tests_run + 1;
        end
    endtask

    // -------------------------------------------------------------------------
    // Random program generator (forward-only control flow, always terminates)
    // -------------------------------------------------------------------------
    task gen_random;
        integer n, i, k, sk, sel, p, gap, base, j;
        integer imm, tgt;
        begin
            clear_prog;
            n = 25 + rnd(31);
            i = 0;
            while (i < n) begin
                k = rnd(100);
                if (k < 30) begin                                   // R-type
                    sel = rnd(7);
                    case (sel)
                        0: prog[i] = op_add(rnd(16), rnd(16), rnd(16));
                        1: prog[i] = op_sub(rnd(16), rnd(16), rnd(16));
                        2: prog[i] = op_and(rnd(16), rnd(16), rnd(16));
                        3: prog[i] = op_or (rnd(16), rnd(16), rnd(16));
                        4: prog[i] = op_xor(rnd(16), rnd(16), rnd(16));
                        5: prog[i] = op_sll(rnd(16), rnd(16), rnd(16));
                        default: prog[i] = op_srl(rnd(16), rnd(16), rnd(16));
                    endcase
                    i = i + 1;
                end else if (k < 50) begin                          // I-type
                    sel = rnd(4);
                    imm = rnd(17) - 8;
                    case (sel)
                        0: prog[i] = op_addi(rnd(16), rnd(16), imm);
                        1: prog[i] = op_andi(rnd(16), rnd(16), imm);
                        2: prog[i] = op_ori (rnd(16), rnd(16), imm);
                        default: prog[i] = op_xori(rnd(16), rnd(16), imm);
                    endcase
                    i = i + 1;
                end else if (k < 60) begin                          // SW
                    prog[i] = op_sw(rnd(16), 0, rnd(32) * 4);
                    i = i + 1;
                end else if (k < 72) begin                          // LW
                    prog[i] = op_lw(rnd(16), 0, rnd(32) * 4);
                    i = i + 1;
                end else if (k < 84 && (i + 6) < n) begin           // BEQ / BNE
                    sk = 1 + rnd(3);
                    if (rnd(2) == 0) prog[i] = op_beq(rnd(16), rnd(16), (sk + 1) * 4);
                    else             prog[i] = op_bne(rnd(16), rnd(16), (sk + 1) * 4);
                    i = i + 1;
                    for (j = 0; j < sk; j = j + 1) begin
                        prog[i] = op_addi(rnd(16), rnd(16), rnd(17) - 8);
                        i = i + 1;
                    end
                end else if (k < 90 && (i + 6) < n) begin           // JAL
                    sk = rnd(3);
                    prog[i] = op_jal(rnd(16), (sk + 1) * 4);
                    i = i + 1;
                    for (j = 0; j < sk; j = j + 1) begin
                        prog[i] = op_addi(1 + rnd(11), 0, 99);      // must be skipped
                        i = i + 1;
                    end
                end else if (k < 96 && (i + 8) < n) begin           // JALR
                    sk   = rnd(3);
                    gap  = (rnd(10) < 4) ? 1 : 0;
                    base = 1 + rnd(11);
                    imm  = (rnd(9) - 4) * 4 + ((rnd(3) == 0) ? 1 : 0);   // bit0 tested
                    p    = i + 1 + gap;
                    tgt  = (p + 1 + sk) * 4;
                    prog[i] = op_addi(base, 0, tgt - imm);
                    if (gap == 1) prog[i + 1] = op_addi(12 + rnd(4), rnd(16), 1);
                    prog[p] = op_jalr(rnd(16), base, imm);
                    for (j = 0; j < sk; j = j + 1)
                        prog[p + 1 + j] = op_addi(1 + rnd(11), 0, 99);  // skipped
                    i = p + 1 + sk;
                end else begin                                       // plain ADDI
                    prog[i] = op_addi(rnd(16), rnd(16), rnd(17) - 8);
                    i = i + 1;
                end
            end
            prog[i] = HALT;
        end
    endtask

    // -------------------------------------------------------------------------
    // Main test sequence
    // -------------------------------------------------------------------------
    integer t, k2, err_mark, ri, roff;

    initial begin
        $display("");
        $display("==========================================================");
        $display("   FULL REGRESSION TEST - RV32 5-stage pipelined processor");
        $display("==========================================================");

        // ---------------------------------------------------------------
        // PART 1 : direct ALU tests
        // ---------------------------------------------------------------
        #1;
        err_mark = errors;
        check_alu(32'd20, 32'd10, 4'b0000, 32'd30,        "ADD");
        check_alu(32'd20, 32'd10, 4'b0001, 32'd10,        "SUB");
        check_alu(32'h14, 32'h0A, 4'b0010, 32'h00,        "AND");
        check_alu(32'h14, 32'h0A, 4'b0011, 32'h1E,        "OR");
        check_alu(32'h14, 32'h0A, 4'b0100, 32'h1E,        "XOR");
        check_alu(32'd3,  32'd2,  4'b0101, 32'd12,        "SLL");
        check_alu(32'd32, 32'd2,  4'b0110, 32'd8,         "SRL");
        check_alu(-32'sd5, 32'd3, 4'b0000, -32'sd2,       "ADD negative");
        check_alu(-32'sd5, 32'd3, 4'b0001, -32'sd8,       "SUB negative");
        check_alu(32'd0,  32'd0,  4'b0000, 32'd0,         "ADD zero");
        check_alu(32'd7,  32'd7,  4'b0001, 32'd0,         "SUB equal (Zero)");
        check_alu(32'd1,  32'd31, 4'b0101, 32'h80000000,  "SLL by 31");
        check_alu(32'h80000000, 32'd31, 4'b0110, 32'd1,   "SRL by 31");
        check_alu(32'hFFFFFFFF, 32'd4, 4'b0110, 32'h0FFFFFFF, "SRL logical");
        check_alu(32'h1, 32'h20, 4'b0101, 32'h1,          "SLL amount uses [4:0]");
        check_alu(32'hFFFFFFFF, 32'h1, 4'b0000, 32'h0,    "ADD overflow wrap");
        check_alu(32'hF0F0F0F0, 32'h0FF00FF0, 4'b0010, 32'h00F000F0, "AND pattern");
        check_alu(32'hF0F0F0F0, 32'h0FF00FF0, 4'b0011, 32'hFFF0FFF0, "OR pattern");
        check_alu(32'hF0F0F0F0, 32'h0FF00FF0, 4'b0100, 32'hFF00FF00, "XOR pattern");
        // immediate generator: I / S / B / J formats, full range incl. negatives
        check_imm("B max +",  enc_b(13'd4094,  5'd1, 5'd2, 3'b000), 3'b010, 32'd4094);
        check_imm("B min -",  enc_b(-13'sd4096, 5'd1, 5'd2, 3'b000), 3'b010, -32'sd4096);
        check_imm("B bit11",  enc_b(13'd2048,  5'd1, 5'd2, 3'b000), 3'b010, 32'd2048);
        check_imm("J max +",  enc_j(21'd1048574, 5'd1), 3'b011, 32'd1048574);
        check_imm("J min -",  enc_j(-21'sd1048576, 5'd1), 3'b011, -32'sd1048576);
        for (ri = 0; ri < 300; ri = ri + 1) begin
            roff = rnd(4096) * 2 - 4096;
            check_imm("B random", enc_b(roff[12:0], rnd(32), rnd(32), 3'b000), 3'b010, roff);
            roff = rnd(1048576) * 2 - 1048576;
            check_imm("J random", enc_j(roff[20:0], rnd(32)), 3'b011, roff);
            roff = rnd(4096) - 2048;
            check_imm("I random", enc_i(roff[11:0], rnd(32), 3'b000, rnd(32), 7'b0010011), 3'b000, roff);
            check_imm("S random", enc_s(roff[11:0], rnd(32), rnd(32)), 3'b001, roff);
        end
        // spec Section 4.7 encoding examples (also validates this testbench's encoders)
        check_word("ADD  x3,x1,x2", op_add(3, 1, 2),    32'h002081B3);
        check_word("SUB  x3,x1,x2", op_sub(3, 1, 2),    32'h402081B3);
        check_word("ADDI x1,x0,5",  op_addi(1, 0, 5),   32'h00500093);
        check_word("LW   x5,8(x2)", op_lw(5, 2, 8),     32'h00812283);
        check_word("SW   x5,8(x2)", op_sw(5, 2, 8),     32'h00512423);
        check_word("BEQ  x1,x2,+8", op_beq(1, 2, 8),    32'h00208463);
        check_word("JAL  x1,+8",    op_jal(1, 8),       32'h008000EF);
        check_word("JALR x0,0(x1)", op_jalr(0, 1, 0),   32'h00008067);

        // spec Section 8 control table - all 17 operations
        //                                        RW  AS  ALUCtl  MR  MW  RS   Br  Jp  ImmSrc JALRSrc
        check_ctrl("ADD",  op_add (3,1,2), {1'b1,1'b0,4'b0000,1'b0,1'b0,2'b00,1'b0,1'b0,3'b000,1'b0});
        check_ctrl("SUB",  op_sub (3,1,2), {1'b1,1'b0,4'b0001,1'b0,1'b0,2'b00,1'b0,1'b0,3'b000,1'b0});
        check_ctrl("AND",  op_and (3,1,2), {1'b1,1'b0,4'b0010,1'b0,1'b0,2'b00,1'b0,1'b0,3'b000,1'b0});
        check_ctrl("OR",   op_or  (3,1,2), {1'b1,1'b0,4'b0011,1'b0,1'b0,2'b00,1'b0,1'b0,3'b000,1'b0});
        check_ctrl("XOR",  op_xor (3,1,2), {1'b1,1'b0,4'b0100,1'b0,1'b0,2'b00,1'b0,1'b0,3'b000,1'b0});
        check_ctrl("SLL",  op_sll (3,1,2), {1'b1,1'b0,4'b0101,1'b0,1'b0,2'b00,1'b0,1'b0,3'b000,1'b0});
        check_ctrl("SRL",  op_srl (3,1,2), {1'b1,1'b0,4'b0110,1'b0,1'b0,2'b00,1'b0,1'b0,3'b000,1'b0});
        check_ctrl("ADDI", op_addi(3,1,5), {1'b1,1'b1,4'b0000,1'b0,1'b0,2'b00,1'b0,1'b0,3'b000,1'b0});
        check_ctrl("ANDI", op_andi(3,1,5), {1'b1,1'b1,4'b0010,1'b0,1'b0,2'b00,1'b0,1'b0,3'b000,1'b0});
        check_ctrl("ORI",  op_ori (3,1,5), {1'b1,1'b1,4'b0011,1'b0,1'b0,2'b00,1'b0,1'b0,3'b000,1'b0});
        check_ctrl("XORI", op_xori(3,1,5), {1'b1,1'b1,4'b0100,1'b0,1'b0,2'b00,1'b0,1'b0,3'b000,1'b0});
        check_ctrl("LW",   op_lw  (3,1,8), {1'b1,1'b1,4'b0000,1'b1,1'b0,2'b01,1'b0,1'b0,3'b000,1'b0});
        check_ctrl("SW",   op_sw  (3,1,8), {1'b0,1'b1,4'b0000,1'b0,1'b1,2'b00,1'b0,1'b0,3'b001,1'b0});
        check_ctrl("BEQ",  op_beq (1,2,8), {1'b0,1'b0,4'b0001,1'b0,1'b0,2'b00,1'b1,1'b0,3'b010,1'b0});
        check_ctrl("BNE",  op_bne (1,2,8), {1'b0,1'b0,4'b0001,1'b0,1'b0,2'b00,1'b1,1'b0,3'b010,1'b0});
        check_ctrl("JAL",  op_jal (1,8),   {1'b1,1'b0,4'b0000,1'b0,1'b0,2'b10,1'b0,1'b1,3'b011,1'b0});
        check_ctrl("JALR", op_jalr(1,2,0), {1'b1,1'b0,4'b0000,1'b0,1'b0,2'b10,1'b0,1'b1,3'b000,1'b1});

        // spec Section 13.1 excluded operations + other unrecognised encodings (A7)
        check_ctrl_inert("SLT",   enc_r(7'b0000000, 5'd2, 5'd1, 3'b010, 5'd3));
        check_ctrl_inert("SLTU",  enc_r(7'b0000000, 5'd2, 5'd1, 3'b011, 5'd3));
        check_ctrl_inert("SRA",   enc_r(7'b0100000, 5'd2, 5'd1, 3'b101, 5'd3));
        check_ctrl_inert("MUL",   enc_r(7'b0000001, 5'd2, 5'd1, 3'b000, 5'd3));
        check_ctrl_inert("SLLI",  enc_i(12'd1, 5'd1, 3'b001, 5'd3, 7'b0010011));
        check_ctrl_inert("SRLI",  enc_i(12'd1, 5'd1, 3'b101, 5'd3, 7'b0010011));
        check_ctrl_inert("SLTI",  enc_i(12'd1, 5'd1, 3'b010, 5'd3, 7'b0010011));
        check_ctrl_inert("LB",    enc_i(12'd0, 5'd0, 3'b000, 5'd3, 7'b0000011));
        check_ctrl_inert("LH",    enc_i(12'd0, 5'd0, 3'b001, 5'd3, 7'b0000011));
        check_ctrl_inert("LBU",   enc_i(12'd0, 5'd0, 3'b100, 5'd3, 7'b0000011));
        check_ctrl_inert("SB",    {7'd0, 5'd1, 5'd0, 3'b000, 5'd0, 7'b0100011});
        check_ctrl_inert("SH",    {7'd0, 5'd1, 5'd0, 3'b001, 5'd0, 7'b0100011});
        check_ctrl_inert("BLT",   enc_b(13'd8, 5'd1, 5'd2, 3'b100));
        check_ctrl_inert("BGE",   enc_b(13'd8, 5'd1, 5'd2, 3'b101));
        check_ctrl_inert("BLTU",  enc_b(13'd8, 5'd1, 5'd2, 3'b110));
        check_ctrl_inert("BGEU",  enc_b(13'd8, 5'd1, 5'd2, 3'b111));
        check_ctrl_inert("JALR f3!=0", enc_i(12'd0, 5'd1, 3'b001, 5'd3, 7'b1100111));
        check_ctrl_inert("LUI",   {20'd1, 5'd3, 7'b0110111});
        check_ctrl_inert("AUIPC", {20'd1, 5'd3, 7'b0010111});
        check_ctrl_inert("FENCE", 32'h0000000F);
        check_ctrl_inert("ECALL", 32'h00000073);
        check_ctrl_inert("all-zero word", 32'h00000000);

        if (errors == err_mark) $display("PASS : PART 1 - ALU, immediates, encodings, control table");
        else                    $display("FAIL : PART 1 - ALU, immediates, encodings, control table");

        // ---------------------------------------------------------------
        // PART 2 : built-in program in Instruction_Memory (+ HALT)
        // ---------------------------------------------------------------
        err_mark = errors;
        for (k2 = 0; k2 < 256; k2 = k2 + 1) prog[k2] = dut.IMEM.memory[k2];
        run_ref;
        apply_reset(1'b0, "builtin");
        run_cycles(ref_steps * 4 + 40);

        expect_reg("builtin", 1,  32'd236);  expect_reg("builtin", 2,  32'd20);
        expect_reg("builtin", 3,  32'd10);   expect_reg("builtin", 4,  32'd10);
        expect_reg("builtin", 5,  32'd0);    expect_reg("builtin", 6,  32'd0);
        expect_reg("builtin", 7,  32'd100);  expect_reg("builtin", 8,  32'd136);
        expect_reg("builtin", 9,  32'd116);  expect_reg("builtin", 10, 32'd0);
        expect_reg("builtin", 11, 32'd1);    expect_reg("builtin", 12, 32'd2);
        expect_reg("builtin", 13, 32'd3);    expect_reg("builtin", 14, 32'd4);
        expect_reg("builtin", 15, 32'd5);    expect_reg("builtin", 16, 32'd6);
        expect_reg("builtin", 17, 32'd10);   expect_reg("builtin", 18, 32'd20);
        expect_reg("builtin", 19, 32'd5);    expect_reg("builtin", 20, 32'd6);
        expect_reg("builtin", 21, 32'd7);    expect_reg("builtin", 22, 32'd7);
        expect_reg("builtin", 23, 32'd9);    expect_reg("builtin", 24, 32'd10);
        expect_reg("builtin", 25, 32'd15);   expect_reg("builtin", 26, 32'd2);
        expect_reg("builtin", 27, 32'd12);   expect_reg("builtin", 28, 32'd10);
        expect_reg("builtin", 29, 32'd7);    expect_reg("builtin", 30, 32'd64);
        expect_reg("builtin", 31, 32'd256);
        expect_mem("builtin", 5, 32'd10);
        expect_mem("builtin", 6, 32'd10);
        compare_state("builtin vs model");
        check_debug_port("builtin");
        if (dut.pc[31:2] < 65 || dut.pc[31:2] > 69) begin
            errors = errors + 1;
            $display("[FAIL] builtin: PC not parked in HALT loop (pc=%0d)", dut.pc);
        end
        if (t_stalls == 0) begin
            errors = errors + 1;
            $display("[FAIL] builtin: no load-use stall seen");
        end
        tests_run = tests_run + 1;
        if (errors == err_mark) $display("PASS : PART 2 - built-in program");
        else                    $display("FAIL : PART 2 - built-in program");

        // ---------------------------------------------------------------
        // PART 3 : directed tests
        // ---------------------------------------------------------------
        err_mark = errors;

        // D1: EX/MEM + MEM/WB forwarding chain
        clear_prog;
        prog[0] = op_addi(1, 0, 5);
        prog[1] = op_add(2, 1, 1);
        prog[2] = op_add(3, 2, 1);
        prog[3] = op_add(4, 3, 2);
        prog[4] = op_sub(5, 4, 1);
        prog[5] = HALT;
        run_and_check("D1 forwarding chain");
        expect_reg("D1", 2, 10); expect_reg("D1", 3, 15);
        expect_reg("D1", 4, 25); expect_reg("D1", 5, 20);
        expect_int("D1 stalls", t_stalls, 0);

        // D2: newest write wins (priority EX/MEM over MEM/WB)
        clear_prog;
        prog[0] = op_addi(1, 0, 1);
        prog[1] = op_addi(1, 0, 2);
        prog[2] = op_add(2, 1, 1);
        prog[3] = HALT;
        run_and_check("D2 forwarding priority");
        expect_reg("D2", 2, 4);

        // D3: write-back to decode bypass (3 instruction gap)
        clear_prog;
        prog[0] = op_addi(1, 0, 7);
        prog[1] = NOP; prog[2] = NOP;
        prog[3] = op_add(2, 1, 1);
        prog[4] = HALT;
        run_and_check("D3 WB bypass");
        expect_reg("D3", 2, 14);

        // D4: load-use hazard -> exactly one stall
        clear_prog;
        prog[0] = op_addi(1, 0, 42);
        prog[1] = op_sw(1, 0, 8);
        prog[2] = op_lw(2, 0, 8);
        prog[3] = op_add(3, 2, 2);
        prog[4] = HALT;
        run_and_check("D4 load-use");
        expect_reg("D4", 3, 84);
        expect_int("D4 stalls", t_stalls, 1);

        // D5: load followed by independent instruction -> no stall
        clear_prog;
        prog[0] = op_addi(1, 0, 42);
        prog[1] = op_sw(1, 0, 8);
        prog[2] = op_lw(2, 0, 8);
        prog[3] = op_add(3, 1, 1);
        prog[4] = op_add(4, 2, 1);
        prog[5] = HALT;
        run_and_check("D5 load no-hazard");
        expect_reg("D5", 3, 84); expect_reg("D5", 4, 84);
        expect_int("D5 stalls", t_stalls, 0);

        // D6: load -> store data
        clear_prog;
        prog[0] = op_addi(1, 0, 42);
        prog[1] = op_sw(1, 0, 8);
        prog[2] = op_lw(2, 0, 8);
        prog[3] = op_sw(2, 0, 12);
        prog[4] = HALT;
        run_and_check("D6 load->store");
        expect_mem("D6", 3, 42);

        // D7: load -> branch operand
        clear_prog;
        prog[0] = op_addi(1, 0, 9);
        prog[1] = op_sw(1, 0, 4);
        prog[2] = op_lw(2, 0, 4);
        prog[3] = op_beq(2, 1, 8);
        prog[4] = op_addi(5, 0, 99);   // skipped
        prog[5] = op_addi(6, 0, 1);
        prog[6] = HALT;
        run_and_check("D7 load->branch");
        expect_reg("D7", 5, 0); expect_reg("D7", 6, 1);

        // D8: x0 is hardwired zero
        clear_prog;
        prog[0] = op_addi(0, 0, 5);
        prog[1] = op_add(1, 0, 0);
        prog[2] = op_addi(2, 0, 7);
        prog[3] = op_sw(2, 0, 16);
        prog[4] = op_lw(0, 0, 16);
        prog[5] = op_add(3, 0, 2);
        prog[6] = op_add(4, 0, 0);
        prog[7] = HALT;
        run_and_check("D8 x0");
        expect_reg("D8", 0, 0); expect_reg("D8", 1, 0);
        expect_reg("D8", 3, 7); expect_reg("D8", 4, 0);

        // D9: backward branch loop (BNE with negative offset)
        clear_prog;
        prog[0] = op_addi(1, 0, 5);
        prog[1] = op_addi(2, 0, 0);
        prog[2] = op_addi(2, 2, 3);        // loop:
        prog[3] = op_addi(1, 1, -1);
        prog[4] = op_bne(1, 0, -8);        // back to prog[2]
        prog[5] = HALT;
        run_and_check("D9 backward loop");
        expect_reg("D9", 1, 0); expect_reg("D9", 2, 15);

        // D10: JAL / JALR, flush of wrong-path instructions, bit0 cleared
        clear_prog;
        prog[0] = op_jal(1, 12);           // -> prog[3], link = 4
        prog[1] = op_addi(5, 0, 99);       // skipped
        prog[2] = op_addi(5, 0, 98);       // skipped
        prog[3] = op_addi(2, 0, 29);       // 29 -> target 28 = prog[7]
        prog[4] = op_jalr(3, 2, 0);        // link = 20
        prog[5] = op_addi(6, 0, 97);       // skipped
        prog[6] = op_addi(6, 0, 96);       // skipped
        prog[7] = op_jal(8, 4);            // JALR target; link x8 = 32 only if bit0 was cleared
        prog[8] = op_addi(7, 0, 1);
        prog[9] = HALT;
        run_and_check("D10 JAL/JALR");
        expect_reg("D10", 1, 4);  expect_reg("D10", 3, 20);
        expect_reg("D10", 5, 0);  expect_reg("D10", 6, 0);
        expect_reg("D10", 7, 1);  expect_reg("D10", 8, 32);

        // D11: shifts and logical right shift of negative numbers
        clear_prog;
        prog[0] = op_addi(1, 0, -1);
        prog[1] = op_addi(2, 0, 31);
        prog[2] = op_srl(3, 1, 2);
        prog[3] = op_sll(4, 1, 2);
        prog[4] = op_addi(5, 0, 1);
        prog[5] = op_sll(6, 5, 2);
        prog[6] = HALT;
        run_and_check("D11 shifts");
        expect_reg("D11", 3, 32'h00000001);
        expect_reg("D11", 4, 32'h80000000);
        expect_reg("D11", 6, 32'h80000000);

        // D12: signed immediates, SUB negative, XORI -1
        clear_prog;
        prog[0] = op_addi(1, 0, -5);
        prog[1] = op_addi(2, 0, 3);
        prog[2] = op_sub(3, 2, 1);
        prog[3] = op_sub(4, 1, 2);
        prog[4] = op_xori(5, 1, -1);
        prog[5] = op_ori(6, 0, -2048);
        prog[6] = op_andi(7, 1, 2047);
        prog[7] = HALT;
        run_and_check("D12 immediates");
        expect_reg("D12", 3, 8);
        expect_reg("D12", 4, 32'hFFFFFFF8);
        expect_reg("D12", 5, 4);
        expect_reg("D12", 6, 32'hFFFFF800);

        // D13: branch on freshly forwarded operands (EX/MEM and MEM/WB)
        clear_prog;
        prog[0] = op_addi(1, 0, 3);
        prog[1] = op_addi(2, 0, 3);
        prog[2] = op_beq(1, 2, 8);
        prog[3] = op_addi(4, 0, 99);       // skipped
        prog[4] = op_addi(5, 0, 1);
        prog[5] = op_bne(1, 2, 8);         // not taken
        prog[6] = op_addi(6, 0, 2);
        prog[7] = HALT;
        run_and_check("D13 branch forwarding");
        expect_reg("D13", 4, 0); expect_reg("D13", 5, 1); expect_reg("D13", 6, 2);

        // D14: store then immediately load same address
        clear_prog;
        prog[0] = op_addi(1, 0, 77);
        prog[1] = op_sw(1, 0, 20);
        prog[2] = op_lw(2, 0, 20);
        prog[3] = op_lw(3, 0, 20);
        prog[4] = op_add(4, 3, 2);
        prog[5] = HALT;
        run_and_check("D14 store->load");
        expect_reg("D14", 2, 77); expect_reg("D14", 4, 154);

        // D15: back-to-back loads and stalls
        clear_prog;
        prog[0] = op_addi(1, 0, 11);
        prog[1] = op_sw(1, 0, 0);
        prog[2] = op_lw(2, 0, 0);
        prog[3] = op_lw(3, 0, 0);
        prog[4] = op_add(4, 2, 3);
        prog[5] = op_lw(5, 0, 0);
        prog[6] = op_add(6, 5, 5);
        prog[7] = op_add(7, 6, 5);
        prog[8] = HALT;
        run_and_check("D15 back-to-back loads");
        expect_reg("D15", 4, 22); expect_reg("D15", 6, 22); expect_reg("D15", 7, 33);
        expect_int("D15 stalls", t_stalls, 2);

        // D16: JALR using a just-produced base register
        clear_prog;
        prog[0] = op_addi(31, 0, 32);
        prog[1] = op_jalr(1, 31, 0);       // -> prog[8], link = 8
        prog[2] = op_addi(2, 0, 99);       // skipped
        prog[8] = op_addi(3, 0, 5);
        prog[9] = HALT;
        run_and_check("D16 JALR fresh base");
        expect_reg("D16", 1, 8); expect_reg("D16", 2, 0); expect_reg("D16", 3, 5);

        // D17: load-use on the rs2 operand (R-type, branch, store-address base)
        clear_prog;
        prog[0] = op_addi(1, 0, 6);
        prog[1] = op_sw(1, 0, 24);
        prog[2] = op_addi(9, 0, 10);
        prog[3] = op_lw(2, 0, 24);
        prog[4] = op_add(3, 9, 2);         // rs2 = loaded register
        prog[5] = op_lw(4, 0, 24);
        prog[6] = op_beq(9, 4, 8);         // rs2 = loaded register, not taken
        prog[7] = op_addi(5, 0, 1);
        prog[8] = op_lw(6, 0, 24);
        prog[9] = op_sub(7, 9, 6);
        prog[10] = HALT;
        run_and_check("D17 load-use rs2");
        expect_reg("D17", 3, 16); expect_reg("D17", 5, 1); expect_reg("D17", 7, 4);
        expect_int("D17 stalls", t_stalls, 3);

        // D18: BEQ taken backward + BEQ taken forward (spec 12.1: forward and backward offsets)
        clear_prog;
        prog[0] = op_addi(7, 0, 4);
        prog[1] = op_addi(1, 1, 1);        // loop:
        prog[2] = op_sub(3, 1, 7);
        prog[3] = op_beq(3, 0, 8);         // exit loop (forward, taken when x1 == 4)
        prog[4] = op_beq(0, 0, -12);       // always taken, backward to prog[1]
        prog[5] = op_addi(5, 0, 1);
        prog[6] = HALT;
        run_and_check("D18 backward BEQ");
        expect_reg("D18", 1, 4); expect_reg("D18", 5, 1);

        // D19: boundary values, shift amount uses rs2[4:0], negative load/store offsets
        clear_prog;
        prog[0]  = op_addi(1, 0, 2047);
        prog[1]  = op_addi(2, 0, -2048);
        prog[2]  = op_add (3, 1, 1);       // 4094
        prog[3]  = op_add (4, 2, 2);       // -4096
        prog[4]  = op_addi(6, 0, -1);
        prog[5]  = op_and (7, 6, 1);
        prog[6]  = op_or  (8, 6, 2);
        prog[7]  = op_xor (9, 6, 1);
        prog[8]  = op_addi(10, 0, 35);     // 0x23 -> shift by 3
        prog[9]  = op_addi(11, 0, 1);
        prog[10] = op_sll (12, 11, 10);    // 8
        prog[11] = op_srl (14, 6, 10);     // 0x1FFFFFFF
        prog[12] = op_srl (15, 6, 0);      // shift by 0 -> 0xFFFFFFFF
        prog[13] = op_sll (16, 6, 0);
        prog[14] = op_srl (18, 6, 11);     // 0x7FFFFFFF
        prog[15] = op_addi(20, 18, 1);     // 0x80000000 (wrap)
        prog[16] = op_sub (21, 20, 11);    // 0x7FFFFFFF
        prog[17] = op_sub (22, 0, 11);     // -1
        prog[18] = op_addi(23, 0, 16);
        prog[19] = op_sw  (4, 23, -8);     // address 8
        prog[20] = op_lw  (24, 23, -8);
        prog[21] = HALT;
        run_and_check("D19 boundaries");
        expect_reg("D19", 3, 4094);
        expect_reg("D19", 4, 32'hFFFFF000);
        expect_reg("D19", 12, 8);
        expect_reg("D19", 14, 32'h1FFFFFFF);
        expect_reg("D19", 15, 32'hFFFFFFFF);
        expect_reg("D19", 20, 32'h80000000);
        expect_reg("D19", 21, 32'h7FFFFFFF);
        expect_reg("D19", 22, 32'hFFFFFFFF);
        expect_reg("D19", 24, 32'hFFFFF000);
        expect_mem("D19", 2, 32'hFFFFF000);

        // D20: excluded / unrecognised encodings must have no architectural effect
        clear_prog;
        prog[0]  = op_addi(1, 0, 5);
        prog[1]  = op_addi(2, 0, 3);
        prog[2]  = enc_r(7'b0000000, 5'd2, 5'd1, 3'b010, 5'd3);      // SLT
        prog[3]  = enc_r(7'b0100000, 5'd2, 5'd1, 3'b101, 5'd4);      // SRA
        prog[4]  = enc_i(12'd1, 5'd1, 3'b001, 5'd5, 7'b0010011);     // SLLI
        prog[5]  = enc_i(12'd1, 5'd1, 3'b101, 5'd6, 7'b0010011);     // SRLI
        prog[6]  = {20'd1, 5'd7, 7'b0110111};                        // LUI
        prog[7]  = {20'd1, 5'd8, 7'b0010111};                        // AUIPC
        prog[8]  = enc_i(12'd0, 5'd0, 3'b000, 5'd9, 7'b0000011);     // LB
        prog[9]  = {7'd0, 5'd1, 5'd0, 3'b000, 5'd0, 7'b0100011};    // SB
        prog[10] = enc_b(13'd8, 5'd1, 5'd2, 3'b100);                 // BLT (must not branch)
        prog[11] = op_addi(12, 0, 7);                                // must execute
        prog[12] = enc_i(12'd0, 5'd1, 3'b001, 5'd10, 7'b1100111);   // JALR funct3 != 0
        prog[13] = enc_r(7'b0000001, 5'd2, 5'd1, 3'b000, 5'd11);    // MUL encoding
        prog[14] = op_addi(13, 0, 9);
        prog[15] = HALT;
        run_and_check("D20 excluded ops");
        expect_reg("D20", 3, 0); expect_reg("D20", 4, 0); expect_reg("D20", 5, 0);
        expect_reg("D20", 6, 0); expect_reg("D20", 7, 0); expect_reg("D20", 8, 0);
        expect_reg("D20", 9, 0); expect_reg("D20", 10, 0); expect_reg("D20", 11, 0);
        expect_reg("D20", 12, 7); expect_reg("D20", 13, 9);
        expect_mem("D20", 0, 0);

        if (errors == err_mark) $display("PASS : PART 3 - directed tests");
        else                    $display("FAIL : PART 3 - directed tests");

        // ---------------------------------------------------------------
        // PART 4 : random regression vs reference model
        // ---------------------------------------------------------------
        err_mark = errors;
        for (t = 0; t < N_RANDOM; t = t + 1) begin
            gen_random;
            run_and_check("random");
            if (errors != err_mark && errors > err_mark + 40) t = N_RANDOM;  // stop flood
        end
        if (errors == err_mark) $display("PASS : PART 4 - %0d random programs", N_RANDOM);
        else                    $display("FAIL : PART 4 - random programs");

        // ---------------------------------------------------------------
        // PART 5 : reset behaviour
        // ---------------------------------------------------------------
        err_mark = errors;
        gen_random;
        run_ref;
        apply_reset(1'b1, "mid-run reset prep");
        run_cycles(37);                      // part-way through the program
        apply_reset(1'b0, "mid-run reset");  // reset in the middle of execution
        run_cycles(ref_steps * 4 + 40);
        compare_state("after mid-run reset");
        tests_run = tests_run + 1;

        // second mid-run reset exactly during a stall-heavy program
        clear_prog;
        prog[0] = op_addi(1, 0, 3);
        prog[1] = op_sw(1, 0, 0);
        prog[2] = op_lw(2, 0, 0);
        prog[3] = op_add(3, 2, 2);
        prog[4] = HALT;
        run_ref;
        apply_reset(1'b1, "reset prep 2");
        run_cycles(4);
        apply_reset(1'b0, "reset during stall");
        run_cycles(ref_steps * 4 + 40);
        compare_state("after reset during stall");
        tests_run = tests_run + 1;

        if (errors == err_mark) $display("PASS : PART 5 - reset behaviour");
        else                    $display("FAIL : PART 5 - reset behaviour");

        // ---------------------------------------------------------------
        // Coverage report (a zero bucket means the regression is too weak)
        // ---------------------------------------------------------------
        $display("");
        $display("---------------- FUNCTIONAL COVERAGE ----------------");
        $display("load-use stalls          : %0d", cov_stall);
        $display("branches taken           : %0d", cov_taken);
        $display("branches not taken       : %0d", cov_not_taken);
        $display("JAL executed             : %0d", cov_jal);
        $display("JALR executed            : %0d", cov_jalr);
        $display("forward A from EX/MEM    : %0d", cov_fwdA_exmem);
        $display("forward A from MEM/WB    : %0d", cov_fwdA_memwb);
        $display("forward B from EX/MEM    : %0d", cov_fwdB_exmem);
        $display("forward B from MEM/WB    : %0d", cov_fwdB_memwb);
        $display("WB->ID bypass cases      : %0d", cov_wb_bypass);
        $display("loads / stores in EX     : %0d / %0d", cov_lw, cov_sw);
        if (cov_stall == 0 || cov_taken == 0 || cov_not_taken == 0 ||
            cov_jal == 0 || cov_jalr == 0 || cov_fwdA_exmem == 0 ||
            cov_fwdA_memwb == 0 || cov_fwdB_exmem == 0 || cov_fwdB_memwb == 0 ||
            cov_wb_bypass == 0 || cov_lw == 0 || cov_sw == 0) begin
            errors = errors + 1;
            $display("[FAIL] coverage hole - some scenario was never exercised");
        end

        // ---------------------------------------------------------------
        // Final verdict
        // ---------------------------------------------------------------
        $display("");
        $display("==========================================================");
        $display("   Test cases run : %0d", tests_run);
        $display("   Errors         : %0d", errors);
        if (errors == 0) $display("   RESULT         : ALL TESTS PASSED");
        else             $display("   RESULT         : REGRESSION FAILED");
        $display("==========================================================");
        $finish;
    end

    // Safety watchdog
    initial begin
        #500_000_000;
        $display("[FAIL] watchdog timeout");
        $finish;
    end

endmodule
