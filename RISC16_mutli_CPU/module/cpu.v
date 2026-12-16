// 16-bit RISC CPU: structural integration of Controller and Datapath
// Verilog-2001, compatible with Xilinx ISE 14.7.
// test_normal = 1: external memory access; 0: CPU execution.

module cpu (
    input         clk,
    input         reset_n,
    input         test_normal,
    input         ext_we,
    input  [15:0] ext_addr,
    input  [15:0] ext_data,
    output [15:0] mem_out,
    output [15:0] OutR,
    output        done
);

    // CPU Enable
    wire run_en;
    assign run_en = reset_n & ~test_normal & ~done;

    // Datapath Feedback and Observation Signals
    wire [15:0] pc, ir;
    wire N_flag, Z_flag, V_flag, C_flag;
    wire [15:0] rf_a_data, rf_b_data, alu_result;

    // Write Enable Signals
    wire ir_we, pc_we, rf_we, psw_we;
    wire wdr_we, mem_we, outr_we, halt_we;

    // Multiplexer Select Signals
    wire rf_ra_sel, alu_b_sel, mem_addr_sel;
    wire [1:0] alu_op, pc_sel;
    wire [2:0] wb_sel;

    // Controller
    controller u_controller (
        .clk          (clk),
        .reset_n      (reset_n),
        .run_en       (run_en),
        .ir           (ir),
        .Z_flag       (Z_flag),
        .C_flag       (C_flag),
        .ir_we        (ir_we),
        .pc_we        (pc_we),
        .rf_we        (rf_we),
        .psw_we       (psw_we),
        .wdr_we       (wdr_we),
        .mem_we       (mem_we),
        .outr_we      (outr_we),
        .halt_we      (halt_we),
        .rf_ra_sel    (rf_ra_sel),
        .alu_b_sel    (alu_b_sel),
        .alu_op       (alu_op),
        .wb_sel       (wb_sel),
        .mem_addr_sel (mem_addr_sel),
        .pc_sel       (pc_sel)
    );

    // Datapath
    datapath u_datapath (
        .clk          (clk),
        .reset_n      (reset_n),
        .test_normal  (test_normal),
        .ext_we       (ext_we),
        .ext_addr     (ext_addr),
        .ext_data     (ext_data),
        .mem_out      (mem_out),
        .ir_we        (ir_we),
        .pc_we        (pc_we),
        .rf_we        (rf_we),
        .psw_we       (psw_we),
        .wdr_we       (wdr_we),
        .mem_we       (mem_we),
        .outr_we      (outr_we),
        .halt_we      (halt_we),
        .rf_ra_sel    (rf_ra_sel),
        .alu_b_sel    (alu_b_sel),
        .alu_op       (alu_op),
        .wb_sel       (wb_sel),
        .mem_addr_sel (mem_addr_sel),
        .pc_sel       (pc_sel),
        .pc           (pc),
        .ir           (ir),
        .N_flag       (N_flag),
        .Z_flag       (Z_flag),
        .V_flag       (V_flag),
        .C_flag       (C_flag),
        .OutR         (OutR),
        .done         (done),
        .rf_a_data    (rf_a_data),
        .rf_b_data    (rf_b_data),
        .alu_result   (alu_result)
    );

endmodule
