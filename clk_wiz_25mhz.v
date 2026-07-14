`timescale 1ns/1ps
// ============================================================
// clk_wiz_25mhz.v  -  Clock Divider: 100 MHz ? 25 MHz
//
// WHY THIS IS NEEDED:
//   The Basys3 oscillator provides 100 MHz on pin W5.
//   Our design has DSP48 cascade paths that take ~22 ns.
//   At 100 MHz (10 ns period), these paths violate timing.
//   On real hardware this causes wrong register captures
//   and weight saturation ? SNR degrades to negative values.
//
//   This module uses the Artix-7 MMCM (Mixed-Mode Clock
//   Manager) to divide the 100 MHz input to exactly 25 MHz.
//   At 25 MHz (40 ns period), all paths have plenty of margin.
//   The design ACTUALLY runs at 25 MHz - not just analysed at it.
//
// IMPLEMENTATION:
//   Uses MMCME2_BASE primitive (built into Artix-7).
//   Input:  CLKIN1  = 100 MHz from oscillator
//   Output: CLKOUT0 = 25 MHz to design
//   CLKFBOUT feeds back to CLKFBIN (standard MMCM loop).
//
// MMCM PARAMETERS for 100 MHz ? 25 MHz:
//   CLKFBOUT_MULT_F = 8.0    (VCO = 100 × 8 = 800 MHz)
//   CLKOUT0_DIVIDE_F = 32.0  (Output = 800 / 32 = 25 MHz)
//   DIVCLK_DIVIDE = 1
//   VCO = 800 MHz - within Artix-7 range [600, 1200] MHz ?
// ============================================================

module clk_wiz_25mhz(
    input  wire clk_in,     // 100 MHz from Basys3 oscillator
    input  wire reset,      // active-high reset
    output wire clk_out,    // 25 MHz to rest of design
    output wire locked      // HIGH when clock is stable
);

wire clk_fb;        // MMCM feedback loop wire
wire clk_25_unbuf;  // raw 25 MHz before BUFG

// ?? MMCM Primitive ???????????????????????????????????????????
MMCME2_BASE #(
    .BANDWIDTH          ("OPTIMIZED"),
    .CLKFBOUT_MULT_F    (8.0),      // VCO = 100 × 8 = 800 MHz
    .CLKFBOUT_PHASE     (0.0),
    .CLKIN1_PERIOD      (10.0),     // 100 MHz input = 10 ns
    .CLKOUT0_DIVIDE_F   (32.0),     // 800 / 32 = 25 MHz
    .CLKOUT0_DUTY_CYCLE (0.5),
    .CLKOUT0_PHASE      (0.0),
    .DIVCLK_DIVIDE      (1),
    .REF_JITTER1        (0.01),
    .STARTUP_WAIT       ("FALSE")
) MMCM_inst (
    .CLKIN1    (clk_in),
    .CLKFBIN   (clk_fb),
    .RST       (reset),
    .PWRDWN    (1'b0),
    .CLKOUT0   (clk_25_unbuf),
    .CLKOUT0B  (),
    .CLKOUT1   (), .CLKOUT1B  (),
    .CLKOUT2   (), .CLKOUT2B  (),
    .CLKOUT3   (), .CLKOUT3B  (),
    .CLKOUT4   (), .CLKOUT5   (), .CLKOUT6   (),
    .CLKFBOUT  (clk_fb),
    .CLKFBOUTB (),
    .LOCKED    (locked)
);

// ?? BUFG: Global clock buffer for 25 MHz output ??????????????
// BUFG drives the clock tree - necessary for all sequential logic
BUFG bufg_25mhz (
    .I (clk_25_unbuf),
    .O (clk_out)
);

endmodule