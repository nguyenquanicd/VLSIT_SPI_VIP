class spi_item extends uvm_sequence_item;
  `uvm_object_utils(spi_item)
  rand bit [7:0] data;
  rand bit [1:0] width_sel;
  rand bit read_en;
  logic [31:0] result;
  bit aborted;
  bit extended_mode;
  logic [31:0] words[$], masks[$], responses[$];
  int unsigned status;
  int unsigned opt_mode = 0;
  int unsigned opt_lanes = 1;
  int unsigned opt_bits_per_word = 8;
  int unsigned opt_lsb_first = 0;
  int unsigned opt_read_index = '1;
  int unsigned opt_dummy = 0;
  function new(string name="spi_item");
    super.new(name);
    data=165;
  endfunction
endclass

class spi_sample extends uvm_sequence_item;
  `uvm_object_utils(spi_sample)
  logic cs_n;
  logic sclk;
  logic [7:0] dq_out;
  logic [7:0] dq_oe;
  logic [7:0] dq_in;
  time stamp;
  function new(string name="spi_sample"); super.new(name); endfunction
endclass
