module mux8to1 #(
    parameter W = 16
)(
    input [W-1:0] d0,d1,d2,d3,d4,d5,d6,d7,
    input [2:0] sel,
    output reg [W-1:0] dout
);

    always@(*) begin
        case(sel)
            3'd0 : dout = d0 ;
            3'd1 : dout = d1 ;
            3'd2 : dout = d2 ;
            3'd3 : dout = d3 ;
            3'd4 : dout = d4 ;
            3'd5 : dout = d5 ;
            3'd6 : dout = d6 ;
            3'd7 : dout = d7 ;
            default : dout = {W{1'b0}} ;
        endcase
    end
endmodule