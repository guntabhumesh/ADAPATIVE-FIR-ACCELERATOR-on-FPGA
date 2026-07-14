`timescale 1ns/1ps
// ============================================================
// uart_rx.v  -  UART Receiver (8N1)
//
// Receives serial bytes from PC via USB-UART bridge.
// Baud rate: 115200  ->  CLKS_PER_BIT = 868 at 100MHz
//
// Protocol: 8 data bits, no parity, 1 stop bit (8N1)
//
// Output rx_valid pulses HIGH for one clock when a
// complete byte has been received in rx_byte.
// ============================================================

module uart_rx #(
    parameter CLKS_PER_BIT = 868
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       rx_serial,
    output reg        rx_valid,
    output reg  [7:0] rx_byte
);

localparam IDLE    = 3'd0;
localparam START   = 3'd1;
localparam DATA    = 3'd2;
localparam STOP    = 3'd3;
localparam CLEANUP = 3'd4;

reg [2:0]  state;
reg [9:0]  clk_count;   // counts up to CLKS_PER_BIT
reg [2:0]  bit_index;   // 0 to 7
reg [7:0]  rx_data;
reg        rx_d0, rx_d1;

// Double-flop synchronizer for metastability protection
always @(posedge clk) begin
    rx_d0 <= rx_serial;
    rx_d1 <= rx_d0;
end

always @(posedge clk) begin
    if(rst) begin
        state     <= IDLE;
        clk_count <= 10'd0;
        bit_index <= 3'd0;
        rx_valid  <= 1'b0;
        rx_byte   <= 8'd0;
    end else begin
        rx_valid <= 1'b0;   // default

        case(state)
            IDLE: begin
                if(rx_d1 == 1'b0) begin   // start bit detected (line goes low)
                    clk_count <= 10'd0;
                    state     <= START;
                end
            end

            START: begin
                // Sample in middle of start bit
                if(clk_count == (CLKS_PER_BIT-1)/2) begin
                    if(rx_d1 == 1'b0) begin   // confirm still low
                        clk_count <= 10'd0;
                        state     <= DATA;
                        bit_index <= 3'd0;
                    end else begin
                        state <= IDLE;   // false start
                    end
                end else begin
                    clk_count <= clk_count + 1'd1;
                end
            end

            DATA: begin
                if(clk_count < CLKS_PER_BIT-1) begin
                    clk_count <= clk_count + 1'd1;
                end else begin
                    clk_count          <= 10'd0;
                    rx_data[bit_index] <= rx_d1;   // sample data bit
                    if(bit_index == 3'd7) begin
                        bit_index <= 3'd0;
                        state     <= STOP;
                    end else begin
                        bit_index <= bit_index + 1'd1;
                    end
                end
            end

            STOP: begin
                if(clk_count < CLKS_PER_BIT-1) begin
                    clk_count <= clk_count + 1'd1;
                end else begin
                    rx_valid  <= 1'b1;       // byte complete
                    rx_byte   <= rx_data;
                    clk_count <= 10'd0;
                    state     <= CLEANUP;
                end
            end

            CLEANUP: begin
                state    <= IDLE;
                rx_valid <= 1'b0;
            end

            default: state <= IDLE;
        endcase
    end
end

endmodule