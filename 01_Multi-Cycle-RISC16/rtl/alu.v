// 16-bit Structural Arithmetic Logic Unit
// ADD, ADC, SUB, SBB
// Combinational Logic with NZVC Flags
module alu #(
    parameter W = 16
)(
    input  [W-1:0] a, b,
    input          cin,
    input  [1:0]   alu_op,

    output [W-1:0] S,
    output         N, Z, V, C
);

    // Internal Signals
    wire [W-1:0] b_mod;
    wire [W:0]   carry;

    // B Modifier (XOR Gates)
    assign b_mod = b ^ {W{alu_op[1]}};

    // Carry-in Logic
    assign carry[0] = alu_op[0] ? cin : alu_op[1];

    // Ripple Carry Adder
    genvar i;
    generate
        for (i = 0; i < W; i = i + 1) begin : GEN_FA

            full_adder U_FA (
                .a    (a[i]),
                .b    (b_mod[i]),
                .cin  (carry[i]),
                .s    (S[i]),
                .cout (carry[i+1])
            );

        end
    endgenerate

    // Flag Logic
    assign N = S[W-1];
    assign Z = (S == {W{1'b0}});
    assign V = carry[W] ^ carry[W-1];
    assign C = carry[W];

endmodule

