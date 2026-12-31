// item_done releases the completed, reset-aborted or timed-out request.
class spi_driver extends uvm_driver #(spi_item);
  `uvm_component_utils(spi_driver)
  spi_cfg cfg;
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  virtual function void pre_drive(spi_item item);
  endfunction
  virtual function void post_drive(spi_item item);
  endfunction
  task run_phase(uvm_phase phase);
    spi_service_item service;
    bit done,reset_seen;
    int unsigned saved_device;
    cfg.vif.idle();
    forever begin
      seq_item_port.get_next_item(req);
      saved_device=cfg.vif.selected_device;
      done=0; reset_seen=0; req.started=$time; req.aborted=0;
      req.result='0;
      req.status=0;
      req.responses.delete();
      pre_drive(req);
      fork
        begin
          do cfg.vif.tick(); while(cfg.vif.rst_n!==1);
          fork
            begin
              if(req.target_device!==-1 &&
                 ($isunknown(req.target_device) || req.target_device<0 ||
                  !cfg.vif.select_device(req.target_device))) begin
                req.status=1;
              end else if(req.inj!=spi_item::NO_FAULT) begin
                cfg.vif.idle();
                req.exp_chk_id=spi_chk_pkg::CHECK_ID;
                cfg.vif.cs_n=0; cfg.vif.sclk='x;
                cfg.vif.tick();
                cfg.vif.idle();
              end else if($cast(service,req)) service.execute(cfg.vif);
              else if(req.extended_mode)
                cfg.vif.transfer_block(req.opt_mode, req.opt_lanes, req.opt_bits_per_word, req.opt_lsb_first, req.opt_read_index, req.opt_dummy,
                                       req.words,req.masks,req.responses,req.status);
              else cfg.vif.transfer(req.data, req.width_sel, req.read_en, req.result);
              done=1;
            end
            begin wait(cfg.vif.rst_n!==1); reset_seen=1; end
          join_any
          disable fork;
        end
        repeat(cfg.max_cycles) cfg.vif.sample_edge();
      join_any
      disable fork;
      req.finished=$time;
      req.aborted=!done;
      if(!done) req.completion=reset_seen?spi_item::ABORTED_BY_RESET:spi_item::TIMEOUT;
      else req.completion=req.status?spi_item::ERROR:spi_item::OK;
      if(!done) begin
        req.status=4;
        cfg.vif.idle();
        cfg.vif.selected_device=saved_device;
        if(!reset_seen) `uvm_error("TIMEOUT","Transaction watchdog expired")
      end
      if(req.target_device!==-1) cfg.vif.selected_device=saved_device;
      post_drive(req);
      seq_item_port.item_done();
    end
  endtask
endclass
