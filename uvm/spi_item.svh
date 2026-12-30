class spi_item extends uvm_sequence_item;
  `uvm_object_utils(spi_item)
  rand bit [7:0] data;
  rand bit [1:0] width_sel;
  rand bit read_en;
  logic [31:0] result;
  bit aborted;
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
