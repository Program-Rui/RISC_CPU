module tg (
    input  clk,
    input  reset_n,
    input  run_en,
    input  is_str,
    input  is_hlt,

    output T0,
    output T1,
    output T2
);

    localparam FETCH = 2'd0;
    localparam EXEC  = 2'd1;
    localparam STORE = 2'd2;
    localparam HALT  = 2'd3;

    reg [1:0] state, next_state;

    // State Register
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n)
            state <= FETCH;
        else if (run_en)
            state <= next_state;
    end

    // Next State Logic
    always @(*) begin
        case (state)
            FETCH: next_state = EXEC;

            EXEC: begin
                if (is_hlt)
                    next_state = HALT;
                else if (is_str)
                    next_state = STORE;
                else
                    next_state = FETCH;
            end

            STORE: next_state = FETCH;
            HALT:  next_state = HALT;

            default: next_state = FETCH;
        endcase
    end

    // Output Logic
    assign T0 = (state == FETCH) & run_en & reset_n;
    assign T1 = (state == EXEC)  & run_en & reset_n;
    assign T2 = (state == STORE) & run_en & reset_n;

endmodule