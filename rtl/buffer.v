`timescale 1ns / 1ps
// Input buffer: holds matrix A (4x4, 8-bit).
// Each load cycle writes one COLUMN k of A: in_i -> A[i][k].
// Read port returns column rd_k packed as {A[3][k],A[2][k],A[1][k],A[0][k]}.
module buffer (
    input             clk,
    input             reset,
    input             load,
    input             clr_ptr,     // restart writing at column 0
    input      [7:0]  in0, in1, in2, in3,
    input      [1:0]  rd_k,
    output     [31:0] input_bus
);
reg [7:0] A [0:3][0:3];   // A[row][col]
reg [1:0] wr_k;
integer i, j;
always @(posedge clk) begin
    if (reset) begin
        wr_k <= 2'd0;
        for (i = 0; i < 4; i = i + 1)
            for (j = 0; j < 4; j = j + 1)
                A[i][j] <= 8'd0;
    end else if (clr_ptr) begin
        wr_k <= 2'd0;
    end else if (load) begin
        A[0][wr_k] <= in0;
        A[1][wr_k] <= in1;
        A[2][wr_k] <= in2;
        A[3][wr_k] <= in3;
        wr_k <= wr_k + 2'd1;
    end
end
assign input_bus = {A[3][rd_k], A[2][rd_k], A[1][rd_k], A[0][rd_k]};
endmodule
