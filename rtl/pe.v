`timescale 1ns / 1ps
// Processing element: output-stationary MAC.
// a moves left->right, b moves top->bottom, each through one register.
module PE (
    input             clk,
    input             reset,
    input             clear,      // zero the accumulator before a new matrix
    input      [7:0]  a_in,
    input      [7:0]  b_in,
    output reg [7:0]  a_out,
    output reg [7:0]  b_out,
    output reg [31:0] acc
);
always @(posedge clk) begin
    if (reset || clear) begin
        a_out <= 8'd0;
        b_out <= 8'd0;
        acc   <= 32'd0;
    end else begin
        a_out <= a_in;
        b_out <= b_in;
        acc   <= acc + a_in * b_in;   // 8x8 -> 16 bit product, 32 bit accumulate
    end
end
endmodule
