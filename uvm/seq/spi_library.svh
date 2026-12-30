// SPDX-License-Identifier: Apache-2.0
class spi_block_seq extends uvm_sequence #(spi_item);
  `uvm_object_utils(spi_block_seq)
  spi_cfg cfg;
  spi_item last_item;
  rand int unsigned count;
  rand bit [31:0] payload[];
  constraint shape { payload.size()==count; }
  bit prepared;

  rand bit [1:0] clock_mode;
  rand bit lsb;
  rand int unsigned lanes,width,turnaround,dummy;
  constraint legal {
    count inside {[1:64]}; lanes inside {1,2,4,8}; width inside {[1:32]};
    width%lanes==0; turnaround<=count; dummy inside {[0:32]};
    (turnaround==count) -> dummy==0;
  }

  function new(string name="spi_block_seq");
    super.new(name);
  endfunction
  function void post_randomize();
    prepared=1;
  endfunction
  virtual function void configure_item(spi_item q);
    q.opt_mode=clock_mode; q.opt_lanes=lanes; q.opt_lsb_first=lsb;
    q.opt_bits_per_word=width; q.opt_read_index=turnaround; q.opt_dummy=dummy;
  endfunction
  virtual task body();
    spi_item q;
    if(!uvm_config_db #(spi_cfg)::get(get_sequencer(),"","cfg",cfg))
      `uvm_fatal("SPI_SEQ","Missing sequencer configuration")
    if(!prepared) begin
      if(!this.randomize()) `uvm_fatal("SPI_SEQ","Inconsistent constraints")
    end
    prepared=0;
    q=spi_item::type_id::create("block");
    start_item(q);
    q.extended_mode=1;
    foreach(payload[k]) q.words.push_back(payload[k]);
    configure_item(q);
    finish_item(q);
    last_item=q;
  endtask
endclass

class spi_serial_seq extends spi_block_seq;
  `uvm_object_utils(spi_serial_seq)
  constraint variant { lanes==1; }
  function new(string name="spi_serial_seq");
    super.new(name);
  endfunction
endclass

class spi_dual_seq extends spi_block_seq;
  `uvm_object_utils(spi_dual_seq)
  constraint variant { lanes==2; }
  function new(string name="spi_dual_seq");
    super.new(name);
  endfunction
endclass

class spi_quad_seq extends spi_block_seq;
  `uvm_object_utils(spi_quad_seq)
  constraint variant { lanes==4; }
  function new(string name="spi_quad_seq");
    super.new(name);
  endfunction
endclass

class spi_octal_seq extends spi_block_seq;
  `uvm_object_utils(spi_octal_seq)
  constraint variant { lanes==8; }
  function new(string name="spi_octal_seq");
    super.new(name);
  endfunction
endclass

class spi_turnaround_seq extends spi_block_seq;
  `uvm_object_utils(spi_turnaround_seq)
  constraint variant { turnaround>0; turnaround<count; dummy>0; }
  function new(string name="spi_turnaround_seq");
    super.new(name);
  endfunction
endclass

class spi_error_seq extends uvm_sequence #(spi_item);
  `uvm_object_utils(spi_error_seq)
  spi_item last_item;
  function new(string name="spi_error_seq");
    super.new(name);
  endfunction
  virtual task body();
    last_item=spi_item::type_id::create("fault");
    start_item(last_item);
    last_item.inj=spi_item::UNKNOWN_CLOCK;
    last_item.exp_chk_id=spi_chk_pkg::CHECK_ID;
    finish_item(last_item);
  endtask
endclass
