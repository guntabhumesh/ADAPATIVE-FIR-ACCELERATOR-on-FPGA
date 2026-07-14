`timescale 1ns/1ps
// ============================================================
// mac_pipeline.v  -  v6: Extra Register Stage
//
// Same fix as power_block: add Stage 1b to re-register the
// DSP48 multiply outputs before the adder tree.
// This breaks the critical path:
//   DSP48_CLK -> P_output -> [crossing clock boundary] ->
//   adder -> sum_register
//
// STAGES:
//   Stage 1 : 16 multiplications (DSP48) -> m0..m15
//   Stage 1b: re-register m0..m15        -> mr0..mr15
//   Stage 2 : sum 16 registered products -> y (LUT adder)
//
// (* use_dsp="no" *) on sum prevents cascade re-introduction.
// ============================================================

module mac_pipeline(
    input  wire        clk,
    input  wire        rst,
    input  wire signed [15:0] x0,  x1,  x2,  x3,
    input  wire signed [15:0] x4,  x5,  x6,  x7,
    input  wire signed [15:0] x8,  x9,  x10, x11,
    input  wire signed [15:0] x12, x13, x14, x15,
    input  wire signed [15:0] w0,  w1,  w2,  w3,
    input  wire signed [15:0] w4,  w5,  w6,  w7,
    input  wire signed [15:0] w8,  w9,  w10, w11,
    input  wire signed [15:0] w12, w13, w14, w15,
    output reg  signed [15:0] y
);

// Stage 1: DSP48 multiply outputs
reg signed [31:0] m0,  m1,  m2,  m3;
reg signed [31:0] m4,  m5,  m6,  m7;
reg signed [31:0] m8,  m9,  m10, m11;
reg signed [31:0] m12, m13, m14, m15;

// Stage 1b: Re-registered (isolates DSP48 outputs from adder)
(* use_dsp = "no" *) reg signed [31:0] mr0,  mr1,  mr2,  mr3;
(* use_dsp = "no" *) reg signed [31:0] mr4,  mr5,  mr6,  mr7;
(* use_dsp = "no" *) reg signed [31:0] mr8,  mr9,  mr10, mr11;
(* use_dsp = "no" *) reg signed [31:0] mr12, mr13, mr14, mr15;

// Stage 2: Sum register (LUT adder, not DSP cascade)
(* use_dsp = "no" *) reg signed [31:0] sum;

// Stage 1: Parallel multiplications (DSP48)
always @(posedge clk) begin
    if(rst) begin
        m0<=0;  m1<=0;  m2<=0;  m3<=0;
        m4<=0;  m5<=0;  m6<=0;  m7<=0;
        m8<=0;  m9<=0;  m10<=0; m11<=0;
        m12<=0; m13<=0; m14<=0; m15<=0;
    end else begin
        m0  <= x0 *w0;    m1  <= x1 *w1;
        m2  <= x2 *w2;    m3  <= x3 *w3;
        m4  <= x4 *w4;    m5  <= x5 *w5;
        m6  <= x6 *w6;    m7  <= x7 *w7;
        m8  <= x8 *w8;    m9  <= x9 *w9;
        m10 <= x10*w10;   m11 <= x11*w11;
        m12 <= x12*w12;   m13 <= x13*w13;
        m14 <= x14*w14;   m15 <= x15*w15;
    end
end

// Stage 1b: Re-register DSP outputs
always @(posedge clk) begin
    if(rst) begin
        mr0<=0;  mr1<=0;  mr2<=0;  mr3<=0;
        mr4<=0;  mr5<=0;  mr6<=0;  mr7<=0;
        mr8<=0;  mr9<=0;  mr10<=0; mr11<=0;
        mr12<=0; mr13<=0; mr14<=0; mr15<=0;
    end else begin
        mr0<=m0;   mr1<=m1;   mr2<=m2;   mr3<=m3;
        mr4<=m4;   mr5<=m5;   mr6<=m6;   mr7<=m7;
        mr8<=m8;   mr9<=m9;   mr10<=m10; mr11<=m11;
        mr12<=m12; mr13<=m13; mr14<=m14; mr15<=m15;
    end
end

// Stage 2: Sum (LUT CARRY4 adder from clean registers)
always @(posedge clk) begin
    if(rst) begin
        y <= 16'sd0;
    end else begin
        sum = mr0  + mr1  + mr2  + mr3
            + mr4  + mr5  + mr6  + mr7
            + mr8  + mr9  + mr10 + mr11
            + mr12 + mr13 + mr14 + mr15;
        y <= sum >>> 15;
    end
end

endmodule