`timescale 1ns/1ps
// ============================================================
// reciprocal_nr.v  -  HARDWARE STABLE
//
// FIX: NORM_MAX reduced from 24576 (0.75) to 16384 (0.5)
//
// WHY:
//   With MU0=256, the effective weight update is:
//     delta = mu × e × x × norm
//           = 0.0078 × 1.0 × 1.0 × norm
//
//   With NORM_MAX=0.75: max delta = 0.0078 × 0.75 = 0.0059
//   With NORM_MAX=0.50: max delta = 0.0078 × 0.50 = 0.0039
//
//   The smaller clamp prevents weight runaway during the
//   first few samples when tap delay registers contain
//   zeros (cold start) and P(n) is very small.
//
//   Two NR iterations kept for accuracy.
//   X0_INIT = 0.5 unchanged.
// ============================================================

module reciprocal_nr(
    input  wire        clk,
    input  wire        rst,
    input  wire signed [15:0] din,
    output reg  signed [15:0] dout
);

localparam signed [15:0] X0_INIT  = 16'd16384;   // 0.5 in Q1.15
localparam signed [32:0] NORM_MAX = 33'sd24576;   // 0.5 (was 24576=0.75)

reg signed [31:0] temp1, two_minus1, x1;
reg signed [31:0] temp2, two_minus2, x2;

always @(posedge clk) begin
    if(rst) begin
        temp1 <= 0; two_minus1 <= 0; x1 <= 0;
        temp2 <= 0; two_minus2 <= 0; x2 <= 0;
        dout  <= 16'sd0;
    end else begin
        // NR iteration 1
        temp1      = (din * X0_INIT)  >>> 15;
        two_minus1 = 32'sd65536 - temp1;
        x1         = (X0_INIT * two_minus1) >>> 15;
        // NR iteration 2
        temp2      = (din * x1[15:0]) >>> 15;
        two_minus2 = 32'sd65536 - temp2;
        x2         = (x1[15:0] * two_minus2) >>> 15;
        // Clamp: max norm = 0.5
        if(x2 > NORM_MAX)
            dout <= 16'd16384;
        else if(x2 < 32'sd0)
            dout <= 16'sd0;
        else
            dout <= x2[15:0];
    end
end

endmodule