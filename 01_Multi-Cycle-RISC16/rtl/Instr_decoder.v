module Instr_decoder (
    input  [15:0] ir,

    // Data Transfer Instructions
    output is_lhi,
    output is_lli,
    output is_mov,

    // Memory Instructions
    output is_ldr_imm,
    output is_ldr_reg,
    output is_str_imm,
    output is_str_reg,

    // Arithmetic Instructions
    output is_add,
    output is_adc,
    output is_sub,
    output is_sbb,
    output is_addi,
    output is_subi,
    output is_cmp,

    // Branch Instructions
    output is_beq,
    output is_bne,
    output is_bcs,
    output is_bcc,
    output is_bal,

    // Jump Instructions
    output is_jmp,
    output is_jal_imm,
    output is_jal_reg,
    output is_jr,

    // Special Instructions
    output is_outr,
    output is_hlt,

    // Instruction Groups
    output is_ldr,
    output is_str,
    output is_branch,
    output is_jal
);

    // Signal Declaration
    wire [4:0] opcode;
    wire [1:0] func;
    wire [3:0] cond;

    assign opcode = ir[15:11];
    assign func   = ir[1:0];
    assign cond   = ir[11:8];

    // Data Transfer Instructions
    assign is_lhi = (opcode == 5'b00001);
    assign is_lli = (opcode == 5'b00010);
    assign is_mov = (opcode == 5'b01011);

    // Memory Instructions
    assign is_ldr_imm = (opcode == 5'b00011);

    assign is_ldr_reg = (opcode == 5'b00100) &&
                        (func   == 2'b00);

    assign is_str_imm = (opcode == 5'b00101);

    assign is_str_reg = (opcode == 5'b00110) &&
                        (func   == 2'b00);

    // Arithmetic Instructions
    assign is_add = (opcode == 5'b00000) &&
                    (func   == 2'b00);

    assign is_adc = (opcode == 5'b00000) &&
                    (func   == 2'b01);

    assign is_sub = (opcode == 5'b00000) &&
                    (func   == 2'b10);

    assign is_sbb = (opcode == 5'b00000) &&
                    (func   == 2'b11);

    assign is_cmp = (opcode == 5'b00110) &&
                    (func   == 2'b01);

    assign is_addi = (opcode == 5'b00111);
    assign is_subi = (opcode == 5'b01000);

    // Branch Instructions
    assign is_beq = (ir[15:12] == 4'b1100) &&
                    (cond      == 4'b0000);

    assign is_bne = (ir[15:12] == 4'b1100) &&
                    (cond      == 4'b0001);

    assign is_bcs = (ir[15:12] == 4'b1100) &&
                    (cond      == 4'b0010);

    assign is_bcc = (ir[15:12] == 4'b1100) &&
                    (cond      == 4'b0011);

    assign is_bal = (ir[15:12] == 4'b1100) &&
                    (cond      == 4'b1110);

    // Jump Instructions
    assign is_jmp     = (opcode == 5'b10000);
    assign is_jal_imm = (opcode == 5'b10001);
    assign is_jal_reg = (opcode == 5'b10010);
    assign is_jr      = (opcode == 5'b10011);

    // Special Instructions
    assign is_outr = (opcode == 5'b11100) &&
                     (func   == 2'b00);

    assign is_hlt  = (opcode == 5'b11100) &&
                     (func   == 2'b01);

    // Instruction Groups
    assign is_ldr = is_ldr_imm | is_ldr_reg;
    assign is_str = is_str_imm | is_str_reg;

    assign is_branch = is_beq | is_bne |
                       is_bcs | is_bcc |
                       is_bal;

    assign is_jal = is_jal_imm | is_jal_reg;

endmodule