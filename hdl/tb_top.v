`timescale 1ns/1ps
`include "param.vh"

module tb_top;
  reg clk = 0;
  always #5 clk = ~clk; // 100 MHz
  
  reg rst;
  
  // bus
  reg        bus_valid;
  reg        bus_we;
  reg [`ADDR_W-1:0] bus_addr;
  reg [31:0] bus_wdata;
  wire       bus_ready;
  wire [31:0] bus_rdata;
  
  // debug stream
  wire        dbg_out_valid;
  wire signed [15:0] dbg_out_sample;
  
  dsp_top u_dut (
    .clk(clk),
    .rst(rst),
    .bus_valid(bus_valid),
    .bus_we(bus_we),
    .bus_addr(bus_addr),
    .bus_wdata(bus_wdata),
    .bus_ready(bus_ready),
    .bus_rdata(bus_rdata),
    .dbg_out_valid(dbg_out_valid),
    .dbg_out_sample(dbg_out_sample)
  );
  
  // Test vectors
  reg [15:0] coeffs [0:`NUM_TAPS-1];
  reg [15:0] inputs [0:1023]; // max
  integer n_inputs;
  integer i;
  integer fd_out;
  integer out_count;
  integer timeout;
  integer max_cycles;
  
  task write_reg(input [`ADDR_W-1:0] a, input [31:0] d);
    begin
      @(negedge clk);
      bus_valid <= 1'b1;
      bus_we    <= 1'b1;
      bus_addr  <= a;
      bus_wdata <= d;
      @(negedge clk);
      bus_valid <= 1'b0;
      bus_we    <= 1'b0;
      bus_addr  <= {`ADDR_W{1'b0}};
      bus_wdata <= 32'h0;
    end
  endtask
  
  initial begin
    // init
    bus_valid = 0; 
    bus_we = 0; 
    bus_addr = {`ADDR_W{1'b0}}; 
    bus_wdata = 0;
    rst = 1;
    out_count = 0;
    timeout = 0;
    
    // load files
	$readmemh("C:/Users/mamed/Desktop/dsp_coprocessor/data/coeffs.hex", coeffs);
	$readmemh("C:/Users/mamed/Desktop/dsp_coprocessor/data/input.hex",  inputs);
    
    // Determine n_inputs: match C++ generator
    n_inputs = 256;
    
    // open output
    fd_out = $fopen("C:/Users/mamed/Desktop/dsp_coprocessor/data/output_fpga.hex", "w");
    if (fd_out == 0) begin
      $display("ERROR: could not open output file");
      $finish;
    end
    
    // reset
    repeat (5) @(negedge clk);
    rst = 0;
    repeat (2) @(negedge clk);
    
    $display("[TB] Starting test: n_inputs=%0d, NUM_TAPS=%0d", n_inputs, `NUM_TAPS);
    
    // Program coefficients
    for (i = 0; i < `NUM_TAPS; i = i + 1) begin
      write_reg(`REG_COEFF_ADDR, i);
      write_reg(`REG_COEFF_DATA, {16'h0, coeffs[i]});
    end
    $display("[TB] Coefficients loaded");
    
    // Set length
    write_reg(`REG_LEN, n_inputs);
    
    // Start
    write_reg(`REG_CTRL, 32'h0000_0001);
    $display("[TB] Operation started");
    
    // Stream inputs
    for (i = 0; i < n_inputs; i = i + 1) begin
      write_reg(`REG_DATA_IN, {16'h0, inputs[i]});
    end
    $display("[TB] All %0d inputs streamed", n_inputs);
    
    // Wait for FIR pipeline to drain
    // FIR latency = NUM_TAPS cycles, plus some margin
    $display("[TB] Waiting for FIR pipeline to drain (%0d cycles)...", `NUM_TAPS + 10);
    repeat (`NUM_TAPS + 10) @(posedge clk);
    
    // Now wait for all outputs with timeout protection
    // Max cycles = (n_inputs + NUM_TAPS) * 2 (generous margin)
    max_cycles = (n_inputs + `NUM_TAPS) * 2;
    timeout = 0;
    
    $display("[TB] Waiting for %0d outputs (timeout in %0d cycles)...", n_inputs, max_cycles);
    
    while (out_count < n_inputs && timeout < max_cycles) begin
      @(posedge clk);
      timeout = timeout + 1;
    end
    
    // Report results
    $display("");
    if (out_count == n_inputs) begin
      $display("✓ SUCCESS: Captured all %0d outputs", out_count);
    end else begin
      $display("✗ FAIL: Expected %0d outputs, got %0d (timeout after %0d cycles)", 
               n_inputs, out_count, timeout);
    end
    $display("");
    
    $fclose(fd_out);
    $finish;
  end
  
  // Capture outputs
  always @(posedge clk) begin
    if (!rst && dbg_out_valid) begin
      $fdisplay(fd_out, "%04h", dbg_out_sample[15:0]);
      out_count <= out_count + 1;
      if ((out_count + 1) % 64 == 0)
        $display("[TB] Captured %0d outputs so far...", out_count + 1);
    end
  end
  
endmodule