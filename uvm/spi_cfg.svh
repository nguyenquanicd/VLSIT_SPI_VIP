class spi_cfg extends uvm_object;
  `uvm_object_utils(spi_cfg)
  virtual spi_if vif;
  uvm_active_passive_enum mode=UVM_PASSIVE;
  int unsigned max_cycles=200000;

  typedef struct {int unsigned lanes,bytes,dummy_edges; bit ddr,lsb;} monitor_phase_t;
  bit [1:0] monitor_mode;
  monitor_phase_t phases[$];
  spi_service_types::word_t word_plan[$];
  function void set_words(input bit [1:0] clock_mode,input spi_service_types::word_t plan[$]);
    if(!spi_service_types::valid_words(plan,0))
      `uvm_fatal("SPI_VIP_CFG","Invalid SPI word plan")
    phases.delete(); monitor_mode=clock_mode;
    word_plan=plan;
    foreach(word_plan[i]) word_plan[i].reply.delete();
  endfunction
  bit monitor_ddr,monitor_lsb,allow_partial_byte;
  int unsigned monitor_lanes=1;
  // Automatic decoding is used only when no explicit plan is installed.
  bit monitor_nor,monitor_four_byte,monitor_dedicated_4byte,monitor_bfpt_io;
  spi_service_types::nor_geometry monitor_bfpt_address[int unsigned];
  bit monitor_nvcr_four_byte_value[int unsigned],monitor_nvcr_apply_on_reset[int unsigned];
  function void set_sfdp_address_mode(input int unsigned device,input spi_service_types::nor_geometry map,
      input bit four_byte_value=1,apply_on_reset=1);
    monitor_bfpt_address.delete(device);
    monitor_nvcr_four_byte_value.delete(device); monitor_nvcr_apply_on_reset.delete(device);
    if(map!=null) begin
      monitor_bfpt_address[device]=map;
      monitor_nvcr_four_byte_value[device]=four_byte_value;
      monitor_nvcr_apply_on_reset[device]=apply_on_reset;
    end
  endfunction
  spi_service_types::nor_qer_t monitor_bfpt_qer[int unsigned];
  function void set_sfdp_qer(input int unsigned device,input spi_service_types::nor_geometry map);
    monitor_bfpt_qer.delete(device);
    if(map!=null && map.qer.supported) monitor_bfpt_qer[device]=map.qer;
  endfunction
  bit monitor_4bait_erase[bit [39:0]];
  spi_service_types::nor_io_t monitor_io_timing[bit [39:0]];
  bit monitor_4bait_quad_program[int unsigned];
  bit monitor_4bait_timing[int unsigned];
  function void set_sfdp_io(input int unsigned device,input spi_service_types::nor_geometry map);
    bit [39:0] obsolete[$];
    foreach(monitor_io_timing[key])
      if(key[39:8]==device) obsolete.push_back(key);
    foreach(obsolete[i]) monitor_io_timing.delete(obsolete[i]);
    monitor_4bait_quad_program.delete(device);
    monitor_4bait_timing.delete(device);
    if(map!=null) begin
      if(map.four_byte_ptr) monitor_4bait_timing[device]=1;
      foreach(map.io_timing[op]) monitor_io_timing[{device,op}]=map.io_timing[op];
      if(map.supports_4byte(8'h3e)) monitor_4bait_quad_program[device]=1;
    end
  endfunction
  function void set_4bait_erase(input int unsigned device,input spi_service_types::nor_geometry map);
    bit [39:0] obsolete[$];
    foreach(monitor_4bait_erase[key])
      if(key[39:8]==device) obsolete.push_back(key);
    foreach(obsolete[i]) monitor_4bait_erase.delete(obsolete[i]);
    if(map!=null)
      foreach(map.four_byte_sizes[op]) monitor_4bait_erase[{device,op}]=1;
  endfunction
  function bit monitor_dedicated_opcode(input int unsigned device,input logic [7:0] op);
    return spi_service_types::nor_dedicated_4byte(op) ||
           monitor_4bait_erase.exists({device,op}) ||
           (op===8'h3e && monitor_4bait_quad_program.exists(device));
  endfunction
  bit monitor_quad_io[int unsigned]; // enabled device chip selects
  bit monitor_nor_qe[int unsigned];
  bit monitor_nor_block_locks[int unsigned];
  bit monitor_nor_identity[int unsigned]; // enabled device chip selects
  typedef struct packed {
    bit [7:0] enter_cmd,exit_cmd;
    int unsigned dummy_bytes;
  } nor_power_profile_t;
  nor_power_profile_t monitor_nor_power[int unsigned];
  function void set_nor_power(input int unsigned device,input bit [7:0] enter_cmd=8'hb9,exit_cmd=8'hab,
                             input int unsigned dummy_bytes=3);
    if(enter_cmd==exit_cmd || dummy_bytes>255)
      `uvm_fatal("SPI_VIP_CFG","Invalid NOR power framing")
    monitor_nor_power[device]='{enter_cmd,exit_cmd,dummy_bytes};
  endfunction
  time monitor_nor_reset_recovery[int unsigned];
  bit monitor_nor_reset_four_byte[int unsigned];

  function void set_nor_reset(input int unsigned device,input time recovery=30us,
                              input bit default_four_byte=0);
    monitor_nor_reset_recovery[device]=recovery;
    monitor_nor_reset_four_byte[device]=default_four_byte;
  endfunction
  byte unsigned monitor_bank_read,monitor_bank_select,monitor_erase=8'h20;
  int unsigned drain_time_ns=0,decode_limit=200000;
  bit trace_en=0,en_monitor_ap=1,en_cov=1;
  function void set_plan(input bit [1:0] clock_mode,input spi_service_types::phase_t plan[$]);
    monitor_phase_t entry;
    monitor_mode=clock_mode;
    word_plan.delete(); phases.delete();
    foreach(plan[i]) begin
      entry.lanes=plan[i].lanes; entry.bytes=plan[i].bytes.size();
      entry.dummy_edges=plan[i].dummy_edges; entry.ddr=plan[i].ddr;
      entry.lsb=plan[i].lsb; phases.push_back(entry);
    end
  endfunction
  typedef struct {
    bit [1:0] clock_mode;
    monitor_phase_t phases[$];
    spi_service_types::word_t words[$];
  } layout_t;
  layout_t layouts[$];
  bit flush_layouts_on_reset;
  function bit queue_phases(input bit [1:0] clock_mode,input spi_service_types::phase_t plan[$]);
    layout_t layout;
    if(!plan.size()) return 0;
    layout.clock_mode=clock_mode;
    foreach(plan[i]) begin
      monitor_phase_t entry;
      if(!(plan[i].lanes inside {1,2,4,8})) return 0;
      entry='{plan[i].lanes,plan[i].bytes.size(),plan[i].dummy_edges,plan[i].ddr,plan[i].lsb};
      layout.phases.push_back(entry);
    end
    layouts.push_back(layout); return 1;
  endfunction
  function bit queue_words(input bit [1:0] clock_mode,input spi_service_types::word_t plan[$]);
    layout_t layout;
    if(!spi_service_types::valid_words(plan,0)) return 0;
    layout.clock_mode=clock_mode; layout.words=plan;
    foreach(layout.words[i]) layout.words[i].reply.delete();
    layouts.push_back(layout); return 1;
  endfunction
  virtual function void validate();
    if(vif==null || !max_cycles || !(mode inside {UVM_ACTIVE,UVM_PASSIVE})
       || !(monitor_lanes inside {1,2,4,8}))
      `uvm_fatal("SPI_VIP_CFG","Invalid interface, mode, watchdog or decoder format")
    foreach(phases[i]) if(!(phases[i].lanes inside {1,2,4,8}))
      `uvm_fatal("SPI_VIP_CFG","Invalid phase width")
  endfunction
  function new(string name="spi_cfg"); super.new(name); endfunction
endclass
