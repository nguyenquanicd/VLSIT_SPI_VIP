package spi_passive_pkg;
  timeunit 1ns; timeprecision 1ps;
  import uvm_pkg::*;
  import spi_vip_pkg::*;
  `include "uvm_macros.svh"
  class spi_passive extends uvm_env;
    `uvm_component_utils(spi_passive)
    spi_agent agent;
    function new(string name,uvm_component parent); super.new(name,parent); endfunction
    function void build_phase(uvm_phase phase);
      spi_cfg cfg;
      super.build_phase(phase);
      cfg=new();
      if(!uvm_config_db #(virtual spi_if)::get(this,"","vif",cfg.vif))
        `uvm_fatal("VIF","Set vif at the environment instance")
      cfg.mode=UVM_PASSIVE;
      uvm_config_db #(spi_cfg)::set(this,"agent","cfg",cfg);
      agent=spi_agent::type_id::create("agent",this);
    endfunction
    
  endclass
endpackage
