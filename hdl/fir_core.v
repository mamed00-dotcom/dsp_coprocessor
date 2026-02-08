`include "param.vh"

module fir_core #(
  parameter integer NUM_TAPS = `NUM_TAPS,
  parameter integer W        = `SAMPLE_W
)(
  input  wire                clk,
  input  wire                rst,

  input  wire                in_valid,
  output wire                in_ready,
  input  wire signed [W-1:0] in_sample,

  output reg                 out_valid,
  output reg  signed [W-1:0] out_sample,

  input  wire                coeff_we,
  input  wire [3:0]          coeff_idx,    // NUM_TAPS=16 -> 4 bits
  input  wire signed [W-1:0] coeff_wdata
);

  assign in_ready = 1'b1;

  reg signed [W-1:0] coeff [0:NUM_TAPS-1];
  reg signed [W-1:0] x     [0:NUM_TAPS-1];

  integer i;
  integer k;

  reg signed [63:0] acc_comb;
  reg signed [63:0] y_shifted;

  function [15:0] sat_q15_64;
    input signed [63:0] v;
    begin
      if (v > 64'sd32767)       sat_q15_64 = 16'sd32767;
      else if (v < -64'sd32768) sat_q15_64 = 16'sh8000; // -32768
      else                      sat_q15_64 = v[15:0];
    end
  endfunction

  // Combinational MAC using new sample for tap0
  always @(*) begin
    acc_comb = $signed(in_sample) * $signed(coeff[0]);
    for (k = 1; k < NUM_TAPS; k = k + 1) begin
      acc_comb = acc_comb + $signed(x[k-1]) * $signed(coeff[k]);
    end
  end

  // Single sequential block drives coeff[] + x[] + outputs (NO multiple drivers)
  always @(posedge clk) begin
    if (rst) begin
      for (i = 0; i < NUM_TAPS; i = i + 1) begin
        x[i]     <= {W{1'b0}};
        coeff[i] <= {W{1'b0}};
      end
      out_valid  <= 1'b0;
      out_sample <= {W{1'b0}};
    end else begin
      // coeff write
      if (coeff_we) begin
        coeff[coeff_idx] <= coeff_wdata;
      end

      out_valid <= 1'b0;

      if (in_valid) begin
        // shift
        x[0] <= in_sample;
        for (i = 1; i < NUM_TAPS; i = i + 1) begin
          x[i] <= x[i-1];
        end

        // round + shift back to Q1.15 (acc is Q2.30)
        y_shifted  = (acc_comb + 64'sd16384) >>> 15;

        out_sample <= sat_q15_64(y_shifted);
        out_valid  <= 1'b1;
      end
    end
  end

endmodule
