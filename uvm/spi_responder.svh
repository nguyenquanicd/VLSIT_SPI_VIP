// SPDX-License-Identifier: Apache-2.0
class spi_responder extends uvm_component;
  `uvm_component_utils(spi_responder)
  virtual spi_responder_if vif;
  uvm_analysis_port #(spi_responder_pkg::packet) observed;
  function new(string name,uvm_component parent);
    super.new(name,parent);
    observed=new("observed",this);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if(!uvm_config_db #(virtual spi_responder_if)::get(this,"","vif",vif))
      `uvm_fatal("VIF","Missing spi_responder_if")
  endfunction
  task post(spi_responder_pkg::packet response);
    spi_responder_pkg::packet snapshot;
    if(response==null) `uvm_fatal("REPLY","Null policy packet")
    snapshot=new response;
    vif.replies.put(snapshot);
  endtask
  function void post_key(input bit [63:0] k,input spi_responder_pkg::packet response);
    vif.post_key(k,response);
  endfunction
  task post_words(input spi_service_types::word_t plan[$],input int clock_mode=-1);
    vif.post_words(plan,clock_mode);
  endtask
  task post_phases(input spi_service_types::phase_t plan[$],input int clock_mode=-1);
    vif.post_phases(plan,clock_mode);
  endtask
  task run_phase(uvm_phase phase);
    spi_responder_pkg::packet p;
    fork
      vif.serve();
      forever begin
        vif.requests.get(p);
        observed.write(p);
      end
    join
  endtask
endclass
