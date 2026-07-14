// ============================================================
// Saturation Block (Combinational)
// Clips 32-bit sum to signed 16-bit Q1.15 range
//   Max =  32767 (0x7FFF)
//   Min = -32768 (0x8000)
//
// Prevents two's-complement wraparound (overflow instability)
// Hardware: 2 comparators + 2-to-1 mux chain
// ============================================================

module saturate(
    input  wire signed [31:0] in,
    output reg  signed [15:0] out
);

always @(*) begin
    if(in > 32'sd32767)
        out = 16'h7FFF;
    else if(in < -32'sd32768)
        out = 16'h8000;
    else
        out = in[15:0];
end

endmodule