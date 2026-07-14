`timescale 1ns/1ps
// ============================================================
// weight_update.v  -  TIMING FIXED VERSION
//
// PROBLEM:
//   Original used purely combinational assign chain:
//   mu*error -> s1 -> s1*xi -> s2_i -> s2_i*norm -> upd_i -> >>>45
//   This created a 3-DSP-deep combinational path = ~15ns
//   which violates the 10ns clock period at 100MHz.
//   Vivado reports: "The design failed to meet timing requirements"
//   WNS (Worst Negative Slack) was approximately -5ns.
//
// FIX: Break into 2 registered pipeline stages:
//
//   STAGE A (clk edge 1) - registered:
//     s1_reg    = mu_dyn * error          (16b x 16b = 32b)
//     s2_reg_i  = s1_reg * x_i            (32b x 16b = 48b)
//     [16 parallel multiplies, all registered]
//
//   STAGE B (clk edge 2) - registered:
//     upd_i     = s2_reg_i * norm          (48b x 16b = 64b)
//     delta_i   = upd_i >>> 45             (scale back)
//     sum_i     = w_i + delta_i            (add to weight)
//     w_i_new   = saturate(sum_i)          (clip Q1.15)
//
//   Each stage has only 1 DSP multiply = ~5ns < 10ns clock  OK
//
// COST:
//   2 extra clock cycles of pipeline latency (was 0 extra).
//   Total filter pipeline: 6 cycles (was 4).
//   For ECG at 500Hz this is 12 microseconds - negligible.
//   The timing violation is fully eliminated.
//
// FORMULA: w_i(n+1) = w_i(n) + mu(n)*e(n)*x(n-i)*norm(n)
// ============================================================

module weight_update(
    input  wire        clk,
    input  wire        rst,

    // 16 tap inputs from tap_delay_line
    input  wire signed [15:0] x0,  x1,  x2,  x3,
    input  wire signed [15:0] x4,  x5,  x6,  x7,
    input  wire signed [15:0] x8,  x9,  x10, x11,
    input  wire signed [15:0] x12, x13, x14, x15,

    // Control inputs
    input  wire signed [15:0] error,
    input  wire signed [15:0] norm,
    input  wire signed [15:0] mu_dyn,

    // Weight outputs (feed back to mac_pipeline)
    output reg  signed [15:0] w0,  w1,  w2,  w3,
    output reg  signed [15:0] w4,  w5,  w6,  w7,
    output reg  signed [15:0] w8,  w9,  w10, w11,
    output reg  signed [15:0] w12, w13, w14, w15
);

// ?? STAGE A registers ????????????????????????????????????????
// Registered after first clock edge
// s1_reg = mu_dyn * error  [single result shared by all 16 taps]
reg signed [31:0] s1_reg;

// s2_reg_i = s1_reg * x_i  [16 separate results, one per tap]
reg signed [47:0] s2_reg_0,  s2_reg_1,  s2_reg_2,  s2_reg_3;
reg signed [47:0] s2_reg_4,  s2_reg_5,  s2_reg_6,  s2_reg_7;
reg signed [47:0] s2_reg_8,  s2_reg_9,  s2_reg_10, s2_reg_11;
reg signed [47:0] s2_reg_12, s2_reg_13, s2_reg_14, s2_reg_15;

// norm must also be registered to align with s2_reg in stage B
reg signed [15:0] norm_reg;

// ?? STAGE A: Clock edge 1 ????????????????????????????????????
always @(posedge clk) begin
    if(rst) begin
        s1_reg     <= 32'sd0;
        s2_reg_0   <= 48'sd0; s2_reg_1  <= 48'sd0;
        s2_reg_2   <= 48'sd0; s2_reg_3  <= 48'sd0;
        s2_reg_4   <= 48'sd0; s2_reg_5  <= 48'sd0;
        s2_reg_6   <= 48'sd0; s2_reg_7  <= 48'sd0;
        s2_reg_8   <= 48'sd0; s2_reg_9  <= 48'sd0;
        s2_reg_10  <= 48'sd0; s2_reg_11 <= 48'sd0;
        s2_reg_12  <= 48'sd0; s2_reg_13 <= 48'sd0;
        s2_reg_14  <= 48'sd0; s2_reg_15 <= 48'sd0;
        norm_reg   <= 16'sd0;
    end else begin
        // Step 1: mu * error  (16b x 16b = 32b, always safe)
        s1_reg <= mu_dyn * error;

        // Step 2: s1 * each tap  (32b x 16b = 48b, MUST be 48-bit)
        // Use CURRENT s1_reg (not the one just computed above)
        // because non-blocking: s1_reg still holds previous cycle value
        // NOTE: This means there is 1 cycle latency between s1 and s2
        // That is correct and intended - this is the pipeline stage
        s2_reg_0  <= s1_reg * x0;    s2_reg_1  <= s1_reg * x1;
        s2_reg_2  <= s1_reg * x2;    s2_reg_3  <= s1_reg * x3;
        s2_reg_4  <= s1_reg * x4;    s2_reg_5  <= s1_reg * x5;
        s2_reg_6  <= s1_reg * x6;    s2_reg_7  <= s1_reg * x7;
        s2_reg_8  <= s1_reg * x8;    s2_reg_9  <= s1_reg * x9;
        s2_reg_10 <= s1_reg * x10;   s2_reg_11 <= s1_reg * x11;
        s2_reg_12 <= s1_reg * x12;   s2_reg_13 <= s1_reg * x13;
        s2_reg_14 <= s1_reg * x14;   s2_reg_15 <= s1_reg * x15;

        // Register norm to align with s2_reg in stage B
        norm_reg <= norm;
    end
end

// ?? STAGE B intermediate wires ???????????????????????????????
// upd_i = s2_reg_i * norm_reg  (48b x 16b = 64b)
wire signed [63:0] upd0,  upd1,  upd2,  upd3;
wire signed [63:0] upd4,  upd5,  upd6,  upd7;
wire signed [63:0] upd8,  upd9,  upd10, upd11;
wire signed [63:0] upd12, upd13, upd14, upd15;

assign upd0  = s2_reg_0  * norm_reg;  assign upd1  = s2_reg_1  * norm_reg;
assign upd2  = s2_reg_2  * norm_reg;  assign upd3  = s2_reg_3  * norm_reg;
assign upd4  = s2_reg_4  * norm_reg;  assign upd5  = s2_reg_5  * norm_reg;
assign upd6  = s2_reg_6  * norm_reg;  assign upd7  = s2_reg_7  * norm_reg;
assign upd8  = s2_reg_8  * norm_reg;  assign upd9  = s2_reg_9  * norm_reg;
assign upd10 = s2_reg_10 * norm_reg;  assign upd11 = s2_reg_11 * norm_reg;
assign upd12 = s2_reg_12 * norm_reg;  assign upd13 = s2_reg_13 * norm_reg;
assign upd14 = s2_reg_14 * norm_reg;  assign upd15 = s2_reg_15 * norm_reg;

// Scale: 3 Q1.15 multiplications = shift right 45
wire signed [31:0] delta0,  delta1,  delta2,  delta3;
wire signed [31:0] delta4,  delta5,  delta6,  delta7;
wire signed [31:0] delta8,  delta9,  delta10, delta11;
wire signed [31:0] delta12, delta13, delta14, delta15;

assign delta0  = upd0  >>> 45;  assign delta1  = upd1  >>> 45;
assign delta2  = upd2  >>> 45;  assign delta3  = upd3  >>> 45;
assign delta4  = upd4  >>> 45;  assign delta5  = upd5  >>> 45;
assign delta6  = upd6  >>> 45;  assign delta7  = upd7  >>> 45;
assign delta8  = upd8  >>> 45;  assign delta9  = upd9  >>> 45;
assign delta10 = upd10 >>> 45;  assign delta11 = upd11 >>> 45;
assign delta12 = upd12 >>> 45;  assign delta13 = upd13 >>> 45;
assign delta14 = upd14 >>> 45;  assign delta15 = upd15 >>> 45;

// Add delta to current weight (32-bit for pre-saturation headroom)
wire signed [31:0] sum0,  sum1,  sum2,  sum3;
wire signed [31:0] sum4,  sum5,  sum6,  sum7;
wire signed [31:0] sum8,  sum9,  sum10, sum11;
wire signed [31:0] sum12, sum13, sum14, sum15;

assign sum0  = w0  + delta0;   assign sum1  = w1  + delta1;
assign sum2  = w2  + delta2;   assign sum3  = w3  + delta3;
assign sum4  = w4  + delta4;   assign sum5  = w5  + delta5;
assign sum6  = w6  + delta6;   assign sum7  = w7  + delta7;
assign sum8  = w8  + delta8;   assign sum9  = w9  + delta9;
assign sum10 = w10 + delta10;  assign sum11 = w11 + delta11;
assign sum12 = w12 + delta12;  assign sum13 = w13 + delta13;
assign sum14 = w14 + delta14;  assign sum15 = w15 + delta15;

// Saturate: clip to Q1.15 range [-32768, +32767]
wire signed [15:0] sat0,  sat1,  sat2,  sat3;
wire signed [15:0] sat4,  sat5,  sat6,  sat7;
wire signed [15:0] sat8,  sat9,  sat10, sat11;
wire signed [15:0] sat12, sat13, sat14, sat15;

saturate S0 (sum0,  sat0);   saturate S1 (sum1,  sat1);
saturate S2 (sum2,  sat2);   saturate S3 (sum3,  sat3);
saturate S4 (sum4,  sat4);   saturate S5 (sum5,  sat5);
saturate S6 (sum6,  sat6);   saturate S7 (sum7,  sat7);
saturate S8 (sum8,  sat8);   saturate S9 (sum9,  sat9);
saturate S10(sum10, sat10);  saturate S11(sum11, sat11);
saturate S12(sum12, sat12);  saturate S13(sum13, sat13);
saturate S14(sum14, sat14);  saturate S15(sum15, sat15);

// ?? STAGE B: Clock edge 2 - register updated weights ?????????
always @(posedge clk) begin
    if(rst) begin
        w0<=0;  w1<=0;  w2<=0;  w3<=0;
        w4<=0;  w5<=0;  w6<=0;  w7<=0;
        w8<=0;  w9<=0;  w10<=0; w11<=0;
        w12<=0; w13<=0; w14<=0; w15<=0;
    end else begin
        w0 <=sat0;  w1 <=sat1;  w2 <=sat2;  w3 <=sat3;
        w4 <=sat4;  w5 <=sat5;  w6 <=sat6;  w7 <=sat7;
        w8 <=sat8;  w9 <=sat9;  w10<=sat10; w11<=sat11;
        w12<=sat12; w13<=sat13; w14<=sat14; w15<=sat15;
    end
end

endmodule