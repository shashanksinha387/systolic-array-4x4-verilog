# Design history: bugs found in the first version and how they were fixed

## Bugs found in the original code
1. **Did not compile.** `accelerator_top` connects `sys_arch` with `.input_data/.weight_data/.output_data`, but `sys_arch` has ports `a0_in..a3_in`, `b0_in..b3_in`, `c00..c33`. Icarus reports "port input_data is not a port of SA".
2. **`PE` module missing.** It is instantiated 16 times but never defined.
3. **Column 3 broken.** `b03_unused`, `b13_unused`, `b23_unused`, `b30..b32` are never declared, so Verilog makes them implicit 1-bit wires. PE13 gets only bit 0 of PE03's b, and PE23 and PE33 get undriven inputs (X).
4. **No input skew.** A systolic array needs row i of A delayed by i cycles and column j of B by j cycles, so A[i][k] and B[k][j] meet in PE(i,j). The buffers fed every row and column on the same cycle.
5. **Accumulators never stop.** The buffers keep presenting the same values every cycle, so each PE keeps adding the product for all 15 wait cycles and the result depends on how long you wait.
6. **Output too narrow.** 16 accumulators x 32 bits = 512 bits cannot go through a 64-bit `systolic_out`. 16-bit slices also overflow: 4 x 255 x 255 = 260100 > 65535.
7. **Testbench was not self-checking.** It only printed values with "Expected" text, never compared anything, and its expected values (row i = in_i x sum(w)) are not what a matrix multiply computes.

## What the corrected design does
C = A x B, 4x4, 8-bit unsigned inputs, 32-bit results, output-stationary.

1. Reset.
2. `load_inputs` for 4 cycles: cycle k puts column k of A on in0..in3.
   `load_weights` for 4 cycles: cycle k puts row k of B on w0..w3.
   They can be loaded together or one after the other.
3. Pulse `start`. `done` pulses 10 cycles later (4 feed + 6 drain).
4. Pulse `store_output`, then set `out_row = r`: `result[32*j +: 32] = C[r][j]`.

Interface changes: new `start`, `out_row[1:0]`, `busy`, `done`; `result` widened to 128 bits (one row).

## Verification
`make sim` gives
`ALL TESTS PASSED: 54 tests, 864 element checks` (identity, original example, all-255 overflow case, dense, 50 random back-to-back runs).
The testbench was also checked against injected bugs (done one cycle early, wrong skew depth) and reports failures for both.
