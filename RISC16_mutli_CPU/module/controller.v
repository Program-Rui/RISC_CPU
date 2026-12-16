// RISC16 Controller
// Structural integration of Instruction Decoder, Timing Generator,
// and Control Logic (Verilog-2001).

module controller (
    input         clk,
    input         reset_n,
    input         run_en,

    // Datapath Feedback
    input  [15:0] ir,
    input         Z_flag,
    input         C_flag,

    // Write Enable Signals
    output        ir_we,
    output        pc_we,
    output        rf_we,
    output        psw_we,
    output        wdr_we,
    output        mem_we,
    output        outr_we,
    output        halt_we,

    // Multiplexer Select Signals
    output        rf_ra_sel,
    output        alu_b_sel,
    output [1:0]  alu_op,
    output [2:0]  wb_sel,
    output        mem_addr_sel,
    output [1:0]  pc_sel
);

    // Timing Signals
    wire T0, T1, T2;

    // Decoded Instruction Signals
    wire is_lhi, is_lli, is_mov;
    wire is_ldr_imm, is_ldr_reg;
    wire is_str_imm, is_str_reg;
    wire is_add, is_adc, is_sub, is_sbb;
    wire is_addi, is_subi, is_cmp;
    wire is_beq, is_bne, is_bcs, is_bcc, is_bal;
    wire is_jmp, is_jal_imm, is_jal_reg, is_jr;
    wire is_outr, is_hlt;

    // Instruction Group Signals
    wire is_ldr, is_str, is_branch, is_jal;

    // Instruction Decoder
    Instr_decoder u_Instr_decoder (
        .ir          (ir),
        .is_lhi      (is_lhi),
        .is_lli      (is_lli),
        .is_mov      (is_mov),
        .is_ldr_imm  (is_ldr_imm),
        .is_ldr_reg  (is_ldr_reg),
        .is_str_imm  (is_str_imm),
        .is_str_reg  (is_str_reg),
        .is_add      (is_add),
        .is_adc      (is_adc),
        .is_sub      (is_sub),
        .is_sbb      (is_sbb),
        .is_addi     (is_addi),
        .is_subi     (is_subi),
        .is_cmp      (is_cmp),
        .is_beq      (is_beq),
        .is_bne      (is_bne),
        .is_bcs      (is_bcs),
        .is_bcc      (is_bcc),
        .is_bal      (is_bal),
        .is_jmp      (is_jmp),
        .is_jal_imm  (is_jal_imm),
        .is_jal_reg  (is_jal_reg),
        .is_jr       (is_jr),
        .is_outr     (is_outr),
        .is_hlt      (is_hlt),
        .is_ldr      (is_ldr),
        .is_str      (is_str),
        .is_branch   (is_branch),
        .is_jal      (is_jal)
    );

    // Timing Generator (done is maintained in the datapath)
    tg u_tg (
        .clk         (clk),
        .reset_n     (reset_n),
        .run_en      (run_en),
        .is_str      (is_str),
        .is_hlt      (is_hlt),
        .T0          (T0),
        .T1          (T1),
        .T2          (T2)
    );

    // Control Logic
    control_logic u_control_logic (
        .T0          (T0),
        .T1          (T1),
        .T2          (T2),
        .Z_flag      (Z_flag),
        .C_flag      (C_flag),
        .is_lhi      (is_lhi),
        .is_lli      (is_lli),
        .is_mov      (is_mov),
        .is_ldr_imm  (is_ldr_imm),
        .is_ldr_reg  (is_ldr_reg),
        .is_str_imm  (is_str_imm),
        .is_str_reg  (is_str_reg),
        .is_add      (is_add),
        .is_adc      (is_adc),
        .is_sub      (is_sub),
        .is_sbb      (is_sbb),
        .is_addi     (is_addi),
        .is_subi     (is_subi),
        .is_cmp      (is_cmp),
        .is_beq      (is_beq),
        .is_bne      (is_bne),
        .is_bcs      (is_bcs),
        .is_bcc      (is_bcc),
        .is_bal      (is_bal),
        .is_jmp      (is_jmp),
        .is_jal_imm  (is_jal_imm),
        .is_jal_reg  (is_jal_reg),
        .is_jr       (is_jr),
        .is_outr     (is_outr),
        .is_hlt      (is_hlt),
        .ir_we       (ir_we),
        .pc_we       (pc_we),
        .rf_we       (rf_we),
        .psw_we      (psw_we),
        .wdr_we      (wdr_we),
        .mem_we      (mem_we),
        .outr_we     (outr_we),
        .halt_we     (halt_we),
        .rf_ra_sel   (rf_ra_sel),
        .alu_b_sel   (alu_b_sel),
        .alu_op      (alu_op),
        .wb_sel      (wb_sel),
        .mem_addr_sel(mem_addr_sel),
        .pc_sel      (pc_sel)
    );

endmodule
