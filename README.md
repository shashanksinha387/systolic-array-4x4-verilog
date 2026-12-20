# 4x4 Systolic Array Matrix-Multiply Accelerator (Verilog)

[![simulate](https://github.com/shashanksinha387/systolic-array-4x4-verilog/actions/workflows/simulate.yml/badge.svg)](https://github.com/shashanksinha387/systolic-array-4x4-verilog/actions/workflows/simulate.yml)
![Verilog](https://img.shields.io/badge/HDL-Verilog--2005-blue)
![Tests](https://img.shields.io/badge/tests-54%20passing-brightgreen)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

A hardware accelerator that multiplies two 4x4 matrices, **C = A x B**, on a grid of
16 multiply-accumulate processing elements arranged as a **systolic array**: the same kind of
architecture used in Google's TPU and many AI inference chips, scaled down to 4x4.

- **8-bit unsigned** inputs, **32-bit** accumulators (no overflow, even for 255 x 255 everywhere)
- **Output-stationary** dataflow: each PE owns one element of C
- **10-cycle** compute latency from `start` to `done`
- Fully synthesizable RTL, built for **Xilinx Vivado** (Tcl scripts included to create the project and run the simulation)
- **Self-checking testbench**: 54 tests, 864 element checks, all passing in CI

---

## Architecture

![4x4 systolic array](docs/systolic_array.svg)

Each processing element (PE) does one thing every clock: multiply the `a` arriving from
the left by the `b` arriving from above, add it to its own accumulator, and pass `a` right
and `b` down. Row *i* of A enters *i* cycles late and column *j* of B enters *j* cycles
late, so `A[i][k]` and `B[k][j]` meet inside PE(*i*,*j*) on the same clock edge.
After 4 products have passed through, PE(*i*,*j*) holds `C[i][j] = sum_k A[i][k] * B[k][j]`.

### Top-level block diagram

```mermaid
flowchart LR
    IN["in0..in3<br/>(column k of A)"] --> IB["Input buffer<br/>buffer.v<br/>holds A"]
    W["w0..w3<br/>(row k of B)"] --> WB["Weight buffer<br/>weight_buffer.v<br/>holds B"]
    IB --> SK["Input skew<br/>delay row i by i,<br/>column j by j"]
    WB --> SK
    CTRL["Controller<br/>start / busy / done<br/>cycle counter"] --> IB
    CTRL --> WB
    CTRL --> SA
    SK --> SA["4x4 systolic array<br/>sys_arch.v<br/>16 x PE (pe.v)"]
    SA -->|"16 x 32-bit"| OB["Output buffer<br/>output_buffer.v"]
    OB -->|"result[127:0]<br/>one row of C"| OUT["out_row selects row"]
```

### Modules

| File | Module | Role |
|---|---|---|
| [`rtl/accelerator_top.v`](rtl/accelerator_top.v) | `accelerator_top` | Top level: controller FSM, input/weight skew registers, wiring |
| [`rtl/sys_arch.v`](rtl/sys_arch.v) | `sys_arch` | 4x4 grid of PEs built with `generate` loops |
| [`rtl/pe.v`](rtl/pe.v) | `PE` | Processing element: 8x8 multiply, 32-bit accumulate, pass-through registers |
| [`rtl/buffer.v`](rtl/buffer.v) | `buffer` | Stores matrix A, loaded one column per cycle |
| [`rtl/weight_buffer.v`](rtl/weight_buffer.v) | `weight_buffer` | Stores matrix B, loaded one row per cycle |
| [`rtl/output_buffer.v`](rtl/output_buffer.v) | `output_buffer` | Captures all 16 results, reads out one row (4 x 32 bits) at a time |
| [`tb/tb_accelerator_top.v`](tb/tb_accelerator_top.v) | `tb_accelerator_top` | Self-checking testbench with a golden-model matrix multiply |

---

## Interface and timing

| Port | Dir | Width | Description |
|---|---|---|---|
| `clk`, `reset` | in | 1 | Clock, synchronous active-high reset |
| `load_inputs` | in | 1 | Write `in0..in3` as the next column of A |
| `load_weights` | in | 1 | Write `w0..w3` as the next row of B |
| `in0..in3` | in | 8 each | Column k of A (`in_i = A[i][k]`) |
| `w0..w3` | in | 8 each | Row k of B (`w_j = B[k][j]`) |
| `start` | in | 1 | One-cycle pulse to begin a multiply |
| `busy` / `done` | out | 1 | High while computing / one-cycle pulse when C is ready |
| `store_output` | in | 1 | Latch the 16 results into the output buffer |
| `out_row` | in | 2 | Selects which row of C appears on `result` |
| `result` | out | 128 | `result[32*j +: 32] = C[out_row][j]` |

**One multiply, step by step**

1. Assert `load_inputs` for 4 cycles (columns 0..3 of A) and `load_weights` for 4 cycles
   (rows 0..3 of B). They can run together or one after the other.
2. Pulse `start`. The controller streams k = 0..3 into the array for 4 cycles, then waits
   6 cycles for the last product to ripple to PE(3,3).
3. `done` pulses **10 cycles** after `start`.
4. Pulse `store_output`, then step `out_row` through 0..3 to read C.

Back-to-back multiplies work without a reset: `start` clears the accumulators.

---

## Running it in Vivado

Main flow: **Vivado** with its built-in simulator, xsim.

### Option 1: one command (batch)

From the repository folder, in a terminal where `vivado` is on the PATH
(on Windows, the "Vivado Tcl Shell" or "Vivado Command Prompt"):

```bash
vivado -mode batch -source vivado/run_sim.tcl
```

This creates the project, runs the behavioral simulation and prints the test results,
ending with `ALL TESTS PASSED: 54 tests, 864 element checks`.

### Option 2: Vivado GUI

1. Open Vivado. In the **Tcl Console** at the bottom, go to the repository folder and source the project script:
   ```tcl
   cd C:/path/to/systolic-array-4x4-verilog
   source vivado/create_project.tcl
   ```
   This creates `vivado/build/systolic_array_4x4.xpr` with `rtl/*.v` as design sources
   (top: `accelerator_top`) and the testbench as the simulation source (top: `tb_accelerator_top`).
2. In the Flow Navigator, click **SIMULATION > Run Simulation > Run Behavioral Simulation**.
3. The results appear in the **Tcl Console** tab. Add signals such as `uut/busy`, `uut/done`,
   `uut/SA/c_out` and `uut/result` to the waveform window to watch the wavefront move through the array.

The default part is an Artix-7 `xc7a35tcpg236-1` (Basys 3). For another board, pass its part:
`vivado -mode batch -source vivado/run_sim.tcl -tclargs xc7z020clg400-1`.
To synthesize, open the project and click **Run Synthesis**; the design top is `accelerator_top`.

### Without Vivado (Icarus Verilog)

The same testbench also runs on the free [Icarus Verilog](https://steveicarus.github.io/iverilog/)
simulator. This is what the GitHub Actions check uses, since Vivado can't run on GitHub's servers:

```bash
make sim        # or: iverilog -g2005 -Wall -o sim.out rtl/*.v tb/*.v && vvp sim.out
```

---

## Results

The testbench computes C = A x B itself and compares **every** element of the hardware result.

| Test | What it checks | Result |
|---|---|---|
| A x I | Multiply by identity returns A | PASS |
| Original example | Rank-1 matrices (row i of C = 4 x in_i x w_j) | PASS |
| All 255 | Largest possible sum, 4 x 255 x 255 = 260100, no overflow | PASS |
| Dense | A general non-symmetric matrix pair | PASS |
| Random x 50 | 50 random matrix pairs, back to back, no reset between runs | PASS |

```
PASS [A x I]
   C (DUT) for A x I:
          1        2        3        4
          5        6        7        8
          9       10       11       12
         13       14       15       16
PASS [original example]
   C (DUT) for original example:
          8       12       16       20
         16       24       32       40
         24       36       48       60
         32       48       64       80
PASS [all 255]
   C (DUT) for all 255:
     260100   260100   260100   260100
     ...
PASS [dense]
PASS [random]  (x 50)

==========================================================
 ALL TESTS PASSED: 54 tests, 864 element checks
==========================================================
```

The testbench was also checked against deliberately injected bugs (`done` one cycle
early, wrong skew depth) and it catches both.

---

## Design notes

- **Why a systolic array?** Each operand is read from memory once and then reused as it
  flows across a row or down a column, so 16 MACs run in parallel with only 8 values
  entering the array per cycle.
- **Why output-stationary?** Partial sums never move, so there are no wide data paths
  between PEs; only 8-bit operands travel.
- **Bit widths:** an 8x8 product is 16 bits, and a sum of 4 of them fits in 18 bits;
  the 32-bit accumulator leaves headroom for larger arrays or longer dot products.

The design history, including the bugs found and fixed in the first version
(missing PE module, broken column 3, missing input skew, runaway accumulators,
an output bus too narrow for 16 results), is in [docs/bug-fixes.md](docs/bug-fixes.md).

## Repository layout

```
rtl/        synthesizable Verilog
tb/         self-checking testbench
docs/       diagram and design history
vivado/     Tcl scripts: create the Vivado project, run the xsim simulation
Makefile    Icarus Verilog simulation (used by CI)
.github/    CI: runs the testbench on every push
```

## License

[MIT](LICENSE)
