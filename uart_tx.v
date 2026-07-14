`timescale 1ns/1ps
// ============================================================
// uart_tx.v  -  UART Transmitter (8N1)
//
// Sends filtered ECG bytes to PC via USB-UART bridge.
// Baud rate: 115200  ->  CLKS_PER_BIT = 868 at 100MHz
// ============================================================

module uart_tx #(
    parameter CLKS_PER_BIT = 868
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       tx_start,
    input  wire [7:0] tx_byte,
    output reg        tx_serial,
    output reg        tx_busy
);

localparam IDLE  = 2'd0;
localparam START = 2'd1;
localparam DATA  = 2'd2;
localparam STOP  = 2'd3;

reg [1:0]  state;
reg [9:0]  clk_count;
reg [2:0]  bit_index;
reg [7:0]  tx_data;

always @(posedge clk) begin
    if(rst) begin
        state     <= IDLE;
        tx_serial <= 1'b1;   // idle line = HIGH
        tx_busy   <= 1'b0;
        clk_count <= 10'd0;
        bit_index <= 3'd0;
    end else begin
        case(state)
            IDLE: begin
                tx_serial <= 1'b1;
                tx_busy   <= 1'b0;
                clk_count <= 10'd0;
                bit_index <= 3'd0;
                if(tx_start) begin
                    tx_data <= tx_byte;
                    state   <= START;
                    tx_busy <= 1'b1;
                end
            end

            START: begin
                tx_serial <= 1'b0;   // start bit = LOW
                if(clk_count < CLKS_PER_BIT-1) begin
                    clk_count <= clk_count + 1'd1;
                end else begin
                    clk_count <= 10'd0;
                    state     <= DATA;
                end
            end

            DATA: begin
                tx_serial <= tx_data[bit_index];   // LSB first
                if(clk_count < CLKS_PER_BIT-1) begin
                    clk_count <= clk_count + 1'd1;
                end else begin
                    clk_count <= 10'd0;
                    if(bit_index == 3'd7) begin
                        bit_index <= 3'd0;
                        state     <= STOP;
                    end else begin
                        bit_index <= bit_index + 1'd1;
                    end
                end
            end

            STOP: begin
                tx_serial <= 1'b1;   // stop bit = HIGH
                if(clk_count < CLKS_PER_BIT-1) begin
                    clk_count <= clk_count + 1'd1;
                end else begin
                    clk_count <= 10'd0;
                    tx_busy   <= 1'b0;
                    state     <= IDLE;
                end
            end

            default: state <= IDLE;
        endcase
    end
end

endmodule