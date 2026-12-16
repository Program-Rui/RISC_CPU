// Parameterized Memory (Single Port)
// Synchronous Write, Asynchronous Read
// No Reset
module mem256_16_test (
    input test_normal,
    input [15:0] wr_data,
    input [15:0] test_data,
    input [15:0] data_addr,
    input [15:0] test_addr,
    input WE_PC,
    input test_we,
    input clk,

    output [15:0] qout
);

    wire [15:0] din;
    wire [15:0] addr;
    wire we;

    // Write Data MUX
    assign din = test_normal ? test_data : wr_data;
    // Address MUX
    assign addr = test_normal ? test_addr : data_addr;
    // Write Enable MUX
    assign we = test_normal ? test_we : WE_PC;

    // Memory
    memory #(
        .M(8),
        .N(256),
        .W(16)
    ) u_memory (
        .clk(clk),
        .wr_enable(we),
        .addr(addr[7:0]),
        .din(din),
        .dout(qout)
    );

endmodule

module memory #(
    parameter M = 8,       // Address width
    parameter N = 2**M,    // Number of words
    parameter W = 16       // Data width
)(
    input clk,
    input wr_enable,
    input [M-1:0] addr,
    input [W-1:0] din,

    output [W-1:0] dout
);

    // Memory Array
    reg [W-1:0] mem [N-1:0];

    // Asynchronous Read
    assign dout = mem[addr];

    // Synchronous Write
    always @(posedge clk)
        if (wr_enable)
            mem[addr] <= din;

endmodule
