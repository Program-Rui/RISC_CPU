module dff #(
    parameter W  = 16
)(
    input clk,
    input ce,
    input [W-1:0] din,    
    output reg [W-1:0] dout
);

    always @(posedge clk) begin
        if (ce)
            dout <= din;
    end
endmodule
