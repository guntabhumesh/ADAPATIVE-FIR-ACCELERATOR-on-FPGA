`timescale 1ns/1ps
// ============================================================
// denlms_verify_tb.v  -  v3 Testbench (20s signal support)
//
// Reads noisy_ecg_input.txt + clean_ecg_ref.txt
// Feeds to DENLMS DUT one sample per clock
// Writes y_out to filtered_output.txt
//
// Buffer: 12000 samples (enough for 24s at 500Hz)
// ============================================================

module denlms_verify_tb;

parameter MAX_SAMPLES = 12000;

reg clk, rst;
initial clk = 0;
always  #5 clk = ~clk;   // 100 MHz

reg  signed [15:0] x_in;
reg  signed [15:0] d_in;
wire signed [15:0] y_out;

denlms_top DUT(
    .clk(clk), .rst(rst),
    .x_in(x_in), .d_in(d_in),
    .y_out(y_out)
);

reg signed [15:0] x_mem [0:MAX_SAMPLES-1];
reg signed [15:0] d_mem [0:MAX_SAMPLES-1];
integer fid_y, total_samples;
integer scan_x, scan_d, tmp_x, tmp_d;

initial begin
    $dumpfile("denlms_v3.vcd");
    $dumpvars(0, denlms_verify_tb);
end

// Load files into arrays
initial begin : load_files
    integer fid_x, fid_d, idx;

    for(idx=0; idx<MAX_SAMPLES; idx=idx+1) begin
        x_mem[idx] = 16'sd0;
        d_mem[idx] = 16'sd0;
    end

    fid_x = $fopen("noisy_ecg_input.txt","r");
    if(fid_x==0) begin
        $display("ERROR: Cannot open noisy_ecg_input.txt");
        $display("Type  pwd  in Vivado Tcl Console to find the");
        $display("simulation working directory, then copy both");
        $display("txt files there.");
        $finish;
    end

    fid_d = $fopen("clean_ecg_ref.txt","r");
    if(fid_d==0) begin
        $display("ERROR: Cannot open clean_ecg_ref.txt");
        $finish;
    end

    idx    = 0;
    scan_x = $fscanf(fid_x,"%d\n",tmp_x);
    scan_d = $fscanf(fid_d,"%d\n",tmp_d);

    while((scan_x==1) && (idx<MAX_SAMPLES)) begin
        x_mem[idx] = tmp_x[15:0];
        d_mem[idx] = tmp_d[15:0];
        idx        = idx + 1;
        scan_x     = $fscanf(fid_x,"%d\n",tmp_x);
        scan_d     = $fscanf(fid_d,"%d\n",tmp_d);
    end

    total_samples = idx;
    $fclose(fid_x);
    $fclose(fid_d);
    $display("Loaded %0d samples (%.1fs at 500Hz).",
             total_samples, total_samples/500.0);
end

// Main simulation
initial begin : run_sim
    integer idx;
    #1;

    // Reset: 20 cycles
    rst  = 1;
    x_in = 16'sd0;
    d_in = 16'sd0;
    repeat(20) @(posedge clk);
    rst = 0;

    // Pipeline warmup: extra 10 cycles
    repeat(10) @(posedge clk);

    // Open output file
    fid_y = $fopen("filtered_output.txt","w");
    if(fid_y==0) begin
        $display("ERROR: Cannot create filtered_output.txt");
        $finish;
    end

    // Feed all samples
    for(idx=0; idx<total_samples; idx=idx+1) begin
        x_in = x_mem[idx];
        d_in = d_mem[idx];
        @(posedge clk);
        #1;
        $fdisplay(fid_y, "%0d", $signed(y_out));

        if((idx+1) % 2000 == 0)
            $display("  %0d/%0d  t=%.1fs  y_out=%0d",
                     idx+1, total_samples,
                     (idx+1)/500.0, $signed(y_out));
    end

    // Drain pipeline
    repeat(20) @(posedge clk);
    $fclose(fid_y);

    $display("============================================");
    $display("Simulation complete!");
    $display("Samples   : %0d  (%.1fs)", total_samples, total_samples/500.0);
    $display("Output    : filtered_output.txt");
    $display("Next      : Upload to MATLAB Online");
    $display("            Run plot_results.m");
    $display("============================================");
    $finish;
end

endmodule