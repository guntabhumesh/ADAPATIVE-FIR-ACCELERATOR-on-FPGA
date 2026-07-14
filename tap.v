// ============================================================
// Tap Delay Line - 16 Taps
// Stores x(n), x(n-1), ..., x(n-15)
// Hardware: 16 x 16-bit shift register = 256 flip-flops
// ============================================================

module tap_delay_line(
    input  wire        clk,
    input  wire        rst,
    input  wire signed [15:0] x_in,
    output reg  signed [15:0] x0,  x1,  x2,  x3,
    output reg  signed [15:0] x4,  x5,  x6,  x7,
    output reg  signed [15:0] x8,  x9,  x10, x11,
    output reg  signed [15:0] x12, x13, x14, x15
);

always @(posedge clk) begin
    if(rst) begin
        x0<=0;  x1<=0;  x2<=0;  x3<=0;
        x4<=0;  x5<=0;  x6<=0;  x7<=0;
        x8<=0;  x9<=0;  x10<=0; x11<=0;
        x12<=0; x13<=0; x14<=0; x15<=0;
    end else begin
        // Shift chain: x0 is newest, x15 is oldest
        x0  <= x_in;
        x1  <= x0;
        x2  <= x1;
        x3  <= x2;
        x4  <= x3;
        x5  <= x4;
        x6  <= x5;
        x7  <= x6;
        x8  <= x7;
        x9  <= x8;
        x10 <= x9;
        x11 <= x10;
        x12 <= x11;
        x13 <= x12;
        x14 <= x13;
        x15 <= x14;
    end
end

endmodule