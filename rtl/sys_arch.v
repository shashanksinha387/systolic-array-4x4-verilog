`timescale 1ns / 1ps
// 4x4 output-stationary systolic array.
// a_in : 4 bytes, one per row (already skewed by the caller)
// b_in : 4 bytes, one per column (already skewed by the caller)
// c_out: 16 x 32-bit accumulators, C[i][j] at c_out[(i*4+j)*32 +: 32]
module sys_arch (
    input          clk,
    input          reset,
    input          clear,
    input  [31:0]  a_in,
    input  [31:0]  b_in,
    output [511:0] c_out
);
// a_w[i][j] = a entering PE(i,j); column 4 is the unused right edge
// b_w[i][j] = b entering PE(i,j); row 4 is the unused bottom edge
wire [7:0] a_w [0:3][0:4];
wire [7:0] b_w [0:4][0:3];

genvar i, j;
generate
    for (i = 0; i < 4; i = i + 1) begin : g_left
        assign a_w[i][0] = a_in[i*8 +: 8];
    end
    for (j = 0; j < 4; j = j + 1) begin : g_top
        assign b_w[0][j] = b_in[j*8 +: 8];
    end
    for (i = 0; i < 4; i = i + 1) begin : g_row
        for (j = 0; j < 4; j = j + 1) begin : g_col
            PE pe (
                .clk  (clk),
                .reset(reset),
                .clear(clear),
                .a_in (a_w[i][j]),
                .b_in (b_w[i][j]),
                .a_out(a_w[i][j+1]),
                .b_out(b_w[i+1][j]),
                .acc  (c_out[(i*4+j)*32 +: 32])
            );
        end
    end
endgenerate
endmodule
