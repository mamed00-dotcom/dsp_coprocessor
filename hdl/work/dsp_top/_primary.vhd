library verilog;
use verilog.vl_types.all;
entity dsp_top is
    generic(
        NUM_TAPS        : integer := 16
    );
    port(
        clk             : in     vl_logic;
        rst             : in     vl_logic;
        bus_valid       : in     vl_logic;
        bus_we          : in     vl_logic;
        bus_addr        : in     vl_logic_vector(31 downto 0);
        bus_wdata       : in     vl_logic_vector(31 downto 0);
        bus_ready       : out    vl_logic;
        bus_rdata       : out    vl_logic_vector(31 downto 0);
        dbg_out_valid   : out    vl_logic;
        dbg_out_sample  : out    vl_logic_vector(15 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of NUM_TAPS : constant is 2;
end dsp_top;
