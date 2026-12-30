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
