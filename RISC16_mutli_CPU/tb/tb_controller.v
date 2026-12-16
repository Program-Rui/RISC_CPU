`timescale 1ns/1ps

// Self-checking controller testbench (Verilog-2001 / ISE 14.7).
// IR and PSW are driven by the TB; no datapath is instantiated.
module tb_controller;
    parameter PERIOD = 40;
    parameter VERBOSE = 0;
    localparam SETTLE = PERIOD / 4;
    localparam IR_DELAY = PERIOD / 8;

    reg clk, reset_n, run_en;
    reg [15:0] ir;
    reg Z_flag, C_flag;

    wire ir_we, pc_we, rf_we, psw_we;
    wire wdr_we, mem_we, outr_we, halt_we;
    wire rf_ra_sel, alu_b_sel, mem_addr_sel;
    wire [1:0] alu_op, pc_sel;
    wire [2:0] wb_sel;

    integer case_errors;
    integer instr_tests, instr_pass, instr_fail;
    integer other_tests, other_pass, other_fail;

    controller DUT (
        .clk(clk), .reset_n(reset_n), .run_en(run_en),
        .ir(ir), .Z_flag(Z_flag), .C_flag(C_flag),
        .ir_we(ir_we), .pc_we(pc_we), .rf_we(rf_we),
        .psw_we(psw_we), .wdr_we(wdr_we), .mem_we(mem_we),
        .outr_we(outr_we), .halt_we(halt_we),
        .rf_ra_sel(rf_ra_sel), .alu_b_sel(alu_b_sel),
        .alu_op(alu_op), .wb_sel(wb_sel),
        .mem_addr_sel(mem_addr_sel), .pc_sel(pc_sel)
    );

    initial clk = 1'b0;
    always #(PERIOD/2) clk = ~clk;

    // WE order: IR, PC, RF, PSW, WDR, MEM, OutR, HALT.
    // MUX order: RA, B, ALU[1:0], WB[2:0], MEM_ADDR, PC[1:0].
    // All unused selects are expected to be zero (current implementation).
    wire [17:0] controls;
    assign controls = {ir_we, pc_we, rf_we, psw_we,
                       wdr_we, mem_we, outr_we, halt_we,
                       rf_ra_sel, alu_b_sel, alu_op, wb_sel,
                       mem_addr_sel, pc_sel};

    localparam [17:0] OFF = 18'b0;
    localparam [17:0] FETCH = {8'b11000000, 10'b0};
    localparam [17:0] ADD_EXEC = {8'b00110000, 10'b0};
    localparam [17:0] STR_EXEC = {8'b00001000, 1'b1, 9'b0};
    localparam [17:0] STR_STORE = {8'b00000100, 1'b0, 1'b1,
                                  2'b00, 3'b000, 1'b1, 2'b00};

    // Compare every output (including unexpected X/Z).
    task check_ctrl;
        input [8*24-1:0] phase;
        input [17:0] expected;
        begin
            if (controls !== expected) begin
                case_errors = case_errors + 1;
                $display("[%0t] ERROR %0s exp=%018b got=%018b",
                         $realtime, phase, expected, controls);
                $display("  WE (IR PC RF PSW WDR MEM OUT HLT): exp=%08b got=%08b",
                         expected[17:10], controls[17:10]);
                $display("  MUX (RA B ALU WB MEM PC): exp=%010b got=%010b",
                         expected[9:0], controls[9:0]);
            end else if (VERBOSE)
                $display("[%0t] %0s controls=%018b OK",
                         $realtime, phase, controls);
        end
    endtask

    task report;
        input [8*40-1:0] name;
        input instruction_case;
        begin
            if (instruction_case) begin
                instr_tests = instr_tests + 1;
                if (case_errors == 0) instr_pass = instr_pass + 1;
                else                  instr_fail = instr_fail + 1;
            end else begin
                other_tests = other_tests + 1;
                if (case_errors == 0) other_pass = other_pass + 1;
                else                  other_fail = other_fail + 1;
            end
            if (case_errors == 0)
                $display("[%0t] %0s PASS", $realtime, name);
            else
                $display("[%0t] %0s FAIL (%0d checks)",
                         $realtime, name, case_errors);
            case_errors = 0;
        end
    endtask

    // Test one instruction. The previous IR is retained throughout T0.
    // Shortly after the fetch edge, update IR to emulate register delay.
    // The expected outputs come from the control signal table, not the DUT.
    // kind: 0 = ordinary, 1 = STR, 2 = HLT.
    task test_instr;
        input [8*40-1:0] name;
        input [15:0] word;
        input z, c;
        input [17:0] exec_expected, store_expected;
        input [1:0] kind;
        begin
            @(negedge clk);
            run_en = 1'b1;
            Z_flag = z;
            C_flag = c;
            #(SETTLE);
            check_ctrl("T0 Fetch", FETCH);

            @(posedge clk);
            #(IR_DELAY);
            ir = word;
            #(SETTLE);
            check_ctrl("T1 Execute", exec_expected);

            @(posedge clk);
            #(SETTLE);
            if (kind == 2'd1) begin
                check_ctrl("T2 Store", store_expected);
                @(posedge clk);
                #(SETTLE);
                check_ctrl("Return to T0", FETCH);
            end else if (kind == 2'd2) begin
                check_ctrl("HALT", OFF);
                // HALT must stay inactive with run_en still asserted.
                repeat (3) begin
                    @(posedge clk);
                    #(SETTLE);
                    check_ctrl("HALT Hold", OFF);
                end
            end else begin
                check_ctrl("Return to T0", FETCH);
            end
            report(name, 1'b1);
        end
    endtask

    // Reset in either enabled or disabled mode, then check recovery.
    // Ends at FETCH after an ordinary ADD control cycle.
    task test_reset;
        input [8*40-1:0] name;
        input en;
        begin
            @(negedge clk);
            reset_n = 1'b0;
            run_en = en;
            ir = 16'h0000;
            Z_flag = 1'b0;
            C_flag = 1'b0;
            #(SETTLE);
            check_ctrl("Reset asserted", OFF);
            @(posedge clk);
            #(SETTLE);
            check_ctrl("Reset held", OFF);
            @(negedge clk);
            reset_n = 1'b1;
            if (!en) begin
                #(SETTLE);
                check_ctrl("Disabled after reset", OFF);
                @(posedge clk);
                #(SETTLE);
                check_ctrl("Disabled hold", OFF);
                @(negedge clk);
                run_en = 1'b1;
            end
            #(SETTLE);
            check_ctrl("Reset recovery T0", FETCH);
            @(posedge clk);
            #(SETTLE);
            check_ctrl("Reset recovery T1", ADD_EXEC);
            @(posedge clk);
            #(SETTLE);
            check_ctrl("Reset recovery T0", FETCH);
            report(name, 1'b0);
        end
    endtask

    // Pause at a specified stage without changing IR or PSW.
    // Returns after a rising edge in the resumed next state.
    task pause_stage;
        input [17:0] before_expected, after_expected;
        begin
            @(negedge clk);
            run_en = 1'b0;
            #(SETTLE);
            check_ctrl("Pause outputs", OFF);
            repeat (2) begin
                @(posedge clk);
                #(SETTLE);
                check_ctrl("Paused state", OFF);
            end
            @(negedge clk);
            run_en = 1'b1;
            #(SETTLE);
            check_ctrl("Resume same stage", before_expected);
            @(posedge clk);
            #(SETTLE);
            check_ctrl("Resume next stage", after_expected);
        end
    endtask

    initial begin
        $timeformat(-9, 0, " ns", 0);
        reset_n = 1'b1;
        run_en = 1'b0;
        ir = 16'h0000;
        Z_flag = 0;
        C_flag = 0;
        case_errors = 0;
        instr_tests = 0; instr_pass = 0; instr_fail = 0;
        other_tests = 0; other_pass = 0; other_fail = 0;

        // Initial reset.
        test_reset("RESET", 1'b1);

        // Basic ISA: independent expected values from the control table.
        // Arguments: name, machine word, Z, C, T1 controls, T2 controls, kind.
        test_instr("ADD", 16'h0328, 1'b0, 1'b0,
                   {8'b00110000, 10'b0000000000}, OFF, 2'd0);
        test_instr("ADC", 16'h0329, 1'b0, 1'b1,
                   {8'b00110000, 10'b0001000000}, OFF, 2'd0);
        test_instr("SUB", 16'h032A, 1'b0, 1'b0,
                   {8'b00110000, 10'b0010000000}, OFF, 2'd0);
        test_instr("SBB", 16'h032B, 1'b0, 1'b1,
                   {8'b00110000, 10'b0011000000}, OFF, 2'd0);
        test_instr("ADDI", 16'h3B35, 1'b0, 1'b0,
                   {8'b00110000, 10'b0100000000}, OFF, 2'd0);
        test_instr("SUBI", 16'h4335, 1'b0, 1'b0,
                   {8'b00110000, 10'b0110000000}, OFF, 2'd0);
        test_instr("CMP", 16'h3729, 1'b0, 1'b0,
                   {8'b00010000, 10'b0010000000}, OFF, 2'd0);
        test_instr("LHI", 16'h0BA5, 1'b0, 1'b0,
                   {8'b00100000, 10'b1000011000}, OFF, 2'd0);
        test_instr("LLI", 16'h13A5, 1'b0, 1'b0,
                   {8'b00100000, 10'b0000010000}, OFF, 2'd0);
        test_instr("MOV", 16'h5B3F, 1'b0, 1'b0,
                   {8'b00100000, 10'b0000001000}, OFF, 2'd0);
        test_instr("LDR (imm)", 16'h1B35, 1'b0, 1'b0,
                   {8'b00100000, 10'b0100100100}, OFF, 2'd0);
        test_instr("LDR (reg)", 16'h2328, 1'b0, 1'b0,
                   {8'b00100000, 10'b0000100100}, OFF, 2'd0);
        test_instr("STR (imm)", 16'h2B35, 1'b0, 1'b0,
                   {8'b00001000, 10'b1000000000}, STR_STORE, 2'd1);
        test_instr("STR (reg)", 16'h3328, 1'b0, 1'b0,
                   {8'b00001000, 10'b1000000000}, {8'b00000100, 10'b0000000100}, 2'd1);
        test_instr("BEQ (taken)", 16'hC0FD, 1'b1, 1'b0,
                   {8'b01000000, 10'b0000000001}, OFF, 2'd0);
        test_instr("BEQ (not taken)", 16'hC0FD, 1'b0, 1'b1,
                   {8'b00000000, 10'b0000000001}, OFF, 2'd0);
        test_instr("BNE (taken)", 16'hC1FD, 1'b0, 1'b1,
                   {8'b01000000, 10'b0000000001}, OFF, 2'd0);
        test_instr("BNE (not taken)", 16'hC1FD, 1'b1, 1'b0,
                   {8'b00000000, 10'b0000000001}, OFF, 2'd0);
        test_instr("BCS (taken)", 16'hC2FD, 1'b0, 1'b1,
                   {8'b01000000, 10'b0000000001}, OFF, 2'd0);
        test_instr("BCS (not taken)", 16'hC2FD, 1'b1, 1'b0,
                   {8'b00000000, 10'b0000000001}, OFF, 2'd0);
        test_instr("BCC (taken)", 16'hC3FD, 1'b1, 1'b0,
                   {8'b01000000, 10'b0000000001}, OFF, 2'd0);
        test_instr("BCC (not taken)", 16'hC3FD, 1'b0, 1'b1,
                   {8'b00000000, 10'b0000000001}, OFF, 2'd0);
        test_instr("BAL", 16'hCEFD, 1'b0, 1'b0,
                   {8'b01000000, 10'b0000000001}, OFF, 2'd0);
        test_instr("JMP", 16'h83A5, 1'b0, 1'b0,
                   {8'b01000000, 10'b0000000010}, OFF, 2'd0);
        test_instr("JAL (imm)", 16'h8FFD, 1'b0, 1'b0,
                   {8'b01100000, 10'b0000101001}, OFF, 2'd0);
        test_instr("JAL (reg)", 16'h973B, 1'b0, 1'b0,
                   {8'b01100000, 10'b0000101011}, OFF, 2'd0);
        test_instr("JR", 16'h9FD7, 1'b0, 1'b0,
                   {8'b01000000, 10'b1000000011}, OFF, 2'd0);
        test_instr("OutR", 16'hE734, 1'b0, 1'b0,
                   {8'b00000010, 10'b0000000000}, OFF, 2'd0);

        // Pause in T0, T1 and T2. Verify state recovery via public ports.
        // Prepare ADD in FETCH (no IR change during a pause).
        @(negedge clk);
        ir = 16'h0328;
        run_en = 1'b0;
        #(SETTLE);
        check_ctrl("T0 paused", OFF);
        // pause_stage starts at the next falling edge; intervening edge is disabled.
        pause_stage(FETCH, ADD_EXEC);
        report("T0 HOLD", 1'b0);

        pause_stage(ADD_EXEC, FETCH);
        report("T1 HOLD", 1'b0);

        // Fetch STR immediate, enter T2, then pause before the write edge.
        @(negedge clk);
        #(SETTLE);
        check_ctrl("STR Fetch", FETCH);
        @(posedge clk);
        #(IR_DELAY);
        ir = 16'h2B35;
        #(SETTLE);
        check_ctrl("STR Execute", STR_EXEC);
        @(posedge clk);
        #(SETTLE);
        check_ctrl("STR Store", STR_STORE);
        pause_stage(STR_STORE, FETCH);
        report("T2 HOLD", 1'b0);

        // HLT must be last before reset, because TG holds HALT.
        test_instr("HLT", 16'hE001, 1'b0, 1'b0,
                   {8'b00000001, 10'b0}, OFF, 2'd2);
        test_reset("HALT RESET", 1'b1);

        // Reset with run_en low, starting from a non-FETCH state.
        @(posedge clk);
        #(SETTLE);
        check_ctrl("Pre-reset T1", ADD_EXEC);
        test_reset("RESET WHILE DISABLED", 1'b0);

        $display("----------------------------------------");
        $display("Total instruction cases : %0d", instr_tests);
        $display("Passed instruction cases: %0d", instr_pass);
        $display("Failed instruction cases: %0d", instr_fail);
        $display("Other tests             : %0d", other_tests);
        $display("Other tests passed      : %0d", other_pass);
        $display("Other tests failed      : %0d", other_fail);
        $display("Total tests             : %0d", instr_tests + other_tests);
        $display("Passed tests            : %0d", instr_pass + other_pass);
        $display("Failed tests            : %0d", instr_fail + other_fail);
        if (instr_fail + other_fail == 0)
            $display("CONTROLLER TEST PASS");
        else
            $display("CONTROLLER TEST FAIL");
        $display("----------------------------------------");
        $finish;
    end

    // Watchdog: no test should hang indefinitely.
    initial begin
        #(PERIOD * 300);
        $display("CONTROLLER TEST FAIL: timeout");
        $finish;
    end
endmodule
