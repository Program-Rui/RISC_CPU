module full_adder (
    input  a,
    input  b,
    input  cin,

    output reg s,
    output reg cout
);

    always @(*) begin
        {cout, s} = {1'b0, a} + {1'b0, b} + cin;
    end

endmodule