`timescale 1ns / 1ps
// 4x4 systolic matrix multiply accelerator: C = A x B (8-bit unsigned in, 32-bit out)
//
// Usage:
//   1. Pulse reset.
//   2. load_inputs  for 4 cycles: cycle k drives column k of A on in0..in3 (in_i = A[i][k]).
//      load_weights for 4 cycles: cycle k drives row k of B on w0..w3     (w_j = B[k][j]).
//      (Inputs and weights may be loaded together or one after the other.)
//   3. Pulse start for one cycle. busy goes high; done pulses when C is ready.
//   4. Pulse store_output to capture C. Read row r by setting out_row = r:
//      result[32*j +: 32] = C[r][j].
module accelerator_top (
    input          clk,
    input          reset,

    input          load_inputs,
    input          load_weights,
    input          start,
    input          store_output,
    input  [1:0]   out_row,

    input  [7:0]   in0, in1, in2, in3,
    input  [7:0]   w0,  w1,  w2,  w3,

    output reg     busy,
    output reg     done,
    output [127:0] result
);

// ---------------- controller ----------------
// Feed k = 0..3 for 4 cycles, then let the wavefront drain.
// The last product A[3][3]*B[3][3] reaches PE(3,3) 3 (skew) + 3 (hops)
// cycles after it is fed, so C is final 4 + 6 = 10 cycles after start.
localparam LAST_CYCLE = 4'd10;
reg  [3:0] cnt;
wire       feed  = busy && (cnt < 4'd4);
wire [1:0] rd_k  = cnt[1:0];

always @(posedge clk) begin
    if (reset) begin
        busy <= 1'b0;
        done <= 1'b0;
        cnt  <= 4'd0;
    end else begin
        done <= 1'b0;
        if (start && !busy) begin
            busy <= 1'b1;
            cnt  <= 4'd0;
        end else if (busy) begin
            if (cnt == LAST_CYCLE - 1) begin
                busy <= 1'b0;
                done <= 1'b1;
            end
            cnt <= cnt + 4'd1;
        end
    end
end

// clear accumulators when a new run starts
wire clear_acc = start && !busy;

// ---------------- buffers ----------------
wire [31:0] input_bus, weight_bus;

buffer IB (
    .clk(clk), .reset(reset), .load(load_inputs), .clr_ptr(done),
    .in0(in0), .in1(in1), .in2(in2), .in3(in3),
    .rd_k(rd_k), .input_bus(input_bus)
);

weight_buffer WB (
    .clk(clk), .reset(reset), .load(load_weights), .clr_ptr(done),
    .w0(w0), .w1(w1), .w2(w2), .w3(w3),
    .rd_k(rd_k), .weight_bus(weight_bus)
);

// ---------------- input skew ----------------
// Row i of A is delayed by i cycles, column j of B by j cycles, so
// A[i][k] and B[k][j] meet in PE(i,j) on the same cycle. Zeros when idle.
wire [31:0] a_feed = feed ? input_bus  : 32'd0;
wire [31:0] b_feed = feed ? weight_bus : 32'd0;

reg [7:0] a1_d1;
reg [7:0] a2_d1, a2_d2;
reg [7:0] a3_d1, a3_d2, a3_d3;
reg [7:0] b1_d1;
reg [7:0] b2_d1, b2_d2;
reg [7:0] b3_d1, b3_d2, b3_d3;

always @(posedge clk) begin
    if (reset) begin
        a1_d1 <= 0; a2_d1 <= 0; a2_d2 <= 0; a3_d1 <= 0; a3_d2 <= 0; a3_d3 <= 0;
        b1_d1 <= 0; b2_d1 <= 0; b2_d2 <= 0; b3_d1 <= 0; b3_d2 <= 0; b3_d3 <= 0;
    end else begin
        a1_d1 <= a_feed[15:8];
        a2_d1 <= a_feed[23:16]; a2_d2 <= a2_d1;
        a3_d1 <= a_feed[31:24]; a3_d2 <= a3_d1; a3_d3 <= a3_d2;
        b1_d1 <= b_feed[15:8];
        b2_d1 <= b_feed[23:16]; b2_d2 <= b2_d1;
        b3_d1 <= b_feed[31:24]; b3_d2 <= b3_d1; b3_d3 <= b3_d2;
    end
end

wire [31:0] a_skewed = {a3_d3, a2_d2, a1_d1, a_feed[7:0]};
wire [31:0] b_skewed = {b3_d3, b2_d2, b1_d1, b_feed[7:0]};

// ---------------- array ----------------
wire [511:0] systolic_out;

sys_arch SA (
    .clk(clk), .reset(reset), .clear(clear_acc),
    .a_in(a_skewed), .b_in(b_skewed),
    .c_out(systolic_out)
);

// ---------------- output buffer ----------------
output_buffer OB (
    .clk(clk), .reset(reset), .load(store_output),
    .systolic_out(systolic_out), .row_sel(out_row),
    .output_data(result)
);

endmodule
