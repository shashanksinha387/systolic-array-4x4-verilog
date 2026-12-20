`timescale 1ns / 1ps
// Weight buffer: holds matrix B (4x4, 8-bit).
// Each load cycle writes one ROW k of B: w_j -> B[k][j].
// Read port returns row rd_k packed as {B[k][3],B[k][2],B[k][1],B[k][0]}.
module weight_buffer (
    input             clk,
    input             reset,
    input             load,
    input             clr_ptr,
    input      [7:0]  w0, w1, w2, w3,
    input      [1:0]  rd_k,
    output     [31:0] weight_bus
);
reg [7:0] B [0:3][0:3];   // B[row][col]
reg [1:0] wr_k;
integer i, j;
always @(posedge clk) begin
    if (reset) begin
        wr_k <= 2'd0;
        for (i = 0; i < 4; i = i + 1)
            for (j = 0; j < 4; j = j + 1)
                B[i][j] <= 8'd0;
    end else if (clr_ptr) begin
        wr_k <= 2'd0;
    end else if (load) begin
        B[wr_k][0] <= w0;
        B[wr_k][1] <= w1;
        B[wr_k][2] <= w2;
        B[wr_k][3] <= w3;
        wr_k <= wr_k + 2'd1;
    end
end
assign weight_bus = {B[rd_k][3], B[rd_k][2], B[rd_k][1], B[rd_k][0]};
endmodule
