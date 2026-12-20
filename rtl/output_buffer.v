`timescale 1ns / 1ps
// Output buffer: captures all 16 results on load, then presents one row
// of C (4 x 32-bit) selected by row_sel.
module output_buffer (
    input              clk,
    input              reset,
    input              load,
    input      [511:0] systolic_out,
    input      [1:0]   row_sel,
    output     [127:0] output_data
);
reg [511:0] c_reg;
always @(posedge clk) begin
    if (reset)
        c_reg <= 512'd0;
    else if (load)
        c_reg <= systolic_out;
end
assign output_data = c_reg[row_sel*128 +: 128];
endmodule
