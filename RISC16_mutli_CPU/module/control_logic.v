module control_logic (
    // Timing Generator
    input T0, T1, T2,

    // PSW Flags
    input Z_flag, C_flag,

    // Data Transfer Instructions
    input is_lhi, is_lli, is_mov,

    // Memory Instructions
    input is_ldr_imm, is_ldr_reg,
    input is_str_imm, is_str_reg,

    // Arithmetic Instructions
    input is_add, is_adc, is_sub, is_sbb,
    input is_addi, is_subi, is_cmp,

    // Branch Instructions
    input is_beq, is_bne, is_bcs, is_bcc, is_bal,

    // Jump Instructions
    input is_jmp, is_jal_imm, is_jal_reg, is_jr,

    // Special Instructions
    input is_outr, is_hlt,

    // Write Enable Signals
    output ir_we, pc_we, rf_we, psw_we,
    output wdr_we, mem_we, outr_we, halt_we,

    // Multiplexer Select Signals
    output rf_ra_sel,
    output alu_b_sel,
    output [1:0] alu_op,
    output [2:0] wb_sel,
    output mem_addr_sel,
    output [1:0] pc_sel
);

    // Signal Declaration
    wire is_ldr, is_str, is_jal, is_branch;
    wire is_arith, branch_taken;

    // Instruction Groups
    assign is_ldr = is_ldr_imm | is_ldr_reg;
    assign is_str = is_str_imm | is_str_reg;
    assign is_jal = is_jal_imm | is_jal_reg;

    assign is_branch = is_beq | is_bne | is_bcs |
                       is_bcc | is_bal;

    assign is_arith = is_add | is_adc | is_sub |
                      is_sbb | is_addi | is_subi;

    // Branch Condition
    assign branch_taken = (is_beq &  Z_flag) |
                          (is_bne & ~Z_flag) |
                          (is_bcs &  C_flag) |
                          (is_bcc & ~C_flag) |
                           is_bal;

    // =====================================================
    // Write Enable Control Signals
    // =====================================================

    // Instruction Register
    assign ir_we = T0;

    // Program Counter
    assign pc_we = T0 |
                   (T1 & (branch_taken |
                          is_jmp | is_jal | is_jr));

    // Register File
    assign rf_we = T1 & (is_arith |
                         is_lhi | is_lli | is_mov |
                         is_ldr | is_jal);

    // Program Status Word
    assign psw_we = T1 & (is_arith | is_cmp);

    // Write Data Register
    assign wdr_we = T1 & is_str;

    // Memory
    assign mem_we = T2 & is_str;

    // Output Register
    assign outr_we = T1 & is_outr;

    // Done Register
    assign halt_we = T1 & is_hlt;

    // =====================================================
    // Multiplexer Select Control Signals
    // =====================================================

    // RF Read Address MUX
    // 0: Rm, 1: Rd
    assign rf_ra_sel = T1 & (is_lhi | is_str | is_jr);

    // ALU Operand B MUX
    // 0: Rn, 1: ZeroExtend(imm5)
    assign alu_b_sel = (T1 & (is_addi |
                              is_subi |
                              is_ldr_imm)) |
                       (T2 & is_str_imm);

    // ALU Operation
    // 00: ADD
    // 01: ADC
    // 10: SUB
    // 11: SBB
    assign alu_op[1] = T1 & (is_sub | is_sbb |
                             is_subi | is_cmp);

    assign alu_op[0] = T1 & (is_adc | is_sbb);

    // Write-back MUX
    // 000: ALU Result
    // 001: RF Read Port A
    // 010: LLI Data
    // 011: LHI Data
    // 100: Memory Output
    // 101: Program Counter
    assign wb_sel = (T1 & is_mov) ? 3'b001 :
                    (T1 & is_lli) ? 3'b010 :
                    (T1 & is_lhi) ? 3'b011 :
                    (T1 & is_ldr) ? 3'b100 :
                    (T1 & is_jal) ? 3'b101 :
                                    3'b000;

    // Memory Address MUX
    // 0: PC, 1: ALU Result
    assign mem_addr_sel = (T1 & is_ldr) |
                          (T2 & is_str);

    // Program Counter MUX
    // 00: PC + 1
    // 01: PC + SignExtend(disp8)
    // 10: Jump Address
    // 11: RF Read Port A
    assign pc_sel = (T1 & (is_branch | is_jal_imm)) ? 2'b01 :
                    (T1 & is_jmp)                  ? 2'b10 :
                    (T1 & (is_jal_reg | is_jr))    ? 2'b11 :
                                                    2'b00;

endmodule