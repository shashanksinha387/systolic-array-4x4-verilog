`timescale 1ns / 1ps
// Self-checking testbench for accelerator_top.
// Computes C = A x B in the testbench and compares every element of the DUT result.
module tb_accelerator_top;

reg clk = 0;
reg reset;
reg load_inputs, load_weights, start, store_output;
reg [1:0] out_row;
reg [7:0] in0, in1, in2, in3;
reg [7:0] w0, w1, w2, w3;
wire busy, done;
wire [127:0] result;

accelerator_top uut (
    .clk(clk), .reset(reset),
    .load_inputs(load_inputs), .load_weights(load_weights),
    .start(start), .store_output(store_output), .out_row(out_row),
    .in0(in0), .in1(in1), .in2(in2), .in3(in3),
    .w0(w0), .w1(w1), .w2(w2), .w3(w3),
    .busy(busy), .done(done), .result(result)
);

always #5 clk = ~clk;   // 100 MHz

reg  [7:0]  A    [0:3][0:3];
reg  [7:0]  B    [0:3][0:3];
reg  [31:0] Cref [0:3][0:3];
integer errors = 0, checks = 0, tests = 0;
integer i, j, k, t;

// ---- drive inputs away from the clock edge ----
task load_A;  // one column of A per cycle
    begin
        for (k = 0; k < 4; k = k + 1) begin
            @(negedge clk);
            in0 = A[0][k]; in1 = A[1][k]; in2 = A[2][k]; in3 = A[3][k];
            load_inputs = 1;
        end
        @(negedge clk); load_inputs = 0;
    end
endtask

task load_B;  // one row of B per cycle
    begin
        for (k = 0; k < 4; k = k + 1) begin
            @(negedge clk);
            w0 = B[k][0]; w1 = B[k][1]; w2 = B[k][2]; w3 = B[k][3];
            load_weights = 1;
        end
        @(negedge clk); load_weights = 0;
    end
endtask

task load_AB_together;
    begin
        for (k = 0; k < 4; k = k + 1) begin
            @(negedge clk);
            in0 = A[0][k]; in1 = A[1][k]; in2 = A[2][k]; in3 = A[3][k];
            w0 = B[k][0]; w1 = B[k][1]; w2 = B[k][2]; w3 = B[k][3];
            load_inputs = 1; load_weights = 1;
        end
        @(negedge clk); load_inputs = 0; load_weights = 0;
    end
endtask

task compute_ref;
    begin
        for (i = 0; i < 4; i = i + 1)
            for (j = 0; j < 4; j = j + 1) begin
                Cref[i][j] = 0;
                for (k = 0; k < 4; k = k + 1)
                    Cref[i][j] = Cref[i][j] + A[i][k] * B[k][j];
            end
    end
endtask

task run_and_check(input [8*24-1:0] name);
    integer cyc, local_err;
    begin
        tests = tests + 1;
        local_err = 0;
        compute_ref;
        @(negedge clk); start = 1;
        @(negedge clk); start = 0;
        cyc = 0;
        while (!done && cyc < 50) begin @(negedge clk); cyc = cyc + 1; end
        if (!done) begin
            $display("FAIL [%0s] timeout waiting for done", name);
            errors = errors + 1;
        end
        store_output = 1;
        @(negedge clk); store_output = 0;
        for (i = 0; i < 4; i = i + 1) begin
            out_row = i;
            #1;
            for (j = 0; j < 4; j = j + 1) begin
                checks = checks + 1;
                if (result[32*j +: 32] !== Cref[i][j]) begin
                    $display("FAIL [%0s] C[%0d][%0d] = %0d, expected %0d",
                             name, i, j, result[32*j +: 32], Cref[i][j]);
                    errors = errors + 1; local_err = local_err + 1;
                end
            end
        end
        if (local_err == 0) $display("PASS [%0s]", name);
        if (tests <= 3) begin
            $display("   C (DUT) for %0s:", name);
            for (i = 0; i < 4; i = i + 1) begin
                out_row = i; #1;
                $display("   %8d %8d %8d %8d", result[31:0], result[63:32], result[95:64], result[127:96]);
            end
        end
    end
endtask

`ifdef DUMP
initial begin
    $dumpfile("wave.vcd");
    $dumpvars(0, tb_accelerator_top);
end
`endif

initial begin
    reset = 1; load_inputs = 0; load_weights = 0; start = 0; store_output = 0; out_row = 0;
    in0 = 0; in1 = 0; in2 = 0; in3 = 0; w0 = 0; w1 = 0; w2 = 0; w3 = 0;
    repeat (3) @(negedge clk);
    reset = 0;

    // Test 1: A rows = (1,2,3,4)..., B = identity  ->  C = A. Weights loaded first.
    for (i = 0; i < 4; i = i + 1)
        for (j = 0; j < 4; j = j + 1) begin
            A[i][j] = i*4 + j + 1;
            B[i][j] = (i == j);
        end
    load_B; load_A;
    run_and_check("A x I");

    // Test 2: the original example. A column k = (1,2,3,4) for every k,
    // B row k = (2,3,4,5) for every k  ->  C[i][j] = 4 * in_i * w_j
    for (i = 0; i < 4; i = i + 1)
        for (k = 0; k < 4; k = k + 1) begin
            A[i][k] = i + 1;
            B[k][i] = i + 2;
        end
    load_AB_together;
    run_and_check("original example");

    // Test 3: all 255 (largest product sum, checks no overflow)
    for (i = 0; i < 4; i = i + 1)
        for (j = 0; j < 4; j = j + 1) begin A[i][j] = 255; B[i][j] = 255; end
    load_A; load_B;
    run_and_check("all 255");

    // Test 4: general dense matrix
    for (i = 0; i < 4; i = i + 1)
        for (j = 0; j < 4; j = j + 1) begin A[i][j] = 3*i + j; B[i][j] = 7 - i + 2*j; end
    load_AB_together;
    run_and_check("dense");

    // Tests 5..54: random, back to back (no reset in between)
    for (t = 0; t < 50; t = t + 1) begin
        for (i = 0; i < 4; i = i + 1)
            for (j = 0; j < 4; j = j + 1) begin A[i][j] = $random; B[i][j] = $random; end
        if (t % 2) begin load_A; load_B; end else load_AB_together;
        run_and_check("random");
    end

    $display("\n==========================================================");
    if (errors == 0)
        $display(" ALL TESTS PASSED: %0d tests, %0d element checks", tests, checks);
    else
        $display(" TESTS FAILED: %0d mismatches in %0d checks", errors, checks);
    $display("==========================================================\n");
    $finish;
end

endmodule
