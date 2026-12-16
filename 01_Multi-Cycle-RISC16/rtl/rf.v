// Parameterized Register File (2R1W)
// Synchronous Write, Asynchronous Read, No Reset

/*
module rf #(
    parameter M = 3,      // Address Width
    parameter N = 2**M,   // Number of Registers (2**3=8)
    parameter W = 16      // Data Width
)(
    input clk,
    input wr_enable,
    input [W-1:0] din,
    output [W-1:0] douta, doutb,
    input [M-1:0] rd_addra, rd_addrb, wr_addr
);

    reg [W-1:0] reg_file [N-1:0];

    // Asynchronous Read
    assign douta = reg_file[rd_addra];
    assign doutb = reg_file[rd_addrb];

    // Synchronous Write
    always @(posedge clk)
        if (wr_enable)
            reg_file[wr_addr] <= din;
    // No else -> latch? No, because synthesis DFF (Sequential Circuit nor Combinational). 
endmodule
*/
module rf #(
    parameter M = 3,
    parameter N = 2**M,
    parameter W = 16
)(
    input clk,
    input wr_enable,

    input [W-1:0] din,
    input [M-1:0] rd_addra,
    input [M-1:0] rd_addrb,
    input [M-1:0] wr_addr,

    output [W-1:0] douta,
    output [W-1:0] doutb
);

    // Internal signals
    wire [N-1:0] reg_enable;
    wire [W-1:0] reg_out [0:N-1];

    // Write Address Decoder
    decoder3to8 U_DECODER(
        .en(wr_enable),
        .addr(wr_addr),
        .y(reg_enable)
    );

    // 8 16-bits register
    genvar i ;
    generate
        for (i=0;i<8;i=i+1) begin : GEN_REG
            dff #(
                .W(W)
            )U_REG(
                .clk(clk),
                .ce(reg_enable[i]),
                .din(din),
                .dout(reg_out[i])
            ); 
        end
    endgenerate

    // Read Port A
    mux8to1 #(
        .W(W)
    ) U_MUX_A (
        .d0(reg_out[0]),
        .d1(reg_out[1]),
        .d2(reg_out[2]),
        .d3(reg_out[3]),
        .d4(reg_out[4]),
        .d5(reg_out[5]),
        .d6(reg_out[6]),
        .d7(reg_out[7]),
        .sel(rd_addra),
        .dout(douta)
    );

    // Read Port B
    mux8to1 #(
        .W(W)
    ) U_MUX_B (
        .d0(reg_out[0]),
        .d1(reg_out[1]),
        .d2(reg_out[2]),
        .d3(reg_out[3]),
        .d4(reg_out[4]),
        .d5(reg_out[5]),
        .d6(reg_out[6]),
        .d7(reg_out[7]),
        .sel(rd_addrb),
        .dout(doutb)
    );

endmodule

