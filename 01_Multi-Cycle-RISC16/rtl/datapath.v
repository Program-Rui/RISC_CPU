module datapath (
    input         clk,
    input         reset_n,

    // External Memory Interface
    input         test_normal,
    input         ext_we,
    input  [15:0] ext_addr,
    input  [15:0] ext_data,
    output [15:0] mem_out,

    // Controller Interface
    input         ir_we,
    input         pc_we,
    input         rf_we,
    input         psw_we,
    input         wdr_we,
    input         mem_we,
    input         outr_we,
    input         halt_we,
    input         rf_ra_sel,
    input         alu_b_sel,
    input  [1:0]  alu_op,
    input  [2:0]  wb_sel,
    input         mem_addr_sel,
    input  [1:0]  pc_sel,

    // Outputs
    output reg [15:0] pc,
    output reg [15:0] ir,
    output reg        N_flag, Z_flag, V_flag, C_flag,
    output reg [15:0] OutR,
    output reg        done,
    output     [15:0] rf_a_data,
    output     [15:0] rf_b_data,
    output     [15:0] alu_result
);

    // Signal Declaration
    wire cpu_en;
    wire [2:0] rd_addra, rd_addrb, wr_addr;
    wire [15:0] douta, doutb;
    wire [15:0] imm5_ext, disp8_ext;
    wire [15:0] lli_data, lhi_data;
    wire [15:0] alu_b, S;
    wire N, Z, V, C;
    reg  [15:0] rf_din;
    reg  [15:0] wdr;
    wire [15:0] pc_add_b, pc_add, jump_addr;
    reg  [15:0] pc_next;
    wire [15:0] cpu_mem_addr;

    // CPU Enable
    assign cpu_en = reset_n & ~test_normal & ~done;

    // Instruction Register (IR)
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n)
            ir <= 16'b0;
        else if (cpu_en && ir_we)
            ir <= mem_out;
    end

    // RF Read Address MUX
    assign rd_addra = rf_ra_sel ? ir[10:8] : ir[7:5];
    assign rd_addrb = ir[4:2];
    assign wr_addr  = ir[10:8];

    // Register File (RF)
    rf #(
        .M(3),
        .N(8),
        .W(16)
    ) u_rf (
        .clk       (clk),
        .wr_enable (cpu_en & rf_we),
        .rd_addra  (rd_addra),
        .rd_addrb  (rd_addrb),
        .wr_addr   (wr_addr),
        .din       (rf_din),
        .douta     (douta),
        .doutb     (doutb)
    );

    // Zero Extension
    assign imm5_ext = {11'b0, ir[4:0]};

    // IMM MUX
    assign alu_b = alu_b_sel ? imm5_ext : doutb;

    // Arithmetic Logic Unit (ALU)
    alu #(
        .W(16)
    ) u_alu (
        .a      (douta),
        .b      (alu_b),
        .cin    (C_flag),
        .alu_op (alu_op),
        .S      (S),
        .N      (N),
        .Z      (Z),
        .V      (V),
        .C      (C)
    );

    // Program Status Word (PSW)
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n)
            {N_flag, Z_flag, V_flag, C_flag} <= 4'b0;
        else if (cpu_en && psw_we)
            {N_flag, Z_flag, V_flag, C_flag} <= {N, Z, V, C};
    end

    // LLI and LHI
    assign lli_data = {8'b0, ir[7:0]};
    assign lhi_data = {ir[7:0], douta[7:0]};

    // Write Data Register (WDR)
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n)
            wdr <= 16'b0;
        else if (cpu_en && wdr_we)
            wdr <= douta;
    end

    // Memory Address MUX
    assign cpu_mem_addr = mem_addr_sel ? S : pc;

    // Memory with Test Function
    mem256_16_test u_mem (
        .test_normal (test_normal),
        .wr_data     (wdr),
        .test_data   (ext_data),
        .data_addr   (cpu_mem_addr),
        .test_addr   (ext_addr),
        .WE_PC       (cpu_en & mem_we),
        .test_we     (ext_we),
        .clk         (clk),
        .qout        (mem_out)
    );

    // Write Back MUX
    always @* begin
        case (wb_sel)
            3'd0: rf_din = S;
            3'd1: rf_din = douta;
            3'd2: rf_din = lli_data;
            3'd3: rf_din = lhi_data;
            3'd4: rf_din = mem_out;
            3'd5: rf_din = pc;
            default: rf_din = 16'b0;
        endcase
    end

    // Sign Extension
    assign disp8_ext = {{8{ir[7]}}, ir[7:0]};

    // PC Add MUX
    assign pc_add_b = (pc_sel == 2'd1) ? disp8_ext : 16'd1;

    // PC Adder
    assign pc_add = pc + pc_add_b;

    // Jump Concatenation
    assign jump_addr = {pc[15:11], ir[10:0]};

    // PC MUX
    always @* begin
        case (pc_sel)
            2'd0, 2'd1: pc_next = pc_add;
            2'd2:       pc_next = jump_addr;
            2'd3:       pc_next = douta;
            default:    pc_next = pc;
        endcase
    end

    // Program Counter (PC)
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n)
            pc <= 16'b0;
        else if (cpu_en && pc_we)
            pc <= pc_next;
    end

    // Output Register (OutR)
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n)
            OutR <= 16'b0;
        else if (cpu_en && outr_we)
            OutR <= douta;
    end

    // Done Register (HLT)
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n)
            done <= 1'b0;
        else if (cpu_en && halt_we)
            done <= 1'b1;
    end

    // Observation Ports
    assign rf_a_data  = douta;
    assign rf_b_data  = doutb;
    assign alu_result = S;

endmodule
