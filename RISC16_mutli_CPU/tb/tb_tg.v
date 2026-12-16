`timescale 1ns/1ps

module tb_tg;

    // Parameter Settings
    parameter PERIOD = 40;
    localparam SETTLE = PERIOD / 4;

    // Signal Declaration
    reg clk, reset_n, run_en, is_str, is_hlt;
    wire T0, T1, T2;

    integer total_tests, passed_tests, failed_tests;
    integer case_errors;

    localparam [2:0] FETCH = 3'b100;
    localparam [2:0] EXEC  = 3'b010;
    localparam [2:0] STORE = 3'b001;
    localparam [2:0] OFF   = 3'b000;

    // DUT: latest tg.v (without done output)
    tg DUT (
        .clk     (clk),
        .reset_n (reset_n),
        .run_en  (run_en),
        .is_str  (is_str),
        .is_hlt  (is_hlt),
        .T0      (T0),
        .T1      (T1),
        .T2      (T2)
    );

    // Clock Generation
    initial clk = 1'b0;
    always #(PERIOD/2) clk = ~clk;

    // Check Timing Outputs (including X/Z detection)
    task check_timing;
        input [2:0] expected;
        begin
            if ({T0, T1, T2} !== expected) begin
                case_errors = case_errors + 1;
                $display("[%0t] ERROR: T0/T1/T2 exp=%03b got=%03b",
                         $realtime, expected, {T0, T1, T2});
            end
        end
    endtask

    // Drive at falling edge; check before and after rising edge.
    task step;
        input en, str, hlt;
        input [2:0] before_edge, after_edge;
        begin
            @(negedge clk);
            run_en = en;
            is_str = str;
            is_hlt = hlt;
            #(SETTLE);
            check_timing(before_edge);
            @(posedge clk);
            #(SETTLE);
            check_timing(after_edge);
        end
    endtask

    // Asynchronous reset and recovery with run_en enabled.
    task reset_tg;
        begin
            @(negedge clk);
            reset_n = 1'b0;
            run_en  = 1'b1;
            is_str  = 1'b0;
            is_hlt  = 1'b0;
            #(SETTLE);
            check_timing(OFF);
            @(negedge clk);
            reset_n = 1'b1;
            #(SETTLE);
            check_timing(FETCH);
            // Allow the first enabled rising edge, then check EXEC.
            @(posedge clk);
            #(SETTLE);
            check_timing(EXEC);
        end
    endtask

    // Report one PASS/FAIL per test case.
    task report;
        input [8*48-1:0] test_name;
        begin
            total_tests = total_tests + 1;
            if (case_errors == 0) begin
                passed_tests = passed_tests + 1;
                $display("[%0t] %0s PASS", $realtime, test_name);
            end
            else begin
                failed_tests = failed_tests + 1;
                $display("[%0t] %0s FAIL", $realtime, test_name);
            end
            case_errors = 0;
        end
    endtask

    initial begin
        $timeformat(-9, 0, " ns", 0);
        reset_n = 1'b1;
        run_en  = 1'b0;
        is_str  = 1'b0;
        is_hlt  = 1'b0;
        total_tests  = 0;
        passed_tests = 0;
        failed_tests = 0;
        case_errors  = 0;

        // TEST 1: Reset -> T0 -> T1
        reset_tg;
        report("RESET");

        // TEST 2: Normal instruction (T0 -> T1 -> T0)
        step(1, 0, 0, EXEC, FETCH);
        step(1, 0, 0, FETCH, EXEC);
        step(1, 0, 0, EXEC, FETCH);
        report("NORMAL");

        // TEST 3: STR (T0 -> T1 -> T2 -> T0)
        // is_str is deliberately high in FETCH: ignored until EXEC.
        step(1, 1, 0, FETCH, EXEC);
        step(1, 1, 0, EXEC, STORE);
        step(1, 1, 0, STORE, FETCH);
        report("STR");

        // TEST 4: Pause in T0; resume from T0.
        repeat (2) step(0, 0, 0, OFF, OFF);
        step(1, 0, 0, FETCH, EXEC);
        report("T0 HOLD");

        // TEST 5: Pause in T1; resume and execute STR.
        repeat (2) step(0, 1, 0, OFF, OFF);
        step(1, 1, 0, EXEC, STORE);
        report("T1 HOLD");

        // TEST 6: Pause in T2; resume and complete STR.
        repeat (2) step(0, 1, 0, OFF, OFF);
        step(1, 1, 0, STORE, FETCH);
        report("T2 HOLD");

        // TEST 7: HLT enters HALT, then holds with run_en on/off.
        step(1, 0, 1, FETCH, EXEC);
        step(1, 0, 1, EXEC, OFF);
        repeat (2) step(1, 0, 0, OFF, OFF);
        step(0, 0, 0, OFF, OFF);
        step(1, 1, 0, OFF, OFF);
        report("HLT");

        // TEST 8: Reset recovers from HALT.
        reset_tg;
        step(1, 0, 0, EXEC, FETCH);
        report("HALT RESET");

        // TEST 9: Reset during STORE; reset overrides run_en.
        step(1, 1, 0, FETCH, EXEC);
        step(1, 1, 0, EXEC, STORE);
        @(negedge clk);
        run_en = 1'b0;
        reset_n = 1'b0;
        #(SETTLE);
        check_timing(OFF);
        @(negedge clk);
        reset_n = 1'b1;
        #(SETTLE);
        check_timing(OFF);
        @(posedge clk);
        #(SETTLE);
        check_timing(OFF);
        step(1, 0, 0, FETCH, EXEC);
        report("RESET WHILE DISABLED");

        $display("----------------------------------------");
        $display("Total tests : %0d", total_tests);
        $display("Passed tests: %0d", passed_tests);
        $display("Failed tests: %0d", failed_tests);
        $display("----------------------------------------");
        $finish;
    end

endmodule
