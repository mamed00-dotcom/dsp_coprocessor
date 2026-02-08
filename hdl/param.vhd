// param.vh
`ifndef PARAM_VH
`define PARAM_VH

`define NUM_TAPS  16
`define ADDR_W    32

// Register addresses (byte offsets)
`define REG_CTRL        32'h0000_0000
`define REG_STATUS      32'h0000_0004
`define REG_LEN         32'h0000_0010
`define REG_COEFF_ADDR  32'h0000_0014
`define REG_COEFF_DATA  32'h0000_0018
`define REG_DATA_IN     32'h0000_0020

`endif