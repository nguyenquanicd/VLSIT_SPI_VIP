class spi_driver extends uvm_driver #(spi_item);
  `uvm_component_utils(spi_driver)
  spi_cfg cfg;
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  task run_phase(uvm_phase phase);
    bit done;
    cfg.vif.idle();
    forever begin
      seq_item_port.get_next_item(req);
      done=0;
      req.status=0;
      req.responses.delete();
      fork
        begin
          do cfg.vif.tick(); while(cfg.vif.rst_n!==1);
          fork
            begin
              if(req.extended_mode)
                cfg.vif.transfer_block(req.opt_mode, req.opt_lanes, req.opt_bits_per_word, req.opt_lsb_first, req.opt_read_index, req.opt_dummy,
                                       req.words,req.masks,req.responses,req.status);
              else cfg.vif.transfer(req.data, req.width_sel, req.read_en, req.result);
              done=1;
            end
            wait(cfg.vif.rst_n!==1);
          join_any
          disable fork;
        end
        repeat(cfg.max_cycles) cfg.vif.sample_edge();
      join_any
      disable fork;
      req.aborted=!done;
      if(!done) begin
        req.status=4;
        cfg.vif.idle();
        `uvm_error("ABORT","Reset or timeout during request")
      end
      seq_item_port.item_done();
    end
  endtask
endclass
