// SPDX-License-Identifier: Apache-2.0
// Commands execute in the active driver under its reset and timeout policy.
virtual class spi_service_item extends spi_item;
  function new(string name="spi_service_item");
    super.new(name);
    extended_mode=1;
  endfunction
  pure virtual task execute(virtual spi_if bus);
endclass

class spi_service_seq #(type CMD=spi_item) extends uvm_sequence #(spi_item);
  typedef spi_service_seq #(CMD) self_t;
  `uvm_object_param_utils(self_t)
  CMD command;
  function new(string name="spi_service_seq");
    super.new(name);
    command=CMD::type_id::create("command");
  endfunction
  virtual task body();
    if(command==null) `uvm_fatal("SERVICE","Missing command")
    start_item(command);
    finish_item(command);
  endtask
endclass

class spi_exchange_phases_cmd extends spi_service_item;
  `uvm_object_utils(spi_exchange_phases_cmd)
  byte unsigned p_header[$]; // input
  int unsigned p_command_width; // input
  int unsigned p_data_width; // input
  bit p_ddr; // input
  int unsigned p_gap_edges; // input
  byte unsigned p_payload[$]; // inout
  bit p_reading; // input
  function new(string name="spi_exchange_phases_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_exchange_phases_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_header=src.p_header;
    p_command_width=src.p_command_width;
    p_data_width=src.p_data_width;
    p_ddr=src.p_ddr;
    p_gap_edges=src.p_gap_edges;
    p_payload=src.p_payload;
    p_reading=src.p_reading;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_exchange_phases_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_header!==other.p_header) return 0;
    if(p_command_width!==other.p_command_width) return 0;
    if(p_data_width!==other.p_data_width) return 0;
    if(p_ddr!==other.p_ddr) return 0;
    if(p_gap_edges!==other.p_gap_edges) return 0;
    if(p_payload!==other.p_payload) return 0;
    if(p_reading!==other.p_reading) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    if(!(p_command_width inside {1,2,4,8}) || !(p_data_width inside {1,2,4,8})) begin status=1; return; end
    bus.exchange_phases(p_header,
      p_command_width,
      p_data_width,
      p_ddr,
      p_gap_edges,
      p_payload,
      p_reading);
  endtask
endclass
typedef spi_service_seq #(spi_exchange_phases_cmd) spi_exchange_phases_seq;

class spi_transaction_cmd extends spi_service_item;
  `uvm_object_utils(spi_transaction_cmd)
  bit[1:0] p_mode; // input
  spi_service_types::phase_t p_phases[$]; // inout
  int p_status; // output
  function new(string name="spi_transaction_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_transaction_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_phases=src.p_phases;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_transaction_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_mode!==other.p_mode) return 0;
    if(p_phases!==other.p_phases) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.transaction(p_mode,
      p_phases,
      p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_transaction_cmd) spi_transaction_seq;

// Keep a dependent series on one sequencer. Results are independent copies.
class spi_chain_seq extends uvm_sequence #(spi_item);
  `uvm_object_utils(spi_chain_seq)
  spi_item requests[$],results[$];
  bit stop_on_error=1;
  int first_error;
  function new(string name="spi_chain_seq");
    super.new(name);
  endfunction
  virtual function void prepare_step(int unsigned index_in_chain,spi_item q);
  endfunction
  virtual task body();
    spi_item q;
    first_error=-1;
    results.delete();
    foreach(requests[i]) if(requests[i]==null) `uvm_fatal("CHAIN","Null request")
    if(!requests.size()) return;
    lock();
    foreach(requests[i]) begin
      if(!$cast(q,requests[i].clone()) || q==null)
        `uvm_fatal("CHAIN","Clone failed")
      prepare_step(i,q);
      start_item(q);
      finish_item(q);
      results.push_back(q);
      if(q.completion!=spi_item::OK) begin
        if(first_error<0) first_error=i;
        if(stop_on_error || q.aborted) break;
      end
    end
    unlock();
  endtask
endclass

class spi_bank_transfer_cmd extends spi_service_item;
  `uvm_object_utils(spi_bank_transfer_cmd)
  bit [1:0] p_mode; // input
  bit p_four_byte; // input
  byte unsigned p_select_op; // input
  byte unsigned p_read_bank_op; // input
  bit p_bank_wren; // input
  bit [39:0] p_start_addr; // input
  bit [1:0] p_action; // input
  bit p_quad; // input
  int unsigned p_page_bytes; // input
  int unsigned p_erase_size; // input
  int unsigned p_polls; // input
  byte unsigned p_erase_op; // input
  byte unsigned p_flag_op; // input
  logic [7:0] p_payload[$]; // inout
  int unsigned p_completed; // output
  int p_status; // output
  function new(string name="spi_bank_transfer_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_bank_transfer_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_four_byte=src.p_four_byte;
    p_select_op=src.p_select_op;
    p_read_bank_op=src.p_read_bank_op;
    p_bank_wren=src.p_bank_wren;
    p_start_addr=src.p_start_addr;
    p_action=src.p_action;
    p_quad=src.p_quad;
    p_page_bytes=src.p_page_bytes;
    p_erase_size=src.p_erase_size;
    p_polls=src.p_polls;
    p_erase_op=src.p_erase_op;
    p_flag_op=src.p_flag_op;
    p_payload=src.p_payload;
    p_completed=src.p_completed;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_bank_transfer_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_mode!==other.p_mode) return 0;
    if(p_four_byte!==other.p_four_byte) return 0;
    if(p_select_op!==other.p_select_op) return 0;
    if(p_read_bank_op!==other.p_read_bank_op) return 0;
    if(p_bank_wren!==other.p_bank_wren) return 0;
    if(p_start_addr!==other.p_start_addr) return 0;
    if(p_action!==other.p_action) return 0;
    if(p_quad!==other.p_quad) return 0;
    if(p_page_bytes!==other.p_page_bytes) return 0;
    if(p_erase_size!==other.p_erase_size) return 0;
    if(p_polls!==other.p_polls) return 0;
    if(p_erase_op!==other.p_erase_op) return 0;
    if(p_flag_op!==other.p_flag_op) return 0;
    if(p_payload!==other.p_payload) return 0;
    if(p_completed!==other.p_completed) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.bank_transfer(p_mode,
      p_four_byte,
      p_select_op,
      p_read_bank_op,
      p_bank_wren,
      p_start_addr,
      p_action,
      p_quad,
      p_page_bytes,
      p_erase_size,
      p_polls,
      p_erase_op,
      p_flag_op,
      p_payload,
      p_completed,
      p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_bank_transfer_cmd) spi_bank_transfer_seq;

class spi_nor_sfdp_io_cmd extends spi_service_item;
  `uvm_object_utils(spi_nor_sfdp_io_cmd)
  bit [1:0] p_mode;
  byte unsigned p_opcode;
  logic [31:0] p_address,p_mode_pattern='1;
  int unsigned p_address_bytes=0;
  logic [7:0] p_payload[$];
  int unsigned p_status;
  function new(string name="spi_nor_sfdp_io_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_nor_sfdp_io_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_opcode=src.p_opcode;
    p_address=src.p_address;
    p_mode_pattern=src.p_mode_pattern;
    p_address_bytes=src.p_address_bytes;
    p_payload=src.p_payload;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_nor_sfdp_io_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    return p_mode===other.p_mode && p_opcode===other.p_opcode &&
           p_address===other.p_address && p_mode_pattern===other.p_mode_pattern &&
           p_address_bytes===other.p_address_bytes &&
           p_payload===other.p_payload && p_status===other.p_status &&
           super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.nor_sfdp_io_read(p_mode,p_opcode,p_address,p_mode_pattern,p_payload,p_status,p_address_bytes);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_nor_sfdp_io_cmd) spi_nor_sfdp_io_seq;

class spi_nor_4byte_cmd extends spi_service_item;
  `uvm_object_utils(spi_nor_4byte_cmd)
  bit [1:0] p_mode;
  byte unsigned p_opcode,p_flag_op;
  logic [31:0] p_address;
  int unsigned p_page_bytes=256,p_polls;
  logic [7:0] p_payload[$];
  int p_status;
  function new(string name="spi_nor_4byte_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_nor_4byte_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode; p_opcode=src.p_opcode; p_flag_op=src.p_flag_op;
    p_address=src.p_address; p_page_bytes=src.p_page_bytes; p_polls=src.p_polls;
    p_payload=src.p_payload; p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_nor_4byte_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    return p_mode===other.p_mode && p_opcode===other.p_opcode && p_flag_op===other.p_flag_op &&
           p_address===other.p_address && p_page_bytes===other.p_page_bytes &&
           p_polls===other.p_polls && p_payload===other.p_payload && p_status===other.p_status &&
           super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.nor_4byte_transfer(p_mode,p_opcode,p_address,p_page_bytes,p_polls,p_flag_op,p_payload,p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_nor_4byte_cmd) spi_nor_4byte_seq;

class spi_nor_sfdp_address_mode_cmd extends spi_service_item;
  bit [1:0] p_mode;
  bit p_four_byte=1;
  int unsigned p_polls=65536;
  `uvm_object_utils_begin(spi_nor_sfdp_address_mode_cmd)
    `uvm_field_int(p_mode,UVM_DEFAULT)
    `uvm_field_int(p_four_byte,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="spi_nor_sfdp_address_mode_cmd"); super.new(name); endfunction
  virtual task execute(virtual spi_if bus);
    int rc;
    bus.nor_set_sfdp_address_mode(p_mode,p_four_byte,p_polls,rc);
    status=rc;
  endtask
endclass
typedef spi_service_seq #(spi_nor_sfdp_address_mode_cmd) spi_nor_sfdp_address_mode_seq;

class spi_nor_sfdp_ear_cmd extends spi_service_item;
  bit [1:0] p_mode;
  logic [7:0] p_segment,p_observed;
  int unsigned p_polls=65536;
  `uvm_object_utils_begin(spi_nor_sfdp_ear_cmd)
    `uvm_field_int(p_mode,UVM_DEFAULT)
    `uvm_field_int(p_segment,UVM_DEFAULT)
    `uvm_field_int(p_observed,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="spi_nor_sfdp_ear_cmd"); super.new(name); endfunction
  virtual task execute(virtual spi_if bus);
    int rc;
    bus.nor_set_sfdp_ear(p_mode,p_segment,p_polls,p_observed,rc);
    status=rc;
  endtask
endclass
typedef spi_service_seq #(spi_nor_sfdp_ear_cmd) spi_nor_sfdp_ear_seq;

class spi_nor_sfdp_nvcr_cmd extends spi_service_item;
  bit [1:0] p_mode;
  bit p_write,p_four_byte=1,p_four_byte_value=1,p_apply_on_reset=1,p_adopt_reset_width;
  int unsigned p_polls=65536;
  logic [15:0] p_observed;
  `uvm_object_utils_begin(spi_nor_sfdp_nvcr_cmd)
    `uvm_field_int(p_mode,UVM_DEFAULT)
    `uvm_field_int(p_write,UVM_DEFAULT)
    `uvm_field_int(p_four_byte,UVM_DEFAULT)
    `uvm_field_int(p_four_byte_value,UVM_DEFAULT)
    `uvm_field_int(p_apply_on_reset,UVM_DEFAULT)
    `uvm_field_int(p_adopt_reset_width,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
    `uvm_field_int(p_observed,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="spi_nor_sfdp_nvcr_cmd"); super.new(name); endfunction
  virtual task execute(virtual spi_if bus);
    int rc;
    if(p_write)
      bus.nor_set_sfdp_nvcr_address_mode(p_mode,p_four_byte,p_polls,p_observed,rc,
                                        p_four_byte_value,p_apply_on_reset);
    else
      bus.nor_read_sfdp_nvcr(p_mode,p_polls,p_observed,rc,p_adopt_reset_width,p_four_byte_value);
    status=rc;
  endtask
endclass
typedef spi_service_seq #(spi_nor_sfdp_nvcr_cmd) spi_nor_sfdp_nvcr_seq;

class spi_nor_launch_cmd extends spi_service_item;
  `uvm_object_utils(spi_nor_launch_cmd)
  bit [1:0] p_mode; // input
  bit p_four_byte; // input
  bit [31:0] p_address; // input
  bit p_erase_en; // input
  bit p_quad; // input
  int unsigned p_unit_bytes; // input
  byte unsigned p_erase_op; // input
  logic [7:0] p_payload[$]; // input
  int unsigned p_polls; // input
  int p_status; // output
  function new(string name="spi_nor_launch_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_nor_launch_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_four_byte=src.p_four_byte;
    p_address=src.p_address;
    p_erase_en=src.p_erase_en;
    p_quad=src.p_quad;
    p_unit_bytes=src.p_unit_bytes;
    p_erase_op=src.p_erase_op;
    p_payload=src.p_payload;
    p_polls=src.p_polls;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_nor_launch_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_mode!==other.p_mode) return 0;
    if(p_four_byte!==other.p_four_byte) return 0;
    if(p_address!==other.p_address) return 0;
    if(p_erase_en!==other.p_erase_en) return 0;
    if(p_quad!==other.p_quad) return 0;
    if(p_unit_bytes!==other.p_unit_bytes) return 0;
    if(p_erase_op!==other.p_erase_op) return 0;
    if(p_payload!==other.p_payload) return 0;
    if(p_polls!==other.p_polls) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.nor_launch(p_mode,
      p_four_byte,
      p_address,
      p_erase_en,
      p_quad,
      p_unit_bytes,
      p_erase_op,
      p_payload,
      p_polls,
      p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_nor_launch_cmd) spi_nor_launch_seq;

class spi_nor_control_cmd extends spi_service_item;
  `uvm_object_utils(spi_nor_control_cmd)
  bit [1:0] p_mode; // input
  bit [1:0] p_action; // input
  bit p_winbond_status=0;
  time p_resume_guard=200ns;
  byte unsigned p_pause_op; // input
  byte unsigned p_resume_op; // input
  byte unsigned p_flag_op; // input
  byte unsigned p_depth_op; // input
  int unsigned p_resume_levels=0; // input
  int unsigned p_completed_levels,p_remaining_depth; // outputs
  int unsigned p_polls; // input
  logic [7:0] p_flags; // output
  int p_status; // output
  function new(string name="spi_nor_control_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_nor_control_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_action=src.p_action;
    p_winbond_status=src.p_winbond_status;
    p_resume_guard=src.p_resume_guard;
    p_pause_op=src.p_pause_op;
    p_resume_op=src.p_resume_op;
    p_flag_op=src.p_flag_op;
    p_depth_op=src.p_depth_op;
    p_resume_levels=src.p_resume_levels;
    p_completed_levels=src.p_completed_levels;
    p_remaining_depth=src.p_remaining_depth;
    p_polls=src.p_polls;
    p_flags=src.p_flags;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_nor_control_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_mode!==other.p_mode) return 0;
    if(p_action!==other.p_action) return 0;
    if(p_winbond_status!==other.p_winbond_status || p_resume_guard!==other.p_resume_guard) return 0;
    if(p_pause_op!==other.p_pause_op) return 0;
    if(p_resume_op!==other.p_resume_op) return 0;
    if(p_flag_op!==other.p_flag_op || p_depth_op!==other.p_depth_op ||
       p_resume_levels!==other.p_resume_levels || p_completed_levels!==other.p_completed_levels ||
       p_remaining_depth!==other.p_remaining_depth) return 0;
    if(p_polls!==other.p_polls) return 0;
    if(p_flags!==other.p_flags) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    p_completed_levels=0; p_remaining_depth=0;
    if(p_winbond_status && p_resume_levels) begin p_status=1; p_flags='x; end
    else if(p_winbond_status)
      bus.nor_winbond_suspend(p_mode,p_action,p_polls,p_flags,p_status,p_resume_guard);
    else if(p_resume_levels)
      bus.nor_resume_levels(p_mode,p_resume_op,p_depth_op,p_flag_op,p_resume_levels,p_polls,
                            p_completed_levels,p_remaining_depth,p_flags,p_status);
    else
      bus.nor_control(p_mode,p_action,p_pause_op,p_resume_op,p_flag_op,p_polls,p_flags,p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_nor_control_cmd) spi_nor_control_seq;

class spi_nor_nested_cmd extends spi_service_item;
  `uvm_object_utils(spi_nor_nested_cmd)
  bit [1:0] p_mode; // input
  bit p_four_byte; // input
  bit [31:0] p_address; // input
  bit p_erase_en; // input
  bit p_quad; // input
  int unsigned p_unit_bytes; // input
  byte unsigned p_erase_op; // input
  byte unsigned p_depth_op; // input
  byte unsigned p_flag_op; // input
  logic [7:0] p_payload[$]; // input
  int unsigned p_polls; // input
  int unsigned p_parent_depth; // output
  logic [7:0] p_flags; // output
  int p_status; // output
  function new(string name="spi_nor_nested_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_nor_nested_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_four_byte=src.p_four_byte;
    p_address=src.p_address;
    p_erase_en=src.p_erase_en;
    p_quad=src.p_quad;
    p_unit_bytes=src.p_unit_bytes;
    p_erase_op=src.p_erase_op;
    p_depth_op=src.p_depth_op;
    p_flag_op=src.p_flag_op;
    p_payload=src.p_payload;
    p_polls=src.p_polls;
    p_parent_depth=src.p_parent_depth;
    p_flags=src.p_flags;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_nor_nested_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_mode!==other.p_mode) return 0;
    if(p_four_byte!==other.p_four_byte) return 0;
    if(p_address!==other.p_address) return 0;
    if(p_erase_en!==other.p_erase_en) return 0;
    if(p_quad!==other.p_quad) return 0;
    if(p_unit_bytes!==other.p_unit_bytes) return 0;
    if(p_erase_op!==other.p_erase_op) return 0;
    if(p_depth_op!==other.p_depth_op) return 0;
    if(p_flag_op!==other.p_flag_op) return 0;
    if(p_payload!==other.p_payload) return 0;
    if(p_polls!==other.p_polls) return 0;
    if(p_parent_depth!==other.p_parent_depth) return 0;
    if(p_flags!==other.p_flags) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.nor_nested(p_mode,
      p_four_byte,
      p_address,
      p_erase_en,
      p_quad,
      p_unit_bytes,
      p_erase_op,
      p_depth_op,
      p_flag_op,
      p_payload,
      p_polls,
      p_parent_depth,
      p_flags,
      p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_nor_nested_cmd) spi_nor_nested_seq;

class spi_discover_sfdp_cmd extends spi_service_item;
  `uvm_object_utils(spi_discover_sfdp_cmd)
  bit [1:0] p_mode; // input
  byte unsigned p_samples[$]; // input
  longint unsigned p_capacity; // output
  int unsigned p_page_bytes; // output
  byte unsigned p_map_id; // output
  longint unsigned p_limits[$]; // output
  bit [3:0] p_type_masks[$]; // output
  int p_status; // output
  function new(string name="spi_discover_sfdp_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_discover_sfdp_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_samples=src.p_samples;
    p_capacity=src.p_capacity;
    p_page_bytes=src.p_page_bytes;
    p_map_id=src.p_map_id;
    p_limits=src.p_limits;
    p_type_masks=src.p_type_masks;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_discover_sfdp_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_mode!==other.p_mode) return 0;
    if(p_samples!==other.p_samples) return 0;
    if(p_capacity!==other.p_capacity) return 0;
    if(p_page_bytes!==other.p_page_bytes) return 0;
    if(p_map_id!==other.p_map_id) return 0;
    if(p_limits!==other.p_limits) return 0;
    if(p_type_masks!==other.p_type_masks) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.discover_sfdp(p_mode,
      p_samples,
      p_capacity,
      p_page_bytes,
      p_map_id,
      p_limits,
      p_type_masks,
      p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_discover_sfdp_cmd) spi_discover_sfdp_seq;

class spi_erase_range_cmd extends spi_service_item;
  `uvm_object_utils(spi_erase_range_cmd)
  bit [1:0] p_mode; // input
  bit p_four_byte; // input
  bit p_dedicated_4byte; // input
  bit p_banked; // input
  byte unsigned p_select_op; // input
  byte unsigned p_read_bank_op; // input
  bit p_bank_wren; // input
  bit [39:0] p_start_addr; // input
  longint unsigned p_length; // input
  int unsigned p_max_commands; // input
  int unsigned p_polls; // input
  byte unsigned p_flag_op; // input
  bit p_execute_plan; // input
  byte unsigned p_opcodes[$]; // output
  int unsigned p_spans[$]; // output
  longint unsigned p_completed; // output
  int p_status; // output
  function new(string name="spi_erase_range_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_erase_range_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_four_byte=src.p_four_byte;
    p_dedicated_4byte=src.p_dedicated_4byte;
    p_banked=src.p_banked;
    p_select_op=src.p_select_op;
    p_read_bank_op=src.p_read_bank_op;
    p_bank_wren=src.p_bank_wren;
    p_start_addr=src.p_start_addr;
    p_length=src.p_length;
    p_max_commands=src.p_max_commands;
    p_polls=src.p_polls;
    p_flag_op=src.p_flag_op;
    p_execute_plan=src.p_execute_plan;
    p_opcodes=src.p_opcodes;
    p_spans=src.p_spans;
    p_completed=src.p_completed;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_erase_range_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_mode!==other.p_mode) return 0;
    if(p_four_byte!==other.p_four_byte || p_dedicated_4byte!==other.p_dedicated_4byte) return 0;
    if(p_banked!==other.p_banked) return 0;
    if(p_select_op!==other.p_select_op) return 0;
    if(p_read_bank_op!==other.p_read_bank_op) return 0;
    if(p_bank_wren!==other.p_bank_wren) return 0;
    if(p_start_addr!==other.p_start_addr) return 0;
    if(p_length!==other.p_length) return 0;
    if(p_max_commands!==other.p_max_commands) return 0;
    if(p_polls!==other.p_polls) return 0;
    if(p_flag_op!==other.p_flag_op) return 0;
    if(p_execute_plan!==other.p_execute_plan) return 0;
    if(p_opcodes!==other.p_opcodes) return 0;
    if(p_spans!==other.p_spans) return 0;
    if(p_completed!==other.p_completed) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.erase_range(p_mode,
      p_four_byte,
      p_banked,
      p_select_op,
      p_read_bank_op,
      p_bank_wren,
      p_start_addr,
      p_length,
      p_max_commands,
      p_polls,
      p_flag_op,
      p_execute_plan,
      p_opcodes,
      p_spans,
      p_completed,
      p_status,p_dedicated_4byte);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_erase_range_cmd) spi_erase_range_seq;

class spi_detect_sfdp_cmd extends spi_service_item;
  `uvm_object_utils(spi_detect_sfdp_cmd)
  bit [1:0] p_mode; // input
  bit p_four_byte; // input
  int unsigned p_variable_dummy; // input
  byte unsigned p_permitted[$]; // input
  byte unsigned p_samples[$]; // output
  longint unsigned p_capacity; // output
  int unsigned p_page_bytes; // output
  byte unsigned p_map_id; // output
  longint unsigned p_limits[$]; // output
  bit [3:0] p_type_masks[$]; // output
  int p_status; // output
  function new(string name="spi_detect_sfdp_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_detect_sfdp_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_four_byte=src.p_four_byte;
    p_variable_dummy=src.p_variable_dummy;
    p_permitted=src.p_permitted;
    p_samples=src.p_samples;
    p_capacity=src.p_capacity;
    p_page_bytes=src.p_page_bytes;
    p_map_id=src.p_map_id;
    p_limits=src.p_limits;
    p_type_masks=src.p_type_masks;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_detect_sfdp_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_mode!==other.p_mode) return 0;
    if(p_four_byte!==other.p_four_byte) return 0;
    if(p_variable_dummy!==other.p_variable_dummy) return 0;
    if(p_permitted!==other.p_permitted) return 0;
    if(p_samples!==other.p_samples) return 0;
    if(p_capacity!==other.p_capacity) return 0;
    if(p_page_bytes!==other.p_page_bytes) return 0;
    if(p_map_id!==other.p_map_id) return 0;
    if(p_limits!==other.p_limits) return 0;
    if(p_type_masks!==other.p_type_masks) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.detect_sfdp(p_mode,
      p_four_byte,
      p_variable_dummy,
      p_permitted,
      p_samples,
      p_capacity,
      p_page_bytes,
      p_map_id,
      p_limits,
      p_type_masks,
      p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_detect_sfdp_cmd) spi_detect_sfdp_seq;


class spi_nor_protection_cmd extends spi_service_item;
  `uvm_object_utils(spi_nor_protection_cmd)
  bit [1:0] p_mode; // input
  byte unsigned p_read_op; // input
  byte unsigned p_write_op; // input
  byte unsigned p_mask; // input
  byte unsigned p_value; // input
  int unsigned p_polls; // input
  logic [7:0] p_prior_value; // output
  logic [7:0] p_observed; // output
  int p_status; // output
  function new(string name="spi_nor_protection_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_nor_protection_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_read_op=src.p_read_op;
    p_write_op=src.p_write_op;
    p_mask=src.p_mask;
    p_value=src.p_value;
    p_polls=src.p_polls;
    p_prior_value=src.p_prior_value;
    p_observed=src.p_observed;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_nor_protection_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_mode!==other.p_mode) return 0;
    if(p_read_op!==other.p_read_op) return 0;
    if(p_write_op!==other.p_write_op) return 0;
    if(p_mask!==other.p_mask) return 0;
    if(p_value!==other.p_value) return 0;
    if(p_polls!==other.p_polls) return 0;
    if(p_prior_value!==other.p_prior_value) return 0;
    if(p_observed!==other.p_observed) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.nor_protection(p_mode,
      p_read_op,
      p_write_op,
      p_mask,
      p_value,
      p_polls,
      p_prior_value,
      p_observed,
      p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_nor_protection_cmd) spi_nor_protection_seq;

class spi_nor_block_lock_cmd extends spi_service_item;
  `uvm_object_utils(spi_nor_block_lock_cmd)
  bit [1:0] p_mode;
  logic [7:0] p_opcode=8'h3d;
  logic [23:0] p_address;
  int unsigned p_polls=128;
  logic p_locked;
  int p_status;
  function new(string name="spi_nor_block_lock_cmd"); super.new(name); endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_nor_block_lock_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode; p_opcode=src.p_opcode; p_address=src.p_address;
    p_polls=src.p_polls; p_locked=src.p_locked; p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_nor_block_lock_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    return p_mode==other.p_mode && p_opcode===other.p_opcode && p_address===other.p_address &&
           p_polls==other.p_polls && p_locked===other.p_locked && p_status==other.p_status &&
           super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.nor_winbond_block_lock(p_mode,p_opcode,p_address,p_polls,p_locked,p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_nor_block_lock_cmd) spi_nor_block_lock_seq;


class spi_guarded_erase_cmd extends spi_service_item;
  `uvm_object_utils(spi_guarded_erase_cmd)
  bit [1:0] p_mode; // input
  bit p_four_byte; // input
  bit p_banked; // input
  byte unsigned p_select_op; // input
  byte unsigned p_read_bank_op; // input
  bit p_bank_wren; // input
  bit [39:0] p_start_addr; // input
  longint unsigned p_length; // input
  int unsigned p_max_commands; // input
  int unsigned p_polls; // input
  byte unsigned p_flag_op; // input
  longint unsigned p_lock_first[$]; // input
  longint unsigned p_lock_limit[$]; // input
  byte unsigned p_guard_op; // input
  byte unsigned p_guard_mask; // input
  byte unsigned p_guard_code; // input
  longint unsigned p_first; // input
  longint unsigned p_limit; // input
  bit p_complement; // input
  bit p_skip_locked; // input
  bit p_execute_plan; // input
  logic [7:0] p_observed; // output
  bit [39:0] p_addresses[$]; // output
  byte unsigned p_opcodes[$]; // output
  int unsigned p_spans[$]; // output
  longint unsigned p_skipped; // output
  longint unsigned p_completed; // output
  int p_status; // output
  function new(string name="spi_guarded_erase_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_guarded_erase_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_four_byte=src.p_four_byte;
    p_banked=src.p_banked;
    p_select_op=src.p_select_op;
    p_read_bank_op=src.p_read_bank_op;
    p_bank_wren=src.p_bank_wren;
    p_start_addr=src.p_start_addr;
    p_length=src.p_length;
    p_max_commands=src.p_max_commands;
    p_polls=src.p_polls;
    p_flag_op=src.p_flag_op;
    p_lock_first=src.p_lock_first;
    p_lock_limit=src.p_lock_limit;
    p_guard_op=src.p_guard_op;
    p_guard_mask=src.p_guard_mask;
    p_guard_code=src.p_guard_code;
    p_first=src.p_first;
    p_limit=src.p_limit;
    p_complement=src.p_complement;
    p_skip_locked=src.p_skip_locked;
    p_execute_plan=src.p_execute_plan;
    p_observed=src.p_observed;
    p_addresses=src.p_addresses;
    p_opcodes=src.p_opcodes;
    p_spans=src.p_spans;
    p_skipped=src.p_skipped;
    p_completed=src.p_completed;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_guarded_erase_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_mode!==other.p_mode) return 0;
    if(p_four_byte!==other.p_four_byte) return 0;
    if(p_banked!==other.p_banked) return 0;
    if(p_select_op!==other.p_select_op) return 0;
    if(p_read_bank_op!==other.p_read_bank_op) return 0;
    if(p_bank_wren!==other.p_bank_wren) return 0;
    if(p_start_addr!==other.p_start_addr) return 0;
    if(p_length!==other.p_length) return 0;
    if(p_max_commands!==other.p_max_commands) return 0;
    if(p_polls!==other.p_polls) return 0;
    if(p_flag_op!==other.p_flag_op) return 0;
    if(p_lock_first!==other.p_lock_first) return 0;
    if(p_lock_limit!==other.p_lock_limit) return 0;
    if(p_guard_op!==other.p_guard_op) return 0;
    if(p_guard_mask!==other.p_guard_mask) return 0;
    if(p_guard_code!==other.p_guard_code) return 0;
    if(p_first!==other.p_first) return 0;
    if(p_limit!==other.p_limit) return 0;
    if(p_complement!==other.p_complement) return 0;
    if(p_skip_locked!==other.p_skip_locked) return 0;
    if(p_execute_plan!==other.p_execute_plan) return 0;
    if(p_observed!==other.p_observed) return 0;
    if(p_addresses!==other.p_addresses) return 0;
    if(p_opcodes!==other.p_opcodes) return 0;
    if(p_spans!==other.p_spans) return 0;
    if(p_skipped!==other.p_skipped) return 0;
    if(p_completed!==other.p_completed) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.guarded_erase(p_mode,
      p_four_byte,
      p_banked,
      p_select_op,
      p_read_bank_op,
      p_bank_wren,
      p_start_addr,
      p_length,
      p_max_commands,
      p_polls,
      p_flag_op,
      p_lock_first,
      p_lock_limit,
      p_guard_op,
      p_guard_mask,
      p_guard_code,
      p_first,
      p_limit,
      p_complement,
      p_skip_locked,
      p_execute_plan,
      p_observed,
      p_addresses,
      p_opcodes,
      p_spans,
      p_skipped,
      p_completed,
      p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_guarded_erase_cmd) spi_guarded_erase_seq;


class spi_nor_identity_cmd extends spi_service_item;
  `uvm_object_utils(spi_nor_identity_cmd)
  bit [1:0] p_mode=0;
  logic [7:0] p_opcode=8'h9f;
  bit p_device_first=0;
  logic [63:0] p_identity;
  int unsigned p_length;
  int p_status;

  function new(string name="spi_nor_identity_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_nor_identity_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode; p_opcode=src.p_opcode; p_device_first=src.p_device_first;
    p_identity=src.p_identity; p_length=src.p_length; p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_nor_identity_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    return p_mode==other.p_mode && p_opcode===other.p_opcode &&
           p_device_first==other.p_device_first &&
           p_identity===other.p_identity && p_length==other.p_length &&
           p_status==other.p_status && super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.nor_read_identity(p_mode,p_opcode,p_identity,p_length,p_status,p_device_first);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_nor_identity_cmd) spi_nor_identity_seq;

class spi_nor_quad_status_cmd extends spi_service_item;
  bit [1:0] p_mode;
  bit p_write,p_qe,p_volatile;
  time p_refresh_time=100ns;
  int unsigned p_polls=65536;
  logic [7:0] p_sr2;
  int p_status;
  `uvm_object_utils_begin(spi_nor_quad_status_cmd)
    `uvm_field_int(p_mode,UVM_DEFAULT)
    `uvm_field_int(p_write,UVM_DEFAULT)
    `uvm_field_int(p_qe,UVM_DEFAULT)
    `uvm_field_int(p_volatile,UVM_DEFAULT)
    `uvm_field_int(p_refresh_time,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
    `uvm_field_int(p_sr2,UVM_DEFAULT)
    `uvm_field_int(p_status,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="spi_nor_quad_status_cmd"); super.new(name); endfunction
  virtual task execute(virtual spi_if bus);
    if(p_write)
      bus.nor_set_qe(p_mode,p_qe,p_volatile,p_refresh_time,p_polls,p_sr2,p_status);
    else bus.nor_read_quad_status(p_mode,p_sr2,p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_nor_quad_status_cmd) spi_nor_quad_status_seq;

class spi_nor_sfdp_qe_cmd extends spi_service_item;
  bit [1:0] p_mode;
  bit p_qe=1;
  int unsigned p_polls=65536;
  logic [7:0] p_sr2_shadow='x;
  logic p_observed_qe;
  `uvm_object_utils_begin(spi_nor_sfdp_qe_cmd)
    `uvm_field_int(p_mode,UVM_DEFAULT)
    `uvm_field_int(p_qe,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
    `uvm_field_int(p_sr2_shadow,UVM_DEFAULT)
    `uvm_field_int(p_observed_qe,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="spi_nor_sfdp_qe_cmd"); super.new(name); endfunction
  virtual task execute(virtual spi_if bus);
    int rc;
    bus.nor_set_sfdp_qe(p_mode,p_qe,p_polls,p_observed_qe,rc,p_sr2_shadow);
    status=rc;
  endtask
endclass
typedef spi_service_seq #(spi_nor_sfdp_qe_cmd) spi_nor_sfdp_qe_seq;

class spi_nor_reset_cmd extends spi_service_item;
  `uvm_object_utils(spi_nor_reset_cmd)
  bit [1:0] p_mode=0;
  time p_recovery=30us,p_select_gap=50ns;
  int p_status;

  function new(string name="spi_nor_reset_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_nor_reset_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_recovery=src.p_recovery; p_select_gap=src.p_select_gap;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_nor_reset_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    return p_mode==other.p_mode && p_recovery===other.p_recovery && p_select_gap===other.p_select_gap &&
           p_status==other.p_status && super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.nor_soft_reset(p_mode,p_recovery,p_status,p_select_gap);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_nor_reset_cmd) spi_nor_reset_seq;

class spi_nor_power_cmd extends spi_service_item;
  `uvm_object_utils(spi_nor_power_cmd)
  bit [1:0] p_mode; // input
  bit [1:0] p_action; // input
  byte unsigned p_enter_cmd; // input
  byte unsigned p_exit_cmd; // input
  int unsigned p_dummy_bytes; // input
  int unsigned p_settle_ns; // input
  logic [7:0] p_signature; // output
  int p_status; // output
  function new(string name="spi_nor_power_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_nor_power_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_action=src.p_action;
    p_enter_cmd=src.p_enter_cmd;
    p_exit_cmd=src.p_exit_cmd;
    p_dummy_bytes=src.p_dummy_bytes;
    p_settle_ns=src.p_settle_ns;
    p_signature=src.p_signature;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_nor_power_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_mode!==other.p_mode) return 0;
    if(p_action!==other.p_action) return 0;
    if(p_enter_cmd!==other.p_enter_cmd) return 0;
    if(p_exit_cmd!==other.p_exit_cmd) return 0;
    if(p_dummy_bytes!==other.p_dummy_bytes) return 0;
    if(p_settle_ns!==other.p_settle_ns) return 0;
    if(p_signature!==other.p_signature) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.nor_power(p_mode,
      p_action,
      p_enter_cmd,
      p_exit_cmd,
      p_dummy_bytes,
      p_settle_ns,
      p_signature,
      p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_nor_power_cmd) spi_nor_power_seq;


class spi_word_stream_cmd extends spi_service_item;
  `uvm_object_utils(spi_word_stream_cmd)
  bit [1:0] p_mode; // input
  int unsigned p_lanes[$]; // input
  int unsigned p_widths[$]; // input
  int unsigned p_directions[$]; // input
  bit p_ddrs[$]; // input
  bit p_lsbs[$]; // input
  int unsigned p_gaps[$]; // input
  logic [31:0] p_tx[$]; // input
  logic [31:0] p_rx[$]; // output
  int unsigned p_offsets[$]; // output
  bit [1:0] p_flags[$]; // output
  int unsigned p_status; // output
  function bit set_words(input spi_service_types::word_t plan[$],input logic [31:0] tx[$]);
    longint unsigned chunks;
    if(!spi_service_types::valid_words(plan,0)) return 0;
    chunks=0;
    foreach(plan[i]) if(plan[i].direction inside {0,2}) chunks+=(plan[i].width+31)/32;
    if(chunks!=tx.size()) return 0;
    p_lanes.delete(); p_widths.delete(); p_directions.delete();
    p_ddrs.delete(); p_lsbs.delete(); p_gaps.delete();
    foreach(plan[i]) begin
      p_lanes.push_back(plan[i].lanes);
      p_widths.push_back(plan[i].width);
      p_directions.push_back(plan[i].direction);
      p_ddrs.push_back(plan[i].ddr);
      p_lsbs.push_back(plan[i].lsb);
      p_gaps.push_back(plan[i].gap);
    end
    p_tx=tx;
    return 1;
  endfunction
  function new(string name="spi_word_stream_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_word_stream_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_mode=src.p_mode;
    p_lanes=src.p_lanes;
    p_widths=src.p_widths;
    p_directions=src.p_directions;
    p_ddrs=src.p_ddrs;
    p_lsbs=src.p_lsbs;
    p_gaps=src.p_gaps;
    p_tx=src.p_tx;
    p_rx=src.p_rx;
    p_offsets=src.p_offsets;
    p_flags=src.p_flags;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_word_stream_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_mode!==other.p_mode) return 0;
    if(p_lanes!==other.p_lanes) return 0;
    if(p_widths!==other.p_widths) return 0;
    if(p_directions!==other.p_directions) return 0;
    if(p_ddrs!==other.p_ddrs) return 0;
    if(p_lsbs!==other.p_lsbs) return 0;
    if(p_gaps!==other.p_gaps) return 0;
    if(p_tx!==other.p_tx) return 0;
    if(p_rx!==other.p_rx) return 0;
    if(p_offsets!==other.p_offsets) return 0;
    if(p_flags!==other.p_flags) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.word_stream(p_mode,
      p_lanes,
      p_widths,
      p_directions,
      p_ddrs,
      p_lsbs,
      p_gaps,
      p_tx,
      p_rx,
      p_offsets,
      p_flags,
      p_status);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_word_stream_cmd) spi_word_stream_seq;


class spi_selection_train_cmd extends spi_service_item;
  `uvm_object_utils(spi_selection_train_cmd)
  spi_service_types::transfer_t p_train[$]; // inout
  int unsigned p_devices[$],p_setup_extra[$],p_hold_extra[$];
  int unsigned p_codes[$]; // output
  int unsigned p_completed; // output
  int unsigned p_status; // output
  function new(string name="spi_selection_train_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    spi_selection_train_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_train=src.p_train;
    p_devices=src.p_devices;
    p_setup_extra=src.p_setup_extra; p_hold_extra=src.p_hold_extra;
    p_codes=src.p_codes;
    p_completed=src.p_completed;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_selection_train_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_train!==other.p_train || p_devices!==other.p_devices ||
       p_setup_extra!==other.p_setup_extra || p_hold_extra!==other.p_hold_extra) return 0;
    if(p_codes!==other.p_codes) return 0;
    if(p_completed!==other.p_completed) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual spi_if bus);
    bus.selection_train(p_train,
      p_codes,
      p_completed,
      p_status,p_devices,p_setup_extra,p_hold_extra);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_selection_train_cmd) spi_selection_train_seq;

class spi_nor_quad_io_cmd extends spi_service_item;
  bit p_set_wrap,p_continue_read,p_qpi_control,p_qpi_read;
  bit p_check_qe;
  logic [7:0] p_parameters;
  bit [1:0] p_mode;
  byte unsigned p_opcode=8'heb;
  logic [23:0] p_address;
  logic [7:0] p_payload[$];
  int unsigned p_wrap_bytes,p_setup_extra,p_hold_extra;
  int p_status;
  `uvm_object_utils_begin(spi_nor_quad_io_cmd)
    `uvm_field_int(p_set_wrap,UVM_DEFAULT)
    `uvm_field_int(p_continue_read,UVM_DEFAULT)
    `uvm_field_int(p_qpi_control,UVM_DEFAULT)
    `uvm_field_int(p_check_qe,UVM_DEFAULT)
    `uvm_field_int(p_qpi_read,UVM_DEFAULT)
    `uvm_field_int(p_parameters,UVM_DEFAULT)
    `uvm_field_int(p_mode,UVM_DEFAULT)
    `uvm_field_int(p_opcode,UVM_DEFAULT)
    `uvm_field_int(p_address,UVM_DEFAULT)
    `uvm_field_queue_int(p_payload,UVM_DEFAULT)
    `uvm_field_int(p_wrap_bytes,UVM_DEFAULT)
    `uvm_field_int(p_setup_extra,UVM_DEFAULT)
    `uvm_field_int(p_hold_extra,UVM_DEFAULT)
    `uvm_field_int(p_status,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="spi_nor_quad_io_cmd");
    super.new(name);
  endfunction
  virtual task execute(virtual spi_if bus);
    if($countones({p_set_wrap,p_qpi_control,p_qpi_read})>1) p_status=1;
    else if(p_qpi_control)
      bus.nor_qpi_control(p_mode,p_opcode,p_parameters,p_status,p_setup_extra,p_hold_extra,p_check_qe);
    else if(p_qpi_read)
      bus.nor_qpi_read(p_mode,p_opcode,p_address,p_payload,p_status,p_setup_extra,p_hold_extra);
    else if(p_set_wrap) bus.nor_quad_wrap(p_mode,p_wrap_bytes,p_status,p_setup_extra,p_hold_extra);
    else bus.nor_quad_read(p_mode,p_opcode,p_address,p_continue_read,p_payload,p_status,
                           p_setup_extra,p_hold_extra);
    status=p_status;
  endtask
endclass
typedef spi_service_seq #(spi_nor_quad_io_cmd) spi_nor_quad_io_seq;
