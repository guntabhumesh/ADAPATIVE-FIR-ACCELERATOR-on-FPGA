`timescale 1ns/1ps
// ============================================================
// denlms_top.v  -  v6
//
// Pipeline depth updated for v6 extra register stages:
//   tap_delay_line : 1 cycle
//   mac_pipeline   : 3 cycles (stage1 + stage1b + stage2)
//   weight_update  : 2 cycles (stageA + stageB)
//
// MAC now takes 3 cycles (added re-register stage 1b).
// d_in must be delayed 3 cycles to align with y(n).
//
// Note: weight_update reads x_i and error from current cycle.
// MAC output y appears 3 cycles after input x.
// error = d_in_delayed - y  must use d_in delayed 3 cycles.
// ============================================================

module denlms_top(
    input  wire        clk,
    input  wire        rst,
    input  wire signed [15:0] x_in,
    input  wire signed [15:0] d_in,
    output wire signed [15:0] y_out
);

wire signed [15:0] x0,  x1,  x2,  x3,
                   x4,  x5,  x6,  x7,
                   x8,  x9,  x10, x11,
                   x12, x13, x14, x15;

wire signed [15:0] w0,  w1,  w2,  w3,
                   w4,  w5,  w6,  w7,
                   w8,  w9,  w10, w11,
                   w12, w13, w14, w15;

wire signed [15:0] y;
wire signed [15:0] error;
wire signed [15:0] power;
wire signed [15:0] norm;
wire signed [15:0] mu_dyn;

// d_in pipeline: 3 cycles (MAC now has 3-stage pipeline)
reg signed [15:0] d_d1, d_d2, d_d3;

always @(posedge clk) begin
    if(rst) begin
        d_d1 <= 16'sd0;
        d_d2 <= 16'sd0;
        d_d3 <= 16'sd0;
    end else begin
        d_d1 <= d_in;
        d_d2 <= d_d1;
        d_d3 <= d_d2;   // aligned with y(n)
    end
end

assign y_out = y;
assign error = d_d3 - y;   // d delayed 3 cycles = MAC latency

tap_delay_line TDL(
    .clk(clk), .rst(rst), .x_in(x_in),
    .x0(x0),   .x1(x1),   .x2(x2),   .x3(x3),
    .x4(x4),   .x5(x5),   .x6(x6),   .x7(x7),
    .x8(x8),   .x9(x9),   .x10(x10), .x11(x11),
    .x12(x12), .x13(x13), .x14(x14), .x15(x15)
);

mac_pipeline MAC(
    .clk(clk), .rst(rst),
    .x0(x0),   .x1(x1),   .x2(x2),   .x3(x3),
    .x4(x4),   .x5(x5),   .x6(x6),   .x7(x7),
    .x8(x8),   .x9(x9),   .x10(x10), .x11(x11),
    .x12(x12), .x13(x13), .x14(x14), .x15(x15),
    .w0(w0),   .w1(w1),   .w2(w2),   .w3(w3),
    .w4(w4),   .w5(w5),   .w6(w6),   .w7(w7),
    .w8(w8),   .w9(w9),   .w10(w10), .w11(w11),
    .w12(w12), .w13(w13), .w14(w14), .w15(w15),
    .y(y)
);

power_block PB(
    .clk(clk), .rst(rst),
    .x0(x0),   .x1(x1),   .x2(x2),   .x3(x3),
    .x4(x4),   .x5(x5),   .x6(x6),   .x7(x7),
    .x8(x8),   .x9(x9),   .x10(x10), .x11(x11),
    .x12(x12), .x13(x13), .x14(x14), .x15(x15),
    .power(power)
);

reciprocal_nr REC(
    .clk(clk), .rst(rst),
    .din(power), .dout(norm)
);

dynamic_mu DM(
    .clk(clk), .rst(rst),
    .error(error), .mu_dyn(mu_dyn)
);

weight_update WU(
    .clk(clk), .rst(rst),
    .x0(x0),   .x1(x1),   .x2(x2),   .x3(x3),
    .x4(x4),   .x5(x5),   .x6(x6),   .x7(x7),
    .x8(x8),   .x9(x9),   .x10(x10), .x11(x11),
    .x12(x12), .x13(x13), .x14(x14), .x15(x15),
    .error(error), .norm(norm), .mu_dyn(mu_dyn),
    .w0(w0),   .w1(w1),   .w2(w2),   .w3(w3),
    .w4(w4),   .w5(w5),   .w6(w6),   .w7(w7),
    .w8(w8),   .w9(w9),   .w10(w10), .w11(w11),
    .w12(w12), .w13(w13), .w14(w14), .w15(w15)
);

endmodule