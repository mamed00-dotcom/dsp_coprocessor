`include "param.vh"

module dsp_top #(
  parameter integer NUM_TAPS = `NUM_TAPS
)(
  input  wire                 clk,
  input  wire                 rst,

  // Simple reg bus (Avalon-MM-like subset)
  input  wire                 bus_valid,
  input  wire                 bus_we,
  input  wire [`ADDR_W-1:0]   bus_addr,
  input  wire [31:0]          bus_wdata,
  output wire                 bus_ready,
  output reg  [31:0]          bus_rdata,

  // Debug stream out for testbench file logging
  output wire                 dbg_out_valid,
  output wire signed [15:0]   dbg_out_sample
);

  // Always ready in this simple sim bus
  assign bus_ready = 1'b1;

  // Registers
  reg        busy;
  reg        done;
  reg [15:0] len;
  reg [15:0] in_count;
  reg [15:0] out_count;

  reg [3:0]  coeff_addr; // 0..15

  // FIR control
  wire       fir_in_ready;
  reg        fir_in_valid;
  reg signed [15:0] fir_in_sample;

  wire       fir_out_valid;
  wire signed [15:0] fir_out_sample;

  reg        coeff_we;
  reg [3:0]  coeff_idx;
  reg signed [15:0] coeff_wdata;

  assign dbg_out_valid  = fir_out_valid;
  assign dbg_out_sample = fir_out_sample;

  fir_core #(
    .NUM_TAPS(NUM_TAPS),
    .W(16)
  ) u_fir (
    .clk(clk),
    .rst(rst),
    .in_valid(fir_in_valid),
    .in_ready(fir_in_ready),
    .in_sample(fir_in_sample),
    .out_valid(fir_out_valid),
    .out_sample(fir_out_sample),
    .coeff_we(coeff_we),
    .coeff_idx(coeff_idx),
    .coeff_wdata(coeff_wdata)
  );

  // One-shot strobes derived from bus writes
  wire do_coeff_write = bus_valid && bus_we && (bus_addr == `REG_COEFF_DATA);
  wire do_data_in     = bus_valid && bus_we && (bus_addr == `REG_DATA_IN) && busy;

  // Single combinational block for outputs + strobes
  always @(*) begin
    // defaults
    bus_rdata    = 32'h0;

    coeff_we     = do_coeff_write;
    coeff_idx    = coeff_addr;
    coeff_wdata  = bus_wdata[15:0];

    fir_in_valid  = do_data_in;              // fir_in_ready is always 1 in your FIR, but this is where you'd gate it
    fir_in_sample = bus_wdata[15:0];

    // Reads
    if (bus_valid && !bus_we) begin
      case (bus_addr)
        // Status layout (32-bit):
        // [31:30] reserved
        // [29:16] out_count[13:0]
        // [15:2]  in_count[13:0]
        // [1]     done
        // [0]     busy
        `REG_STATUS: bus_rdata = {2'b00, out_count[13:0], in_count[13:0], done, busy};

        `REG_LEN:        bus_rdata = {16'h0, len};
        `REG_COEFF_ADDR: bus_rdata = {28'h0, coeff_addr};

        default:         bus_rdata = 32'h0;
      endcase
    end
  end

  // Sequential state updates
  always @(posedge clk) begin
    if (rst) begin
      busy       <= 1'b0;
      done       <= 1'b0;
      len        <= 16'd0;
      in_count   <= 16'd0;
      out_count  <= 16'd0;
      coeff_addr <= 4'd0;
    end else begin
      // Track outputs
      if (fir_out_valid) begin
        out_count <= out_count + 16'd1;
        if (busy && (out_count + 16'd1 == len)) begin
          busy <= 1'b0;
          done <= 1'b1;
        end
      end

      // Writes
      if (bus_valid && bus_we) begin
        case (bus_addr)
          `REG_CTRL: begin
            // bit0 = start, bit1 = clear_done
            if (bus_wdata[1]) done <= 1'b0;
            if (bus_wdata[0]) begin
              busy      <= 1'b1;
              done      <= 1'b0;
              in_count  <= 16'd0;
              out_count <= 16'd0;
            end
          end

          `REG_LEN: begin
            len <= bus_wdata[15:0];
          end

          `REG_COEFF_ADDR: begin
            coeff_addr <= bus_wdata[3:0];
          end

          `REG_DATA_IN: begin
            if (busy) in_count <= in_count + 16'd1;
          end

          default: ;
        endcase
      end
    end
  end

endmodule
