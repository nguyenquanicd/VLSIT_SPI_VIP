class spi_monitor extends uvm_monitor;
  `uvm_component_utils(spi_monitor)
  spi_cfg cfg;
  uvm_analysis_port #(spi_sample) samples;
  function new(string name,uvm_component parent);
    super.new(name,parent); samples=new("samples",this);
  endfunction
  task run_phase(uvm_phase phase);
    spi_sample pkt;
    forever begin
      @(cfg.vif.mon);
      if(cfg.vif.mon.rst_n!==1) continue;
      pkt=spi_sample::type_id::create("pkt");
      pkt.stamp=$time;
      pkt.cs_n=cfg.vif.mon.cs_n;
      pkt.sclk=cfg.vif.mon.sclk;
      pkt.dq_out=cfg.vif.mon.dq_out;
      pkt.dq_oe=cfg.vif.mon.dq_oe;
      pkt.dq_in=cfg.vif.mon.dq_in;
      samples.write(pkt);
    end
  endtask
endclass
