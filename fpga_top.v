`timescale 1ns/1ps
// ============================================================
// fpga_top.v  -  FINAL CORRECT VERSION WITH MMCM
//
// PROBLEM SOLVED:
//   Previous versions used XDC period=40ns for timing analysis
//   but hardware still ran at 100 MHz. DSP48 paths (~22 ns)
//   violated real 10 ns budget ? wrong values captured ?
//   weight saturation ? SNR = -4 dB on hardware.
//
// SOLUTION:
//   MMCM divides 100 MHz ? 25 MHz ACTUALLY on silicon.
//   Design now truly runs at 25 MHz (40 ns per cycle).
//   All DSP48 paths (22 ns max) pass with +18 ns margin.
//   Timing violations are physically impossible.
//
// UART at 25 MHz:
//   CLKS_PER_BIT = 25,000,000 / 115,200 = 217
//
// LOCK BEHAVIOUR:
//   MMCM takes ~100 µs to lock after power-on.
//   Design held in reset until locked = safe startup.
// ============================================================

module fpga_top(
    input  wire clk,          // 100 MHz Basys3 oscillator (W5)
    input  wire rst,          // BTNC centre button (U18)
    input  wire uart_rx,      // USB-UART RX (B18)
    output wire uart_tx,      // USB-UART TX (A18)
    output wire [3:0] led
);

// ?? CLKS_PER_BIT for 25 MHz actual clock ?????????????????????
// 25,000,000 / 115,200 = 217.01 ? 217
localparam CLKS_PER_BIT = 217;

// ?? MMCM: 100 MHz ? 25 MHz ???????????????????????????????????
wire clk_25;       // actual 25 MHz clock used by everything
wire mmcm_locked;  // HIGH when MMCM output is stable

clk_wiz_25mhz CLK_DIV(
    .clk_in  (clk),          // 100 MHz in
    .reset   (rst),           // reset MMCM on button press
    .clk_out (clk_25),        // 25 MHz out
    .locked  (mmcm_locked)    // stable flag
);

// ?? Internal reset: hold until MMCM locks ????????????????????
// Also applies 255-cycle startup reset after lock.
reg [7:0]  rst_cnt;
reg        rst_int;

always @(posedge clk_25 or negedge mmcm_locked) begin
    if(!mmcm_locked) begin
        // MMCM not locked ? keep everything in reset
        rst_cnt <= 8'd0;
        rst_int <= 1'b1;
    end else if(rst) begin
        // Manual button press ? re-trigger reset sequence
        rst_cnt <= 8'd0;
        rst_int <= 1'b1;
    end else if(rst_cnt < 8'd255) begin
        // Count up to 255 cycles after lock
        rst_cnt <= rst_cnt + 8'd1;
        rst_int <= 1'b1;
    end else begin
        // 255 cycles elapsed ? release reset
        rst_int <= 1'b0;
    end
end

// ?? UART Receiver (clocked by 25 MHz) ????????????????????????
wire       rx_valid;
wire [7:0] rx_byte;

uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) URXD(
    .clk      (clk_25),
    .rst      (rst_int),
    .rx_serial(uart_rx),
    .rx_valid (rx_valid),
    .rx_byte  (rx_byte)
);

// ?? Packet assembler: 4 bytes ? x_in + d_in ??????????????????
reg [7:0]  rx_buf[0:2];
reg [1:0]  rx_cnt;
reg        sample_valid;
reg signed [15:0] x_in_reg;
reg signed [15:0] d_in_reg;

always @(posedge clk_25) begin
    if(rst_int) begin
        rx_cnt       <= 2'd0;
        sample_valid <= 1'b0;
        x_in_reg     <= 16'sd0;
        d_in_reg     <= 16'sd0;
    end else begin
        sample_valid <= 1'b0;
        if(rx_valid) begin
            case(rx_cnt)
                2'd0: rx_buf[0] <= rx_byte;
                2'd1: rx_buf[1] <= rx_byte;
                2'd2: rx_buf[2] <= rx_byte;
                2'd3: begin
                    x_in_reg     <= {rx_buf[0], rx_buf[1]};
                    d_in_reg     <= {rx_buf[2], rx_byte};
                    sample_valid <= 1'b1;
                end
            endcase
            rx_cnt <= (rx_cnt == 2'd3) ? 2'd0 : rx_cnt + 2'd1;
        end
    end
end

// ?? DENLMS Core (clocked by 25 MHz) ??????????????????????????
wire signed [15:0] y_out;

denlms_top DENLMS(
    .clk  (clk_25),
    .rst  (rst_int),
    .x_in (x_in_reg),
    .d_in (d_in_reg),
    .y_out(y_out)
);

// ?? UART Transmitter (clocked by 25 MHz) ?????????????????????
reg        tx_start;
reg [7:0]  tx_data;
wire       tx_busy;
reg [1:0]  tx_state;
reg [15:0] sample_cnt;
reg signed [15:0] y_latch;

uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) UTXD(
    .clk      (clk_25),
    .rst      (rst_int),
    .tx_start (tx_start),
    .tx_byte  (tx_data),
    .tx_serial(uart_tx),
    .tx_busy  (tx_busy)
);

always @(posedge clk_25) begin
    if(rst_int) begin
        tx_start   <= 1'b0;
        tx_data    <= 8'd0;
        tx_state   <= 2'd0;
        sample_cnt <= 16'd0;
        y_latch    <= 16'sd0;
    end else begin
        tx_start <= 1'b0;
        case(tx_state)
            2'd0: begin
                if(sample_valid) begin
                    y_latch    <= y_out;
                    sample_cnt <= sample_cnt + 16'd1;
                    tx_data    <= y_out[15:8];
                    tx_start   <= 1'b1;
                    tx_state   <= 2'd1;
                end
            end
            2'd1: begin
                if(!tx_busy && !tx_start) begin
                    tx_data  <= y_latch[7:0];
                    tx_start <= 1'b1;
                    tx_state <= 2'd2;
                end
            end
            2'd2: begin
                if(!tx_busy && !tx_start)
                    tx_state <= 2'd0;
            end
            default: tx_state <= 2'd0;
        endcase
    end
end

// ?? LEDs ?????????????????????????????????????????????????????
assign led[0] = mmcm_locked;       // ON = MMCM locked = 25 MHz OK
assign led[1] = rx_valid;          // blinks on each received byte
assign led[2] = sample_cnt[10];    // slow toggle = processing
assign led[3] = y_out[15];         // output signal polarity

endmodule