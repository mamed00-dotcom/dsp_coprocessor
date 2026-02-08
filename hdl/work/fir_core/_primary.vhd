library verilog;
use verilog.vl_types.all;
entity fir_core is
    generic(
        NUM_TAPS        : integer := 16;
        W               : integer := 16
    );
    port(
        clk             : in     vl_logic;
        rst             : in     vl_logic;
        in_valid        : in     vl_logic;
        in_ready        : out    vl_logic;
        in_sample       : in     vl_logic_vector;
        out_valid       : out    vl_logic;
        out_sample      : out    vl_logic_vector;
        coeff_we        : in     vl_logic;
        coeff_idx       : in     vl_logic_vector(3 downto 0);
        coeff_wdata     : in     vl_logic_vector
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of NUM_TAPS : constant is 2;
    attribute mti_svvh_generic_type of W : constant is 2;
end fir_core;
