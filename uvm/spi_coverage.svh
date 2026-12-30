class spi_coverage extends uvm_subscriber #(spi_sample);
  `uvm_component_utils(spi_coverage)
  covergroup pin_cg with function sample(logic drive_bit, logic sense_bit);
    option.per_instance=1;
    drive_cp: coverpoint drive_bit;
    sense_cp: coverpoint sense_bit;
    pair: cross drive_cp,sense_cp;
  endgroup
  function new(string name,uvm_component parent);
    super.new(name,parent); pin_cg=new;
  endfunction
  function void write(spi_sample t);
    pin_cg.sample(t.cs_n,t.dq_in[0]);
  endfunction
endclass

class spi_transfer_coverage extends uvm_subscriber #(spi_transfer);
  `uvm_component_utils(spi_transfer_coverage)
  typedef spi_transfer item_t;
  // COV-SPI-OUTCOME
  covergroup outcomes with function sample(bit aborted,bit malformed);
    option.per_instance=1;
    reset_abort: coverpoint aborted;
    invalid_frame: coverpoint malformed;
  endgroup
  // COV-SPI-MODES
  covergroup modes with function sample(item_t x,int unsigned n);
    option.per_instance=1;
    span: coverpoint n {
      bins zero={0}; bins single={1}; bins short_block={[2:4]};
      bins medium_block={[5:16]}; bins long_block={[17:$]};
    }
    cp_valid_bits: coverpoint x.valid_bits { option.auto_bin_max=16; }
    by_length: cross cp_valid_bits,span;
  endgroup
  covergroup beats with function sample(logic [7:0] value);
    option.per_instance=1;
    drive_mask: coverpoint value { option.auto_bin_max=16; }
  endgroup
  function new(string name,uvm_component parent);
    super.new(name,parent);
    outcomes=new();
    modes=new();
    beats=new();
  endfunction
  virtual function void write(item_t t);
    outcomes.sample(t.aborted_by_reset,t.malformed);
    if(t.aborted_by_reset || t.malformed) return;
    modes.sample(t,t.words.size());
    foreach(t.enables[i]) beats.sample(t.enables[i]);
  endfunction
endclass
