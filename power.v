`timescale 1ns/1ps
// ============================================================
// power_block.v  -  v6: MAXIMUM PIPELINE DEPTH
//
// ANALYSIS OF PERSISTENT VIOLATION:
//   Even with use_dsp=no and 3-stage pipeline, the path
//   from DSP48 output (s0..s15) through the adder tree to
//   the psum register still exceeds 20ns because:
//   - DSP48 P output latency: ~2.4ns
//   - 32-bit CARRY4 adder (4 values): ~4.4ns
//   - Routing + clock path: ~6ns
//   - TOTAL: ~13ns data path + 5ns clock = 18ns arrival
//   - Required: 15ns -> slack = -3ns still negative
//
// DEFINITIVE FIX: One MORE pipeline stage between Stage1 and
//   the first addition. Let DSP48 outputs settle in registers
//   BEFORE any addition occurs.
//
//   Stage 1 : square all 16 taps (DSP48) -> s0..s15 registered
//   Stage 1b: register s0..s15 again (adds 1 cycle buffer)
//             This allows the DSP48 P output to fully settle.
//   Stage 2a: compute 4 partial sums from registered values
//   Stage 2b: final sum + scale + delta -> power
//
// TOTAL: 4 pipeline stages (was 3)
// All arithmetic now starts from clean registered values.
// No path crosses a DSP48 output AND an adder in same cycle.
//
// Also: (* use_dsp="no" *) on ALL sum registers to prevent
//       any cascade topology.
// ============================================================

module power_block(
    input  wire        clk,
    input  wire        rst,
    input  wire signed [15:0] x0,  x1,  x2,  x3,
    input  wire signed [15:0] x4,  x5,  x6,  x7,
    input  wire signed [15:0] x8,  x9,  x10, x11,
    input  wire signed [15:0] x12, x13, x14, x15,
    output reg  signed [15:0] power
);

// Stage 1: DSP48 multiplier outputs (squarers)
reg signed [31:0] s0,  s1,  s2,  s3;
reg signed [31:0] s4,  s5,  s6,  s7;
reg signed [31:0] s8,  s9,  s10, s11;
reg signed [31:0] s12, s13, s14, s15;

// Stage 1b: Extra register stage to isolate DSP48 outputs
// Path: DSP48_P -> register (short, ~3ns) -> next stage
(* use_dsp = "no" *) reg signed [31:0] r0,  r1,  r2,  r3;
(* use_dsp = "no" *) reg signed [31:0] r4,  r5,  r6,  r7;
(* use_dsp = "no" *) reg signed [31:0] r8,  r9,  r10, r11;
(* use_dsp = "no" *) reg signed [31:0] r12, r13, r14, r15;

// Stage 2a: Partial sums (LUT adders from registered values)
(* use_dsp = "no" *) reg signed [33:0] psum0, psum1;
(* use_dsp = "no" *) reg signed [33:0] psum2, psum3;

// Stage 2b: Final sum + shift + delta
(* use_dsp = "no" *) reg signed [35:0] total;

// ?? Stage 1: Square each tap (DSP48) ????????????????????????
always @(posedge clk) begin
    if(rst) begin
        s0<=0;  s1<=0;  s2<=0;  s3<=0;
        s4<=0;  s5<=0;  s6<=0;  s7<=0;
        s8<=0;  s9<=0;  s10<=0; s11<=0;
        s12<=0; s13<=0; s14<=0; s15<=0;
    end else begin
        s0  <= x0 *x0;    s1  <= x1 *x1;
        s2  <= x2 *x2;    s3  <= x3 *x3;
        s4  <= x4 *x4;    s5  <= x5 *x5;
        s6  <= x6 *x6;    s7  <= x7 *x7;
        s8  <= x8 *x8;    s9  <= x9 *x9;
        s10 <= x10*x10;   s11 <= x11*x11;
        s12 <= x12*x12;   s13 <= x13*x13;
        s14 <= x14*x14;   s15 <= x15*x15;
    end
end

// ?? Stage 1b: Re-register DSP outputs (breaks DSP->adder path)
always @(posedge clk) begin
    if(rst) begin
        r0<=0;  r1<=0;  r2<=0;  r3<=0;
        r4<=0;  r5<=0;  r6<=0;  r7<=0;
        r8<=0;  r9<=0;  r10<=0; r11<=0;
        r12<=0; r13<=0; r14<=0; r15<=0;
    end else begin
        r0<=s0;   r1<=s1;   r2<=s2;   r3<=s3;
        r4<=s4;   r5<=s5;   r6<=s6;   r7<=s7;
        r8<=s8;   r9<=s9;   r10<=s10; r11<=s11;
        r12<=s12; r13<=s13; r14<=s14; r15<=s15;
    end
end

// ?? Stage 2a: 4 partial sums from registered values ?????????
// Source registers (r0..r15) are simple flip-flops, not DSP48.
// LUT CARRY4 adder: ~0.5ns/stage, 32-bit = ~4ns total.
// With 25MHz (40ns period): 4ns << 40ns  perfectly safe.
always @(posedge clk) begin
    if(rst) begin
        psum0<=0; psum1<=0;
        psum2<=0; psum3<=0;
    end else begin
        psum0 <= r0  + r1  + r2  + r3;
        psum1 <= r4  + r5  + r6  + r7;
        psum2 <= r8  + r9  + r10 + r11;
        psum3 <= r12 + r13 + r14 + r15;
    end
end

// ?? Stage 2b: Final 4-way sum + Q1.15 scale + delta ?????????
always @(posedge clk) begin
    if(rst) begin
        total <= 36'sd0;
        power <= 16'sd0;
    end else begin
        total = psum0 + psum1 + psum2 + psum3;
        power <= total[30:15] + 16'd50;
    end
end

endmodule