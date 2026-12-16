`timescale 1ns/1ps

module tb_datapath;

    parameter PERIOD = 50;
    localparam SETTLE = PERIOD/4;
    localparam READ_SETTLE = PERIOD/8;

    reg clk, reset_n;
    reg test_normal, ext_we;
    reg [15:0] ext_addr, ext_data;
    wire [15:0] mem_out;

    reg ir_we, pc_we, rf_we, psw_we;
    reg wdr_we, mem_we, outr_we, halt_we;
    reg rf_ra_sel, alu_b_sel, mem_addr_sel;
    reg [1:0] alu_op, pc_sel;
    reg [2:0] wb_sel;

    wire [15:0] pc, ir, OutR;
    wire N_flag, Z_flag, V_flag, C_flag, done;
    wire [15:0] rf_a_data, rf_b_data, alu_result;

    integer tests, errors;
    integer instr_tests, instr_errors, errors_before;
    reg [8*48-1:0] instr_name;
    reg [15:0] instr_addr;
    parameter VERBOSE = 0; // 1: also show every successful sub-check
    reg [15:0] program_image [0:255];

    // Datapath MUX encodings
    localparam WB_ALU = 3'd0, WB_MOV = 3'd1,
               WB_LLI = 3'd2, WB_LHI = 3'd3,
               WB_MEM = 3'd4, WB_PC  = 3'd5;
    localparam PC_INC = 2'd0, PC_REL = 2'd1,
               PC_JMP = 2'd2, PC_REG = 2'd3;
    localparam ALU_ADD = 2'b00, ALU_ADC = 2'b01,
               ALU_SUB = 2'b10, ALU_SBB = 2'b11;

    datapath DUT (
        .clk(clk), .reset_n(reset_n),
        .test_normal(test_normal), .ext_we(ext_we),
        .ext_addr(ext_addr), .ext_data(ext_data), .mem_out(mem_out),
        .ir_we(ir_we), .pc_we(pc_we), .rf_we(rf_we), .psw_we(psw_we),
        .wdr_we(wdr_we), .mem_we(mem_we), .outr_we(outr_we), .halt_we(halt_we),
        .rf_ra_sel(rf_ra_sel), .alu_b_sel(alu_b_sel), .alu_op(alu_op),
        .wb_sel(wb_sel), .mem_addr_sel(mem_addr_sel), .pc_sel(pc_sel),
        .pc(pc), .ir(ir), .N_flag(N_flag), .Z_flag(Z_flag),
        .V_flag(V_flag), .C_flag(C_flag), .OutR(OutR), .done(done),
        .rf_a_data(rf_a_data), .rf_b_data(rf_b_data), .alu_result(alu_result)
    );

    initial clk = 1'b0;
    always #(PERIOD/2) clk = ~clk;

    // Instruction encoding helpers (RISC16 ISA)
    function [15:0] enc_rr;
        input [4:0] opcode;
        input [2:0] rd, rm, rn;
        input [1:0] func;
        begin enc_rr = {opcode, rd, rm, rn, func}; end
    endfunction

    function [15:0] enc_i5;
        input [4:0] opcode;
        input [2:0] rd, rm;
        input [4:0] imm5;
        begin enc_i5 = {opcode, rd, rm, imm5}; end
    endfunction

    function [15:0] enc_i8;
        input [4:0] opcode;
        input [2:0] rd;
        input [7:0] imm8;
        begin enc_i8 = {opcode, rd, imm8}; end
    endfunction

    function [15:0] enc_branch;
        input [3:0] cond;
        input [7:0] disp8;
        begin enc_branch = {4'b1100, cond, disp8}; end
    endfunction

    // All inactive control signals and default MUX selections
    task clear_controls;
        begin
            ir_we = 0; pc_we = 0; rf_we = 0; psw_we = 0;
            wdr_we = 0; mem_we = 0; outr_we = 0; halt_we = 0;
            rf_ra_sel = 0; alu_b_sel = 0; mem_addr_sel = 0;
            alu_op = ALU_ADD; wb_sel = WB_ALU; pc_sel = PC_INC;
        end
    endtask

    // Apply controls at falling edge; sample after rising edge.
    task begin_cycle;
        begin
            @(negedge clk);
            clear_controls;
        end
    endtask

    task end_cycle;
        begin
            @(posedge clk);
            #(SETTLE);
        end
    endtask

    // Case inequality catches unexpected X/Z as failures.
    task check16;
        input [8*48-1:0] label;
        input [15:0] actual, expected;
        begin
            tests = tests + 1;
            if (actual !== expected) begin
                errors = errors + 1;
                $display("[FAIL] %0s  exp=%04h got=%04h time=%0t",
                         label, expected, actual, $time);
            end else if (VERBOSE) begin
                $display("[PASS] %0s  value=%04h", label, actual);
            end
        end
    endtask

    task check_flags;
        input [3:0] expected;
        begin
            check16("PSW (NZVC)", {12'b0,N_flag,Z_flag,V_flag,C_flag},
                    {12'b0,expected});
        end
    endtask

    // External memory write: test_normal=1 (CPU disabled).
    task write_mem;
        input [15:0] addr, data;
        begin
            begin_cycle;
            test_normal = 1'b1;
            ext_we = 1'b1;
            ext_addr = addr;
            ext_data = data;
            program_image[addr[7:0]] = data;
            end_cycle;
        end
    endtask

    task check_mem;
        input [15:0] addr, expected;
        begin
            begin_cycle;
            test_normal = 1'b1;
            ext_we = 1'b0;
            ext_addr = addr;
            end_cycle;
            check16("Memory readback", mem_out, expected);
        end
    endtask

    // T0: IR <- Mem[PC], PC <- PC+1
    task fetch;
        input [15:0] addr;
        begin
            begin_cycle;
            if (VERBOSE) $display("\n--- FETCH @ %0d ---", addr);
            check16("PC before fetch", pc, addr);
            mem_addr_sel = 1'b0;
            pc_sel = PC_INC;
            ir_we = 1'b1;
            pc_we = 1'b1;
            end_cycle;
            check16("IR", ir, program_image[addr[7:0]]);
            check16("PC after fetch", pc, addr + 16'd1);
        end
    endtask

    // Group all fetch/execute checks under a single instruction result.
    task start_instruction;
        input [8*48-1:0] name;
        input [15:0] addr;
        begin
            instr_name = name;
            instr_addr = addr;
            errors_before = errors;
            fetch(addr);
        end
    endtask

    task finish_instruction;
        begin
            instr_tests = instr_tests + 1;
            if (errors == errors_before)
                $display("[PASS] %0s  PC=%0d", instr_name, instr_addr);
            else begin
                instr_errors = instr_errors + 1;
                $display("[FAIL] %0s  PC=%0d (%0d failed checks)",
                         instr_name, instr_addr, errors-errors_before);
            end
        end
    endtask

    // Read Rd through the public RF read port after writeback.
    // No additional rising edge is needed for asynchronous read.
    task check_rd;
        input [15:0] expected;
        begin
            rf_ra_sel = 1'b1;
            #(READ_SETTLE);
            check16("Rd writeback/readback", rf_a_data, expected);
        end
    endtask

    // T1: register writeback (ALU, LLI, LHI, MOV, LDR).
    task exec_wb;
        input [2:0] wb;
        input ra_sel, b_sel;
        input [1:0] op;
        input update_psw;
        input [15:0] expected;
        begin
            begin_cycle;
            rf_ra_sel = ra_sel;
            alu_b_sel = b_sel;
            alu_op = op;
            wb_sel = wb;
            mem_addr_sel = (wb == WB_MEM);
            rf_we = 1'b1;
            psw_we = update_psw;
            end_cycle;
            check_rd(expected);
        end
    endtask

    // T1: CMP updates PSW only; Rd field is reserved in ISA.
    task exec_cmp;
        input [15:0] old_rd;
        begin
            begin_cycle;
            alu_op = ALU_SUB;
            psw_we = 1'b1;
            end_cycle;
            // The test uses a nonzero reserved Rd to detect stray writes.
            check_rd(old_rd);
        end
    endtask

    // T1: WDR <- Rd. T2: Mem[Rm + offset] <- WDR.
    task exec_store;
        input immediate_offset;
        input [15:0] expected_addr, expected_data;
        begin
            begin_cycle;
            rf_ra_sel = 1'b1;
            wdr_we = 1'b1;
            end_cycle;

            begin_cycle;
            rf_ra_sel = 1'b0;
            alu_b_sel = immediate_offset;
            alu_op = ALU_ADD;
            mem_addr_sel = 1'b1;
            mem_we = 1'b1;
            // Check effective address before the write edge.
            #(SETTLE);
            check16("STR effective address", alu_result, expected_addr);
            end_cycle;
            check16("STR memory data", mem_out, expected_data);
        end
    endtask

    // T1: Branch/JMP/JAL/JR. taken is supplied by this TB,
    // not decoded by the DUT; branch condition logic belongs to Controller.
    task exec_pc;
        input [1:0] sel;
        input taken, ra_sel, link;
        input [15:0] expected_pc, expected_link;
        begin
            begin_cycle;
            pc_sel = sel;
            pc_we = taken;
            rf_ra_sel = ra_sel;
            wb_sel = WB_PC;
            rf_we = link;
            end_cycle;
            check16("PC after branch/jump", pc, expected_pc);
            if (link)
                check_rd(expected_link);
        end
    endtask

    task exec_outr;
        input [15:0] expected;
        begin
            begin_cycle;
            rf_ra_sel = 1'b0;
            outr_we = 1'b1;
            end_cycle;
            check16("OutR", OutR, expected);
        end
    endtask

    // Test sequence
    initial begin
        tests = 0; errors = 0;
        instr_tests = 0; instr_errors = 0; errors_before = 0;
        reset_n = 1'b0;
        test_normal = 1'b1;
        ext_we = 1'b0; ext_addr = 0; ext_data = 0;
        clear_controls;

        // Leave time for FPGA startup/GSR before memory preload.
        #1 reset_n = 1'b1;
        #1 reset_n = 1'b0;
        repeat (10) @(negedge clk);

        // Program and initial data share one 256x16 memory.
        write_mem(16'h00, enc_i8(5'b00010,3'd0,8'h40)); // LLI R0,#40h
        write_mem(16'h01, enc_i8(5'b00010,3'd1,8'h47)); // LLI R1,#47h
        write_mem(16'h02, enc_i8(5'b00001,3'd1,8'hEC)); // LHI R1,#ECh
        write_mem(16'h03, enc_i8(5'b00010,3'd2,8'h89)); // LLI R2,#89h
        write_mem(16'h04, enc_i8(5'b00001,3'd2,8'hEC)); // LHI R2,#ECh
        write_mem(16'h05, enc_rr(5'b00000,3'd3,3'd1,3'd2,2'b10)); // SUB
        write_mem(16'h06, enc_rr(5'b00000,3'd3,3'd2,3'd1,2'b11)); // SBB
        write_mem(16'h07, enc_rr(5'b00000,3'd3,3'd1,3'd2,2'b00)); // ADD
        write_mem(16'h08, enc_rr(5'b00000,3'd3,3'd1,3'd2,2'b01)); // ADC
        write_mem(16'h09, enc_i8(5'b00010,3'd4,8'h02)); // LLI R4,#2
        write_mem(16'h0A, enc_i5(5'b00111,3'd4,3'd4,5'd3)); // ADDI
        write_mem(16'h0B, enc_i5(5'b01000,3'd4,3'd4,5'd5)); // SUBI
        write_mem(16'h0C, enc_branch(4'b0000,8'h01)); // BEQ taken
        write_mem(16'h0D, 16'hE001); // skipped HLT
        write_mem(16'h0E, enc_branch(4'b0010,8'h01)); // BCS taken
        write_mem(16'h0F, 16'hE001); // skipped HLT
        write_mem(16'h10, enc_branch(4'b0011,8'h01)); // BCC not taken
        write_mem(16'h11, enc_branch(4'b0001,8'h01)); // BNE not taken
        write_mem(16'h12, enc_rr(5'b00110,3'd3,3'd1,3'd2,2'b01)); // CMP
        write_mem(16'h13, enc_branch(4'b0011,8'h01)); // BCC taken
        write_mem(16'h14, 16'hE001); // skipped HLT
        write_mem(16'h15, enc_i8(5'b00010,3'd4,8'h02)); // LLI R4,#2
        write_mem(16'h16, enc_i5(5'b00101,3'd1,3'd0,5'd1)); // STR imm
        write_mem(16'h17, enc_rr(5'b00110,3'd2,3'd0,3'd4,2'b00)); // STR reg
        write_mem(16'h18, enc_i5(5'b00011,3'd5,3'd0,5'd1)); // LDR imm
        write_mem(16'h19, enc_rr(5'b00100,3'd6,3'd0,3'd4,2'b00)); // LDR reg
        write_mem(16'h1A, enc_rr(5'b01011,3'd7,3'd5,3'd0,2'b00)); // MOV
        write_mem(16'h1B, enc_rr(5'b11100,3'd0,3'd7,3'd0,2'b00)); // OutR
        write_mem(16'h1C, enc_branch(4'b0000,8'h01)); // BEQ not taken
        write_mem(16'h1D, enc_branch(4'b0001,8'h01)); // BNE taken
        write_mem(16'h1E, 16'hE001); // skipped HLT
        write_mem(16'h1F, enc_branch(4'b0010,8'h01)); // BCS not taken
        write_mem(16'h20, enc_branch(4'b1110,8'h01)); // BAL
        write_mem(16'h21, 16'hE001); // skipped HLT
        write_mem(16'h22, enc_i8(5'b10001,3'd7,8'h02)); // JAL R7,+2
        write_mem(16'h23, {5'b10000,11'h028}); // JMP 28h
        write_mem(16'h24, 16'hE001); // skipped HLT
        write_mem(16'h25, enc_rr(5'b11100,3'd0,3'd7,3'd0,2'b00)); // OutR R7
        write_mem(16'h26, enc_rr(5'b10011,3'd7,3'd0,3'd0,2'b00)); // JR R7
        write_mem(16'h27, 16'hE001); // skipped HLT
        write_mem(16'h28, enc_i8(5'b00010,3'd4,8'h2E)); // LLI R4,#2Eh
        write_mem(16'h29, enc_rr(5'b10010,3'd7,3'd4,3'd0,2'b00)); // JAL R7,R4
        write_mem(16'h2A, 16'hE001); // HLT
        write_mem(16'h2B, 16'hE001); // skipped HLT
        write_mem(16'h2C, enc_rr(5'b11100,3'd0,3'd7,3'd0,2'b00)); // OutR R7
        write_mem(16'h2D, enc_rr(5'b10011,3'd7,3'd0,3'd0,2'b00)); // JR R7
        write_mem(16'h2E, enc_branch(4'b1110,8'hFD)); // BAL -3 -> 2Ch
        write_mem(16'h41, 16'h0000);
        write_mem(16'h42, 16'h0000);
        write_mem(16'h80, 16'hA55A); // sentinel for HALT memory protection

        check_mem(16'h00, 16'h1040);
        check_mem(16'h41, 16'h0000);
        check16("PC while loading", pc, 16'h0000);

        // Enable CPU only after external writes are complete.
        begin_cycle;
        ext_we = 0;
        test_normal = 0;
        reset_n = 1;
        end_cycle;
        check16("Reset PC", pc, 16'h0000);
        check16("Reset IR", ir, 16'h0000);
        check16("Reset OutR", OutR, 16'h0000);
        check16("Reset done", {15'b0,done}, 16'h0000);
        check_flags(4'b0000);

        // exec_wb(wb, ra_sel, b_sel, alu_op, psw_we, expected_Rd)
        start_instruction("LLI R0,#40h", 16'h00);
        exec_wb(WB_LLI,0,0,ALU_ADD,0,16'h0040);
        check_flags(4'b0000);
        finish_instruction();

        start_instruction("LLI R1,#47h", 16'h01);
        exec_wb(WB_LLI,0,0,ALU_ADD,0,16'h0047);
        check_flags(4'b0000);
        finish_instruction();

        start_instruction("LHI R1,#ECh", 16'h02);
        exec_wb(WB_LHI,1,0,ALU_ADD,0,16'hEC47);
        check_flags(4'b0000);
        finish_instruction();

        start_instruction("LLI R2,#89h", 16'h03);
        exec_wb(WB_LLI,0,0,ALU_ADD,0,16'h0089);
        check_flags(4'b0000);
        finish_instruction();

        start_instruction("LHI R2,#ECh", 16'h04);
        exec_wb(WB_LHI,1,0,ALU_ADD,0,16'hEC89);
        check_flags(4'b0000);
        finish_instruction();

        start_instruction("SUB R3,R1,R2", 16'h05);
        exec_wb(WB_ALU,0,0,ALU_SUB,1,16'hFFBE);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("SBB R3,R2,R1", 16'h06);
        exec_wb(WB_ALU,0,0,ALU_SBB,1,16'h0041);
        check_flags(4'b0001);
        finish_instruction();

        start_instruction("ADD R3,R1,R2", 16'h07);
        exec_wb(WB_ALU,0,0,ALU_ADD,1,16'hD8D0);
        check_flags(4'b1001);
        finish_instruction();

        start_instruction("ADC R3,R1,R2", 16'h08);
        exec_wb(WB_ALU,0,0,ALU_ADC,1,16'hD8D1);
        check_flags(4'b1001);
        finish_instruction();

        start_instruction("LLI R4,#2", 16'h09);
        exec_wb(WB_LLI,0,0,ALU_ADD,0,16'h0002);
        check_flags(4'b1001);
        finish_instruction();

        start_instruction("ADDI R4,R4,#3", 16'h0A);
        exec_wb(WB_ALU,0,1,ALU_ADD,1,16'h0005);
        check_flags(4'b0000);
        finish_instruction();

        start_instruction("SUBI R4,R4,#5", 16'h0B);
        exec_wb(WB_ALU,0,1,ALU_SUB,1,16'h0000);
        check_flags(4'b0101);
        finish_instruction();

        // exec_pc(sel, taken, ra_sel, link, expected_PC, expected_link)
        start_instruction("BEQ (taken)", 16'h0C);
        exec_pc(PC_REL,1,0,0,16'h000E,16'h0000);
        check_flags(4'b0101);
        finish_instruction();

        start_instruction("BCS (taken)", 16'h0E);
        exec_pc(PC_REL,1,0,0,16'h0010,16'h0000);
        check_flags(4'b0101);
        finish_instruction();

        start_instruction("BCC (not taken)", 16'h10);
        exec_pc(PC_REL,0,0,0,16'h0011,16'h0000);
        check_flags(4'b0101);
        finish_instruction();

        start_instruction("BNE (not taken)", 16'h11);
        exec_pc(PC_REL,0,0,0,16'h0012,16'h0000);
        check_flags(4'b0101);
        finish_instruction();

        start_instruction("CMP R1,R2", 16'h12);
        exec_cmp(16'hD8D1);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("BCC (taken)", 16'h13);
        exec_pc(PC_REL,1,0,0,16'h0015,16'h0000);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("LLI R4,#2", 16'h15);
        exec_wb(WB_LLI,0,0,ALU_ADD,0,16'h0002);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("STR R1,[R0,#1]", 16'h16);
        exec_store(1,16'h0041,16'hEC47);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("STR R2,[R0,R4]", 16'h17);
        exec_store(0,16'h0042,16'hEC89);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("LDR R5,[R0,#1]", 16'h18);
        exec_wb(WB_MEM,0,1,ALU_ADD,0,16'hEC47);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("LDR R6,[R0,R4]", 16'h19);
        exec_wb(WB_MEM,0,0,ALU_ADD,0,16'hEC89);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("MOV R7,R5", 16'h1A);
        exec_wb(WB_MOV,0,0,ALU_ADD,0,16'hEC47);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("OutR R7", 16'h1B);
        exec_outr(16'hEC47);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("BEQ (not taken)", 16'h1C);
        exec_pc(PC_REL,0,0,0,16'h001D,16'h0000);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("BNE (taken)", 16'h1D);
        exec_pc(PC_REL,1,0,0,16'h001F,16'h0000);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("BCS (not taken)", 16'h1F);
        exec_pc(PC_REL,0,0,0,16'h0020,16'h0000);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("BAL (+1)", 16'h20);
        exec_pc(PC_REL,1,0,0,16'h0022,16'h0000);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("JAL R7,+2", 16'h22);
        exec_pc(PC_REL,1,0,1,16'h0025,16'h0023);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("OutR R7", 16'h25);
        exec_outr(16'h0023);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("JR R7", 16'h26);
        exec_pc(PC_REG,1,1,0,16'h0023,16'h0000);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("JMP 28h", 16'h23);
        exec_pc(PC_JMP,1,0,0,16'h0028,16'h0000);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("LLI R4,#2Eh", 16'h28);
        exec_wb(WB_LLI,0,0,ALU_ADD,0,16'h002E);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("JAL R7,R4", 16'h29);
        exec_pc(PC_REG,1,0,1,16'h002E,16'h002A);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("BAL (-3)", 16'h2E);
        exec_pc(PC_REL,1,0,0,16'h002C,16'h0000);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("OutR R7", 16'h2C);
        exec_outr(16'h002A);
        check_flags(4'b1000);
        finish_instruction();

        start_instruction("JR R7", 16'h2D);
        exec_pc(PC_REG,1,1,0,16'h002A,16'h0000);
        check_flags(4'b1000);
        finish_instruction();

        // HLT and CPU enable protection
        start_instruction("HLT", 16'h2A);
        begin_cycle;
        halt_we = 1;
        end_cycle;
        check16("HLT done", {15'b0,done}, 16'h0001);
        check16("HLT PC", pc, 16'h002B);
        check_flags(4'b1000);
        finish_instruction();

        // Deliberately assert all CPU write enables after HLT.
        // CPU must not write registers or memory while done is high.
        begin_cycle;
        ir_we = 1; pc_we = 1; rf_we = 1; psw_we = 1;
        wdr_we = 1; mem_we = 1; outr_we = 1; halt_we = 1;
        rf_ra_sel = 1; wb_sel = WB_LLI; mem_addr_sel = 1;
        end_cycle;
        check16("HALT holds PC", pc, 16'h002B);
        check16("HALT holds IR", ir, 16'hE001);
        check16("HALT holds OutR", OutR, 16'h002A);
        check16("HALT holds RF R0", rf_a_data, 16'h0040);
        check16("HALT holds done", {15'b0,done}, 16'h0001);
        check_flags(4'b1000);

        // Inspect memory through the external interface after halt.
        check_mem(16'h41, 16'hEC47);
        check_mem(16'h42, 16'hEC89);
        check_mem(16'h80, 16'hA55A);
        check16("External access holds PC", pc, 16'h002B);

        // Reset must clear architectural control registers, not RF/RAM.
        begin_cycle;
        reset_n = 0;
        #(SETTLE);
        check16("Reset after HLT: PC", pc, 16'h0000);
        check16("Reset after HLT: IR", ir, 16'h0000);
        check16("Reset after HLT: OutR", OutR, 16'h0000);
        check16("Reset after HLT: done", {15'b0,done}, 16'h0000);
        check_flags(4'b0000);

        $display("\n========================================");
        $display("Instructions : %0d", instr_tests);
        $display("Instr PASS   : %0d", instr_tests-instr_errors);
        $display("Instr FAIL   : %0d", instr_errors);
        $display("Total checks : %0d", tests);
        $display("Passed       : %0d", tests-errors);
        $display("Failed       : %0d", errors);
        if (errors == 0) $display("DATAPATH TEST PASS");
        else             $display("DATAPATH TEST FAIL");
        $display("========================================\n");
        $finish;
    end

    // Watchdog in case the simulation hangs.
    initial begin
        #(PERIOD * 1000);
        $display("[FAIL] Simulation timeout");
        $finish;
    end

endmodule
