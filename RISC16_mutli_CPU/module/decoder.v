module decoder3to8(
    input en,
    input [2:0] addr,
    output reg [7:0] y
);

    always @(*) begin
        if(en)
            y = 8'b0000_0001 << addr;
        else 
            y = 8'b0000_0000;
    end
endmodule   