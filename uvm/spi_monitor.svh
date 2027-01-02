// SPDX-License-Identifier: Apache-2.0
// New object per observation. No dependency on the driver or sequence item.
class spi_transfer extends uvm_sequence_item;
  time started,finished;
  bit aborted_by_reset,malformed,queued_layout;
  bit [1:0] clock_mode;
  int unsigned selected_device;
  longint unsigned start_cycle;
  logic [31:0] words[$];
  logic [7:0] returned[$];
  logic [7:0] enables[$];
  logic [39:0] nor_address;
  bit [39:0] nor_erase_base;
  int unsigned nor_erase_bytes;
  bit nor_address_valid,opcode_omitted,qpi;
  bit nor_reset_enable_seen,nor_reset_sequence,nor_reset_ignored;
  bit nor_sr2_valid;
  logic [7:0] nor_sr2='0;
  bit nor_lock_valid,nor_locked,nor_wps_valid,nor_wps;
  logic [63:0] nor_identity='0;
  int unsigned nor_identity_length;
  int unsigned wrap_bytes,nor_mode_width;
  logic [31:0] nor_mode_bits;
  longint unsigned valid_bits;
  string reason;
  `uvm_object_utils(spi_transfer)
  virtual function void do_copy(uvm_object rhs);
    spi_transfer source;
    if(!$cast(source,rhs) || source==null) begin
      `uvm_fatal("COPY","Unexpected transaction type")
      return;
    end
    super.do_copy(rhs);
    started=source.started;
    finished=source.finished;
    aborted_by_reset=source.aborted_by_reset;
    malformed=source.malformed;
    start_cycle=source.start_cycle;
    selected_device=source.selected_device;
    queued_layout=source.queued_layout; clock_mode=source.clock_mode;
    words=source.words;
    returned=source.returned;
    enables=source.enables;
    nor_address=source.nor_address;
    nor_erase_base=source.nor_erase_base; nor_erase_bytes=source.nor_erase_bytes;
    nor_address_valid=source.nor_address_valid;
    opcode_omitted=source.opcode_omitted; wrap_bytes=source.wrap_bytes; qpi=source.qpi;
    valid_bits=source.valid_bits;
    nor_identity=source.nor_identity; nor_identity_length=source.nor_identity_length;
    nor_sr2_valid=source.nor_sr2_valid; nor_sr2=source.nor_sr2;
    nor_lock_valid=source.nor_lock_valid; nor_locked=source.nor_locked;
    nor_wps_valid=source.nor_wps_valid; nor_wps=source.nor_wps;
    nor_reset_enable_seen=source.nor_reset_enable_seen;
    nor_reset_sequence=source.nor_reset_sequence; nor_reset_ignored=source.nor_reset_ignored;
    nor_mode_width=source.nor_mode_width; nor_mode_bits=source.nor_mode_bits;
    reason=source.reason;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_transfer other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(selected_device!=other.selected_device) return 0;
    if(clock_mode!=other.clock_mode || queued_layout!=other.queued_layout) return 0;
    if(words!==other.words) return 0;
    if(returned!==other.returned) return 0;
    if(enables!==other.enables) return 0;
    if(nor_address!==other.nor_address) return 0;
    if(nor_erase_base!=other.nor_erase_base || nor_erase_bytes!=other.nor_erase_bytes) return 0;
    if(nor_address_valid!==other.nor_address_valid || opcode_omitted!=other.opcode_omitted || qpi!=other.qpi ||
       wrap_bytes!=other.wrap_bytes) return 0;
    if(nor_reset_enable_seen!=other.nor_reset_enable_seen || nor_reset_sequence!=other.nor_reset_sequence ||
       nor_reset_ignored!=other.nor_reset_ignored) return 0;
    if(nor_identity!==other.nor_identity || nor_identity_length!=other.nor_identity_length) return 0;
    if(nor_sr2_valid!=other.nor_sr2_valid || nor_sr2!==other.nor_sr2) return 0;
    if(nor_lock_valid!=other.nor_lock_valid || nor_locked!=other.nor_locked ||
       nor_wps_valid!=other.nor_wps_valid || nor_wps!=other.nor_wps) return 0;
    if(valid_bits!==other.valid_bits || nor_mode_width!=other.nor_mode_width ||
       nor_mode_bits!==other.nor_mode_bits) return 0;
    return 1;
  endfunction
  virtual function string convert2string();
    string text; text="spi_transfer";
    text={text,$sformatf(" started=%0h",started)};
    text={text,$sformatf(" finished=%0h",finished)};
    text={text,$sformatf(" aborted_by_reset=%0h",aborted_by_reset)};
    text={text,$sformatf(" malformed=%0h",malformed)};
    text={text,$sformatf(" start_cycle=%0h",start_cycle)};
    foreach(words[i]) text={text,$sformatf(" words[%0d]=%0h",i,words[i])};
    foreach(returned[i]) text={text,$sformatf(" returned[%0d]=%0h",i,returned[i])};
    foreach(enables[i]) text={text,$sformatf(" enables[%0d]=%0h",i,enables[i])};
    text={text,$sformatf(" valid_bits=%0h nor_mode_width=%0d nor_mode_bits=%0h",
                         valid_bits,nor_mode_width,nor_mode_bits)};
    text={text,$sformatf(" nor_address=%0h",nor_address)};
    if(nor_erase_bytes)
      text={text,$sformatf(" nor_erase_base=%0h nor_erase_bytes=%0d",nor_erase_base,nor_erase_bytes)};
    text={text,$sformatf(" nor_address_valid=%0h opcode_omitted=%0d wrap_bytes=%0d",
                          nor_address_valid,opcode_omitted,wrap_bytes)};
    text={text,$sformatf(" selected_device=%0d qpi=%0d reset_enable=%0b reset_sequence=%0b reset_ignored=%0b",
                         selected_device,qpi,nor_reset_enable_seen,nor_reset_sequence,nor_reset_ignored)," ",reason};
    return text;
  endfunction
  virtual function void do_record(uvm_recorder recorder);
    super.do_record(recorder);
    recorder.record_field("started",started,$bits(started),UVM_HEX);
    recorder.record_field("finished",finished,$bits(finished),UVM_HEX);
    recorder.record_field("aborted_by_reset",aborted_by_reset,$bits(aborted_by_reset),UVM_HEX);
    recorder.record_field("malformed",malformed,$bits(malformed),UVM_HEX);
    recorder.record_field("start_cycle",start_cycle,$bits(start_cycle),UVM_HEX);
    foreach(words[i]) recorder.record_field($sformatf("words[%0d]",i),words[i],$bits(words[i]),UVM_HEX);
    foreach(returned[i]) recorder.record_field($sformatf("returned[%0d]",i),returned[i],$bits(returned[i]),UVM_HEX);
    foreach(enables[i]) recorder.record_field($sformatf("enables[%0d]",i),enables[i],$bits(enables[i]),UVM_HEX);
    recorder.record_field("valid_bits",valid_bits,$bits(valid_bits),UVM_HEX);
    recorder.record_field("nor_mode_width",nor_mode_width,32,UVM_DEC);
    recorder.record_field("nor_mode_bits",nor_mode_bits,32,UVM_HEX);
    recorder.record_field("nor_address",nor_address,$bits(nor_address),UVM_HEX);
    recorder.record_field("nor_erase_base",nor_erase_base,40,UVM_HEX);
    recorder.record_field("nor_erase_bytes",nor_erase_bytes,32,UVM_DEC);
    recorder.record_field("nor_address_valid",nor_address_valid,$bits(nor_address_valid),UVM_HEX);
    recorder.record_field("opcode_omitted",opcode_omitted,1,UVM_BIN);
    recorder.record_field("qpi",qpi,1,UVM_BIN);
    recorder.record_field("nor_reset_enable_seen",nor_reset_enable_seen,1,UVM_BIN);
    recorder.record_field("nor_reset_sequence",nor_reset_sequence,1,UVM_BIN);
    recorder.record_field("nor_reset_ignored",nor_reset_ignored,1,UVM_BIN);
    recorder.record_field("nor_identity",nor_identity,64,UVM_HEX);
    recorder.record_field("nor_identity_length",nor_identity_length,32,UVM_DEC);
    recorder.record_field("nor_sr2_valid",nor_sr2_valid,1,UVM_BIN);
    recorder.record_field("nor_sr2",nor_sr2,8,UVM_HEX);
    recorder.record_field("nor_lock_valid",nor_lock_valid,1,UVM_BIN);
    recorder.record_field("nor_locked",nor_locked,1,UVM_BIN);
    recorder.record_field("nor_wps_valid",nor_wps_valid,1,UVM_BIN);
    recorder.record_field("nor_wps",nor_wps,1,UVM_BIN);
    recorder.record_field("wrap_bytes",wrap_bytes,32,UVM_DEC);
    recorder.record_field("selected_device",selected_device,32,UVM_DEC);
    recorder.record_string("reason",reason);
  endfunction
  function new(string name="spi_transfer");
    super.new(name); started=$time;
  endfunction
endclass

class spi_monitor extends uvm_monitor;
  `uvm_component_utils(spi_monitor)
  spi_cfg cfg;
  uvm_analysis_port #(spi_sample) samples;
  typedef spi_transfer transfer_t;
  uvm_analysis_port #(transfer_t) transfers,internal_ap;
  uvm_analysis_port #(int unsigned) outstanding_ap;
  bit in_reset=1,await_deselect;
  int unsigned outstanding;
  longint unsigned cycle_count;
  protected transfer_t active_items[$];
  protected uvm_phase current_phase;
  function transfer_t begin_transfer(string label);
    transfer_t item;
    item=transfer_t::type_id::create(label);
    item.start_cycle=cycle_count;
    if(!outstanding) current_phase.raise_objection(this,"receiving");
    active_items.push_back(item);
    outstanding=active_items.size(); outstanding_ap.write(outstanding);
    return item;
  endfunction
  virtual function void post_observe(transfer_t item);
  endfunction
  function void publish(transfer_t item);
    int index;
    index=-1;
    foreach(active_items[j]) if(active_items[j]==item) begin index=j; break; end
    if(index<0) return;
    active_items.delete(index);
    item.finished=$time; outstanding=active_items.size();
    if(item.aborted_by_reset) item.reason="reset";
    else if(item.malformed && !item.reason.len()) item.reason="framing";
    internal_ap.write(item);
    post_observe(item);
    if(cfg.trace_en) `uvm_info("OBSERVED",item.convert2string(),UVM_MEDIUM)
    if(cfg.en_monitor_ap) transfers.write(item);
    outstanding_ap.write(outstanding);
    if(!outstanding) current_phase.drop_objection(this,"received");
  endfunction
  function void terminate_partial(bit reset,string reason="framing");
    while(active_items.size()) begin
      transfer_t partial;
      partial=active_items[0]; partial.aborted_by_reset=reset; partial.malformed=!reset; partial.reason=reason;
      publish(partial);
    end
    foreach(nvcr_write_pending_readback[device]) observed_nvcr_width.delete(device);
    flush_decoder();
    if(reset) foreach(observed_nvcr_width[device])
      if(cfg.monitor_bfpt_address.exists(device)) observed_four_byte[device]=observed_nvcr_width[device];
  endfunction
  function new(string name,uvm_component parent);
    super.new(name,parent); transfers=new("transfers",this);
    internal_ap=new("internal_ap",this);
    outstanding_ap=new("outstanding_ap",this); samples=new("samples",this);
  endfunction
  task run_phase(uvm_phase phase);
    spi_sample pkt;
    current_phase=phase;
    if(cfg.drain_time_ns) phase.phase_done.set_drain_time(this,cfg.drain_time_ns*1ns);
    flush_decoder();
    forever begin
      @(cfg.vif.mon);
      cycle_count++;
      if(cfg.vif.mon.rst_n!==1) begin
        if(!in_reset) begin
          terminate_partial(1);
          if(cfg.flush_layouts_on_reset) cfg.layouts.delete();
        end
        await_deselect=cfg.vif.mon.cs_n!==1;
        in_reset=1; continue;
      end
      in_reset=0;
      if(cfg.decode_limit && active_items.size() &&
         cycle_count-active_items[0].start_cycle>=cfg.decode_limit)
        begin terminate_partial(0,"timeout"); await_deselect=1; end
      pkt=spi_sample::type_id::create("pkt");
      pkt.stamp=$time;
      pkt.cs_n=cfg.vif.mon.cs_n;
      pkt.selected_device=cfg.vif.mon.selected_device;
      pkt.sclk=cfg.vif.mon.sclk;
      pkt.dq_out=cfg.vif.mon.dq_out;
      pkt.dq_oe=cfg.vif.mon.dq_oe;
      pkt.dq_in=cfg.vif.mon.dq_in;
      decode_step(pkt);
      samples.write(pkt);
    end
  endtask

  spi_cfg::layout_t layout;
  transfer_t frame;
  logic last_sclk;
  int phase_index,byte_index,position;
  int unsigned dummy;
  logic [7:0] observed_bank[int unsigned];
  bit observed_four_byte[int unsigned],nor_reset_armed[int unsigned];
  bit observed_address_wel[int unsigned];
  bit observed_nvcr_width[int unsigned],nvcr_write_pending_readback[int unsigned];
  realtime nor_reset_ready_at[int unsigned];
  bit auto_nor,auto_quad,auto_identity;
  spi_service_types::nor_id_layout_t identity_layout;
  byte unsigned quad_next[int unsigned];
  int unsigned quad_wrap[int unsigned],qpi_wrap[int unsigned];
  bit qpi_devices[int unsigned];
  bit observed_qe[int unsigned];
  byte unsigned qpi_parameter[int unsigned];
  int address_count;
  // Bank writes can be ignored by a busy or locked peer. Only readback
  // establishes the selected bank for passive observation.
  function bit observe_nor_reset(input int unsigned device,input logic [7:0] op);
    bit armed;
    if(!cfg.monitor_nor_reset_recovery.exists(device)) return 0;
    armed=nor_reset_armed.exists(device);
    nor_reset_armed.delete(device);
    if(frame.nor_reset_ignored) return 1;
    if(frame.opcode_omitted || $isunknown(op)) return 0;
    if(!(op inside {8'h66,8'h99})) begin
      if(!cfg.monitor_bfpt_address.exists(device) && !frame.qpi && !frame.malformed &&
         !position && frame.words.size()==1 &&
         (op inside {8'hb7,8'he9})) observed_four_byte[device]=op==8'hb7;
      return 0;
    end
    if(frame.malformed || position || frame.words.size()!=1 ||
       (op==8'h99 && !armed)) begin
      frame.nor_reset_ignored=1;
      return 1;
    end
    if(op==8'h66) begin
      frame.nor_reset_enable_seen=1;
      nor_reset_armed[device]=1;
    end else begin
      frame.nor_reset_sequence=1;
      nor_reset_ready_at[device]=$realtime+cfg.monitor_nor_reset_recovery[device];
      observed_four_byte[device]=cfg.monitor_nor_reset_four_byte[device];
      if(cfg.monitor_bfpt_address.exists(device) && cfg.monitor_bfpt_address[device].address_mode!=1)
        observed_four_byte[device]=(cfg.monitor_bfpt_address[device].address_mode==2);
      else if(cfg.monitor_bfpt_address.exists(device) && observed_nvcr_width.exists(device) &&
              !nvcr_write_pending_readback.exists(device))
        observed_four_byte[device]=observed_nvcr_width[device];
      if(nvcr_write_pending_readback.exists(device)) observed_nvcr_width.delete(device);
      nvcr_write_pending_readback.delete(device);
      observed_bank[device]=0;
      observed_address_wel.delete(device);
      observed_qe.delete(device);
      qpi_devices.delete(device); qpi_parameter.delete(device); qpi_wrap.delete(device);
      quad_next.delete(device); quad_wrap.delete(device);
    end
    return 1;
  endfunction

  function void observe_bfpt_address_mode(input int unsigned device,input logic [7:0] op);
    spi_service_types::nor_geometry map;
    bit direct_command,requires_wren,requested;
    if(!cfg.monitor_bfpt_address.exists(device) || frame.opcode_omitted || frame.qpi ||
       frame.malformed || position || $isunknown(op)) return;
    map=cfg.monitor_bfpt_address[device];
    case(op)
      8'h06,8'h04: if(frame.words.size()==1) observed_address_wel[device]=(op==8'h06);
      8'h05: if(frame.returned.size()>=2 && !$isunknown(frame.returned[1][1]))
        observed_address_wel[device]=frame.returned[1][1];
      8'hb7,8'he9: begin
        requested=(op==8'hb7);
        direct_command=requested?map.address_switch.enter_direct:map.address_switch.exit_direct;
        requires_wren=requested?map.address_switch.enter_wren:map.address_switch.exit_wren;
        if(frame.words.size()!=1 || map.address_mode!=1 ||
           !(direct_command || (requires_wren && observed_address_wel.exists(device) &&
                               observed_address_wel[device]))) begin
          frame.malformed=1; frame.reason="Unqualified BFPT address mode command";
        end else observed_four_byte[device]=requested;
      end
      8'h16,8'h17: if(map.address_mode==1 && (map.address_switch.enter_bar || map.address_switch.exit_bar)) begin
        logic [7:0] bar;
        bar='x;
        if(op==8'h16 && frame.returned.size()>=2) bar=frame.returned[1][7:0];
        else if(op==8'h17 && frame.words.size()==2) bar=frame.words[1][7:0];
        if(!$isunknown(bar)) begin
          if(op==8'h16 || bar[7]==(address_count==4) ||
             (bar[7]?map.address_switch.enter_bar:map.address_switch.exit_bar)) begin
            observed_four_byte[device]=bar[7];
            observed_bank[device]={1'b0,bar[6:0]};
          end else begin
            frame.malformed=1; frame.reason="Unsupported BFPT bank register mode change";
          end
        end else begin frame.malformed=1; frame.reason="Incomplete BFPT bank register"; end
      end
      8'hc8: if(map.address_switch.enter_ear || map.address_switch.exit_ear) begin
        if(frame.returned.size()>=2 && !$isunknown(frame.returned[1][7:0]))
          observed_bank[device]=frame.returned[1][7:0];
        else begin
          observed_bank.delete(device);
          frame.malformed=1; frame.reason="Incomplete extended address register read";
        end
      end
      8'hc5: if(map.address_switch.enter_ear || map.address_switch.exit_ear) begin
        observed_bank.delete(device);
        if(frame.words.size()!=2 || $isunknown(frame.words[1][7:0]) ||
           !observed_address_wel.exists(device) || !observed_address_wel[device] ||
           (!map.address_switch.enter_ear && frame.words[1][7:0]!==8'h00)) begin
          frame.malformed=1; frame.reason="Unqualified extended address register write";
        end
        observed_address_wel.delete(device);
      end
      8'hb1,8'hb5: if(map.address_mode==1 && (map.address_switch.enter_nvcr || map.address_switch.exit_nvcr)) begin
        if(op==8'hb1) begin
          if(frame.words.size()!=3 || $isunknown({frame.words[1][7:0],frame.words[2][7:0]}) ||
             !observed_address_wel.exists(device) || !observed_address_wel[device]) begin
            frame.malformed=1; frame.reason="Unqualified NVCR write";
          end else begin
            requested=(frame.words[1][0]==cfg.monitor_nvcr_four_byte_value[device]);
            if(!(requested?map.address_switch.enter_nvcr:map.address_switch.exit_nvcr)) begin
              frame.malformed=1; frame.reason="Unsupported NVCR address mode change";
            end else nvcr_write_pending_readback[device]=1;
          end
          observed_address_wel.delete(device);
        end else if(frame.returned.size()<3 || $isunknown({frame.returned[1][7:0],frame.returned[2][7:0]})) begin
          frame.malformed=1; frame.reason="Incomplete or unknown NVCR read";
        end else begin
          requested=(frame.returned[1][0]==cfg.monitor_nvcr_four_byte_value[device]);
          observed_nvcr_width[device]=requested;
          if(nvcr_write_pending_readback.exists(device) && !cfg.monitor_nvcr_apply_on_reset[device])
            observed_four_byte[device]=requested;
          nvcr_write_pending_readback.delete(device);
        end
      end
      default: observed_address_wel.delete(device);
    endcase
  endfunction

  function bit observe_nor_power(input int unsigned device,input logic [7:0] op);
    spi_cfg::nor_power_profile_t profile;
    int unsigned first_id;
    if(!cfg.monitor_nor_power.exists(device) || frame.opcode_omitted || $isunknown(op)) return 0;
    profile=cfg.monitor_nor_power[device];
    if(!(op inside {profile.enter_cmd,profile.exit_cmd})) return 0;
    first_id=1+profile.dummy_bytes;
    if(frame.malformed || position || frame.enables[0][7:0]!==8'hff ||
       (frame.words.size()!=1 && (op==profile.enter_cmd || frame.words.size()<=first_id))) begin
      frame.malformed=1; frame.reason="Invalid NOR power-down or release framing";
      return 1;
    end
    if(frame.words.size()==1) return 1;
    for(int i=first_id;i<frame.words.size();i++) begin
      if((frame.qpi && frame.enables[i][7:0]!==0) || $isunknown(frame.returned[i][7:0]) ||
         frame.returned[i][7:0]!==frame.returned[first_id][7:0]) begin
        frame.malformed=1; frame.reason="Invalid NOR electronic signature phase";
        return 1;
      end
    end
    frame.nor_identity=64'(frame.returned[first_id][7:0]);
    frame.nor_identity_length=1;
    return 1;
  endfunction

  function bit observe_nor_block_lock(input int unsigned device,input logic [7:0] op);
    int unsigned count;
    if(!cfg.monitor_nor_block_locks.exists(device) || !cfg.monitor_nor_block_locks[device] ||
       frame.opcode_omitted || $isunknown(op) ||
       !(spi_service_types::nor_block_lock_opcode(op) || op inside {8'h11,8'h15})) return 0;
    case(op)
      8'h11,8'h15: count=2;
      8'h36,8'h39: count=4;
      8'h3d: count=5;
      default: count=1;
    endcase
    if(position || frame.words.size()<count || (op!=8'h15 && frame.words.size()!=count)) begin
      frame.malformed=1; frame.reason="Invalid NOR block lock or WPS frame length";
    end
    if(frame.malformed) return 1;
    if(op inside {8'h36,8'h39,8'h3d}) begin
      frame.nor_address={16'b0,frame.words[1][7:0],frame.words[2][7:0],frame.words[3][7:0]};
      frame.nor_address_valid=!$isunknown(frame.nor_address);
      if(!frame.nor_address_valid) begin frame.malformed=1; frame.reason="Unknown NOR lock address"; end
    end
    if(op==8'h3d || op==8'h15) begin
      int unsigned offset,bit_index;
      offset=count-1; bit_index=op==8'h3d?0:2;
      if($isunknown(frame.returned[offset][bit_index]) || (frame.qpi && frame.enables[offset]!==0)) begin
        frame.malformed=1; frame.reason="Unknown or host-driven NOR lock status";
      end else if(!frame.malformed) begin
        if(op==8'h3d) begin frame.nor_lock_valid=1; frame.nor_locked=frame.returned[offset][0]; end
        else begin frame.nor_wps_valid=1; frame.nor_wps=frame.returned[offset][2]; end
      end
    end else if(op==8'h11 && $isunknown(frame.words[1][2])) begin
      frame.malformed=1; frame.reason="Unknown NOR WPS write";
    end
    return 1;
  endfunction

  function void finish_nor();
    logic [7:0] op;
    int unsigned device;
    device=frame.selected_device;
    op=frame.words.size()?frame.words[0][7:0]:'x;
    if(observe_nor_reset(device,op)) return;
    if(!frame.words.size()) return;
    if(observe_nor_power(device,op)) return;
    if(observe_nor_block_lock(device,op)) return;
    observe_bfpt_address_mode(device,op);
    if(cfg.monitor_bfpt_qer.exists(device) && !frame.opcode_omitted) begin
      spi_service_types::nor_qer_t qer;
      logic [7:0] qe_read_op;
      qer=cfg.monitor_bfpt_qer[device];
      qe_read_op=qer.qe_in_sr1 ? 8'h05 : qer.read_sr2;
      if(!qer.write_bytes) observed_qe[device]=1;
      else if(!frame.qpi && op===qer.write_op) observed_qe.delete(device);
      if(qe_read_op && op===qe_read_op) begin
        if(frame.malformed || position || frame.returned.size()<2 || $isunknown(frame.returned[1])) begin
          observed_qe.delete(device);
          frame.malformed=1; frame.reason="Incomplete or unknown BFPT Quad Enable status";
        end else begin
          observed_qe[device]=|(frame.returned[1][7:0] & qer.qe_mask);
          if(!qer.qe_in_sr1) begin frame.nor_sr2_valid=1; frame.nor_sr2=frame.returned[1][7:0]; end
        end
        return;
      end
      if(!frame.qpi && op===8'h38 && qe_read_op &&
         (!observed_qe.exists(device) || !observed_qe[device])) begin
        frame.malformed=1; frame.reason="QPI entry without observed Quad Enable";
        return;
      end
    end else if(cfg.monitor_nor_qe.exists(device) && cfg.monitor_nor_qe[device] && !frame.opcode_omitted) begin
      if(!frame.qpi && op===8'h31) observed_qe.delete(device);
      if(op===8'h35) begin
        if(frame.malformed || position || frame.returned.size()<2 ||
           $isunknown(frame.returned[1]) || (frame.qpi && frame.enables[1][7:0]!==0)) begin
          frame.malformed=1; frame.reason="Incomplete or unknown NOR status register 2";
          observed_qe.delete(device);
        end else begin
          frame.nor_sr2_valid=1; frame.nor_sr2=frame.returned[1];
          observed_qe[device]=frame.nor_sr2[1];
        end
        return;
      end
      if(op inside {8'h75,8'h7a}) begin
        if(frame.words.size()!=1 || position || frame.enables[0][7:0]!==8'hff) begin
          frame.malformed=1; frame.reason="Invalid Winbond NOR suspend or resume frame";
        end
        return;
      end
      if(!frame.qpi && op===8'h38 &&
         (!observed_qe.exists(device) || !observed_qe[device])) begin
        frame.malformed=1; frame.reason="QPI entry without observed Quad Enable";
        return;
      end
    end
    if(identity_layout.result_bytes) begin
      int first_result;
      first_result=identity_layout.header_bytes;
      if(frame.malformed || position || dummy ||
         !spi_service_types::nor_id_header_valid(frame.words,identity_layout) ||
         frame.returned.size()<first_result+identity_layout.result_bytes) begin
        frame.malformed=1; frame.reason="Incomplete or malformed NOR identity response";
        return;
      end
      for(int i=0;i<identity_layout.result_bytes;i++) begin
        if($isunknown(frame.returned[first_result+i]) ||
           (identity_layout.lanes>1 && frame.enables[first_result+i][7:0]!==0)) begin
          frame.nor_identity='0;
          frame.malformed=1; frame.reason="Unknown or host-driven NOR identity data";
          return;
        end
        frame.nor_identity=(frame.nor_identity<<8)|frame.returned[first_result+i];
      end
      frame.nor_identity_length=identity_layout.result_bytes;
      return;
    end
    if(auto_quad && !sfdp_io.lanes) begin
      if((!frame.qpi && op===8'h38) || (frame.qpi && op inside {8'hff,8'hc0,8'h0b,8'h0c})) begin
        finish_qpi(op);
        return;
      end
      if(spi_service_types::nor_mode_lanes(op,frame.qpi) || (!frame.qpi && op===8'h77)) begin
        finish_quad(op);
        return;
      end
      if(frame.qpi && !spi_service_types::qpi_basic_opcode(op)) begin
        frame.malformed=1; frame.reason="Unsupported QPI opcode"; return;
      end
    end
    if(op===cfg.monitor_bank_select) observed_bank.delete(device);
    if(frame.malformed) return;
    if(frame.qpi && spi_service_types::nor_qpi_block_bytes(op)) begin
      if(position || frame.words.size()!=4 ||
         $isunknown({frame.words[1][7:0],frame.words[2][7:0],frame.words[3][7:0]})) begin
        frame.malformed=1; frame.reason="Invalid QPI erase address framing"; return;
      end
      foreach(frame.enables[i]) if(frame.enables[i]!==8'hff) begin
        frame.malformed=1; frame.reason="Undriven QPI erase field"; return;
      end
      frame.nor_address={16'b0,frame.words[1][7:0],frame.words[2][7:0],frame.words[3][7:0]};
      frame.nor_address_valid=1;
      frame.nor_erase_bytes=spi_service_types::nor_qpi_block_bytes(op);
      frame.nor_erase_base=frame.nor_address-frame.nor_address%frame.nor_erase_bytes;
      return;
    end
    if(op===cfg.monitor_bank_read && frame.returned.size()>=2)
      observed_bank[device]=frame.returned[1];
    if(cfg.monitor_dedicated_4byte && !frame.qpi &&
       cfg.monitor_dedicated_opcode(frame.selected_device,op)) begin
      if(frame.words.size()<(op===8'h3e ? 6 : 5) || dummy || position || mode_clocks_left) begin
        frame.malformed=1; frame.reason="Incomplete dedicated four-byte NOR header"; return;
      end
      frame.nor_address={8'b0,frame.words[1][7:0],frame.words[2][7:0],
                         frame.words[3][7:0],frame.words[4][7:0]};
      frame.nor_address_valid=!$isunknown(frame.nor_address);
    end else if(sfdp_io.lanes || op inside {8'h03,8'h0b,8'h6b,8'h02,8'h32,cfg.monitor_erase}) begin
      bit register_banked;
      if(frame.words.size()<=address_count || dummy || (sfdp_io.lanes && (position || mode_clocks_left))) begin
        frame.malformed=1; frame.reason="Incomplete NOR header"; return;
      end
      if(cfg.monitor_bfpt_address.exists(device)) begin
        spi_service_types::nor_address_switch_t methods;
        methods=cfg.monitor_bfpt_address[device].address_switch;
        register_banked=methods.enter_bar || methods.exit_bar || methods.enter_ear || methods.exit_ear;
      end
      if(address_count==4 && register_banked) frame.nor_address=0;
      else if((sfdp_io.lanes || cfg.monitor_bfpt_address.exists(device)) &&
              !cfg.monitor_bank_read && !register_banked) frame.nor_address=0;
      else frame.nor_address=frame.qpi?0:(observed_bank.exists(device)?observed_bank[device]:8'hxx);
      for(int i=1;i<=address_count;i++)
        frame.nor_address=(frame.nor_address<<8)|frame.words[i][7:0];
      frame.nor_address_valid=!$isunknown(frame.nor_address);
    end
  endfunction
  function void finish_qpi(input logic [7:0] op);
    int unsigned device,want;
    device=frame.selected_device;
    if(frame.malformed || position || dummy) begin
      frame.malformed=1; frame.reason="Incomplete QPI selection"; return;
    end
    want=op===8'hc0 ? 2:1;
    if(op inside {8'h0b,8'h0c}) begin
      if(frame.words.size()<4 || $isunknown({frame.words[1][7:0],frame.words[2][7:0],frame.words[3][7:0]})) begin
        frame.malformed=1; frame.reason="Incomplete QPI read address"; return;
      end
      frame.nor_address={16'b0,frame.words[1][7:0],frame.words[2][7:0],frame.words[3][7:0]};
      frame.nor_address_valid=1;
      if(op===8'h0c) frame.wrap_bytes=qpi_wrap.exists(device)?qpi_wrap[device]:8;
      return;
    end
    if(frame.words.size()!=want ||
       (op===8'hc0 && $isunknown({frame.words[1][5:4],frame.words[1][1:0]}))) begin
      frame.malformed=1; frame.reason="Invalid QPI command length or parameters"; return;
    end
    case(op)
      8'h38: begin qpi_devices[device]=1; qpi_parameter[device]=0; end
      8'hff: begin qpi_devices.delete(device); qpi_parameter.delete(device); end
      8'hc0: begin
        qpi_parameter[device]=frame.words[1][7:0];
        qpi_wrap[device]=spi_service_types::qpi_wrap_bytes(qpi_parameter[device]);
        if(quad_wrap.exists(device) && quad_wrap[device]) quad_wrap[device]=qpi_wrap[device];
      end
      default: ;
    endcase
  endfunction

  function void finish_quad(input logic [7:0] op);
    int unsigned device;
    logic [23:0] origin;
    if(frame.malformed || position || dummy || frame.words.size()<5) begin
      frame.malformed=1; frame.reason="Incomplete Quad I/O selection";
      return;
    end
    device=frame.selected_device;
    if(op===8'h77) begin
      if(frame.words.size()!=5 || $isunknown(frame.words[4][6:4])) begin
        frame.malformed=1; frame.reason="Invalid Quad I/O wrap setting";
      end else begin
        quad_wrap[device]=spi_service_types::quad_io_wrap_bytes(frame.words[4][7:0]);
        qpi_wrap[device]=8<<frame.words[4][6:5];
      end
      return;
    end
    origin={frame.words[1][7:0],frame.words[2][7:0],frame.words[3][7:0]};
    if(!spi_service_types::quad_io_aligned(op,origin) || $isunknown(frame.words[4][5:4])) begin
      frame.malformed=1; frame.reason="Invalid Quad I/O address or mode bits";
      return;
    end
    frame.nor_address={16'b0,origin}; frame.nor_address_valid=1;
    if(!frame.qpi && op inside {8'heb,8'he7} && quad_wrap.exists(device))
      frame.wrap_bytes=quad_wrap[device];
    if(frame.words[4][5:4]==2'b10) quad_next[device]=op;
    else quad_next.delete(device);
  endfunction

  function void flush_decoder();
    observed_bank.delete(); observed_four_byte.delete(); observed_qe.delete();
    observed_address_wel.delete();
    nvcr_write_pending_readback.delete();
    nor_reset_armed.delete(); nor_reset_ready_at.delete();
    quad_next.delete(); quad_wrap.delete();
    qpi_devices.delete(); qpi_parameter.delete(); qpi_wrap.delete();
    frame=null; last_sclk=0;
  endfunction

  bit skip_trailing,skip_launch;
  spi_service_types::nor_io_t sfdp_io;
  int unsigned mode_clocks_left;
  function void advance_phase();
    while(phase_index<layout.phases.size() && !dummy && !layout.phases[phase_index].bytes) begin
      phase_index++;
      if(phase_index<layout.phases.size()) dummy=layout.phases[phase_index].dummy_edges;
    end
    skip_launch=layout.clock_mode[0];
  endfunction
  // Store each logical word low byte first, independently of serial order.
  function void decode_word_edge(spi_sample p);
    int unsigned n,idx,size_bits,dir;
    logic [7:0] expected_oe;
    if(phase_index>=layout.words.size()) begin
      frame.malformed=1; frame.reason="extra word data"; return;
    end
    n=layout.words[phase_index].lanes;
    size_bits=layout.words[phase_index].width;
    dir=layout.words[phase_index].direction;
    if(dummy) begin
      if(p.dq_oe!==0) begin frame.malformed=1; frame.reason="driven gap"; end
      dummy--;
      if(!dummy && !size_bits) phase_index++;
      return;
    end
    if(!layout.words[phase_index].ddr) begin
      if(skip_launch) begin skip_launch=0; return; end
      skip_launch=layout.clock_mode[0];
      skip_trailing=!layout.clock_mode[0];
    end
    expected_oe=(dir inside {0,2})?((1<<n)-1):0;
    if(p.dq_oe!==expected_oe) begin frame.malformed=1; frame.reason="word direction"; end
    if(!position) begin
      byte_index=frame.words.size();
      repeat((size_bits+7)/8) begin
        frame.words.push_back(0); frame.returned.push_back(0); frame.enables.push_back(0);
      end
    end
    idx=layout.words[phase_index].lsb?position:size_bits-n-position;
    for(int k=0;k<n;k++) begin
      int unsigned b,pos;
      b=byte_index+(idx+k)/8; pos=(idx+k)%8;
      frame.words[b][pos]=p.dq_out[k];
      frame.returned[b][pos]=p.dq_in[(n==1 && dir!=3)?1:k];
      frame.enables[b][pos]=p.dq_oe[k];
    end
    frame.valid_bits+=n; position+=n;
    if(position==size_bits) begin
      position=0; phase_index++; skip_launch=layout.clock_mode[0];
      if(phase_index<layout.words.size()) dummy=layout.words[phase_index].gap;
    end
  endfunction

  function void decode_step(spi_sample p);

    bit transition,leading,ddr,lsb;
    int width,index;
    transition=last_sclk!==p.sclk; last_sclk=p.sclk;
    if(await_deselect) begin
      if(p.cs_n===1) await_deselect=0;
      return;
    end
    if(p.cs_n!==0) begin
      if(frame!=null) begin
        frame.malformed|=(!cfg.allow_partial_byte && position!=0) ||
          (phase_index<layout.phases.size()) || (phase_index<layout.words.size()) || skip_trailing || p.cs_n!==1;
        if(auto_nor) finish_nor();
        else nor_reset_armed.delete(frame.selected_device);
        publish(frame); frame=null;
      end
      return;
    end
    if(frame==null) begin
      frame=begin_transfer("cs");
      frame.selected_device=p.selected_device;
      if($isunknown(p.selected_device)) begin
        frame.malformed=1; frame.reason="Unknown device at CS assertion";
      end
      frame.queued_layout=cfg.layouts.size()!=0;
      if(frame.queued_layout) layout=cfg.layouts.pop_front();
      else begin
        layout.phases=cfg.phases; layout.words=cfg.word_plan;
        layout.clock_mode=cfg.monitor_mode;
      end
      frame.clock_mode=layout.clock_mode;
      if(frame.queued_layout && p.sclk!==layout.clock_mode[1]) begin
        frame.malformed=1; frame.reason="CS asserted with wrong SCLK polarity";
      end
      auto_nor=cfg.monitor_nor && !layout.phases.size() && !layout.words.size();
      auto_identity=auto_nor && cfg.monitor_nor_identity.exists(frame.selected_device) &&
                    cfg.monitor_nor_identity[frame.selected_device];
      identity_layout='0;
      auto_quad=auto_nor && cfg.monitor_quad_io.exists(frame.selected_device) &&
                cfg.monitor_quad_io[frame.selected_device];
      if(auto_quad && p.sclk!==layout.clock_mode[1]) begin
        frame.malformed=1; frame.reason="Quad I/O CS asserted with wrong SCLK polarity";
      end
      frame.qpi=auto_quad && qpi_devices.exists(frame.selected_device);
      frame.nor_reset_ignored=auto_nor && nor_reset_ready_at.exists(frame.selected_device) &&
        $realtime<nor_reset_ready_at[frame.selected_device];
      if(cfg.monitor_bfpt_address.exists(frame.selected_device) &&
         !observed_four_byte.exists(frame.selected_device) &&
         cfg.monitor_bfpt_address[frame.selected_device].address_mode!=1)
        observed_four_byte[frame.selected_device]=(cfg.monitor_bfpt_address[frame.selected_device].address_mode==2);
      address_count=!frame.qpi && (observed_four_byte.exists(frame.selected_device) ?
        observed_four_byte[frame.selected_device] : cfg.monitor_four_byte)?4:3;
      phase_index=0; byte_index=0; position=0;
      sfdp_io='0; mode_clocks_left=0; frame.nor_mode_bits=0;
      if(auto_quad && quad_next.exists(frame.selected_device)) begin
        frame.opcode_omitted=1;
        frame.words.push_back(32'(quad_next[frame.selected_device]));
        frame.returned.push_back(0); frame.enables.push_back(0);
        byte_index=1;
      end
      dummy=layout.phases.size()?layout.phases[0].dummy_edges:0;
      if(layout.words.size()) dummy=layout.words[0].gap;
      skip_trailing=0; advance_phase();
      return;
    end
    if(p.selected_device!==frame.selected_device) begin
      frame.malformed=1; frame.reason="Device changed while CS asserted";
      nor_reset_armed.delete(frame.selected_device);
      publish(frame); frame=null; await_deselect=1; return;
    end
    if($isunknown(p.sclk)) begin frame.malformed=1; return; end
    if(!transition) return;
    if(skip_trailing) begin skip_trailing=0; return; end
    if(layout.words.size()) begin decode_word_edge(p); return; end
    if(dummy>0) begin dummy--; if(!dummy) advance_phase(); return; end
    leading=p.sclk!==layout.clock_mode[1];
    if(mode_clocks_left) begin
      if(leading==layout.clock_mode[0]) return;
      frame.nor_mode_bits=(frame.nor_mode_bits<<sfdp_io.lanes) |
                          (p.dq_out & ((1<<sfdp_io.lanes)-1));
      frame.nor_mode_width+=sfdp_io.lanes;
      frame.valid_bits+=sfdp_io.lanes;
      mode_clocks_left--;
      if(!mode_clocks_left) begin
        skip_trailing=!layout.clock_mode[0];
        dummy=2*sfdp_io.wait_clocks;
      end
      return;
    end
    width=cfg.monitor_lanes; ddr=cfg.monitor_ddr; lsb=cfg.monitor_lsb;
    if(auto_nor) begin
      width=1; ddr=0; lsb=0;
      if(byte_index && sfdp_io.lanes)
        width=byte_index<=address_count?
              spi_service_types::nor_sfdp_address_lanes(frame.words[0][7:0]):sfdp_io.lanes;
      if(byte_index && cfg.monitor_dedicated_4byte && !frame.qpi &&
         frame.words[0][7:0]===8'h3e &&
         cfg.monitor_4bait_quad_program.exists(frame.selected_device)) width=4;
      if(byte_index>address_count) begin
        if(frame.words[0][7:0] inside {8'h32,8'h6b} ||
           (cfg.monitor_dedicated_4byte && !frame.qpi && frame.words[0][7:0] inside {8'h34,8'h6c}))
          width=4;
        else if(cfg.monitor_dedicated_4byte && !frame.qpi && frame.words[0][7:0]===8'h3c)
          width=2;
      end
      if(frame.qpi) width=4;
      else if(auto_quad && byte_index && !sfdp_io.lanes) begin
        int unsigned data_width;
        data_width=spi_service_types::nor_mode_lanes(frame.words[0][7:0],0);
        if(data_width) width=data_width;
        else if(frame.words[0][7:0]===8'h77) width=4;
      end
      if(byte_index && identity_layout.result_bytes) width=identity_layout.lanes;
    end
    if(phase_index<layout.phases.size()) begin
      width=layout.phases[phase_index].lanes; ddr=layout.phases[phase_index].ddr;
      lsb=layout.phases[phase_index].lsb;
    end
    if(!(width inside {1,2,4,8})) begin terminate_partial(0); return; end
    if(!ddr && !layout.phases.size() && leading==layout.clock_mode[0]) return;
    if(layout.phases.size() && phase_index>=layout.phases.size()) begin
      frame.malformed=1; frame.reason="extra phase data";
    end
    if(!ddr && layout.phases.size()) begin
      if(skip_launch) begin skip_launch=0; return; end
      skip_launch=layout.clock_mode[0];
      skip_trailing=!layout.clock_mode[0];
    end
    index=lsb?position:8-position-width;
    if(!position) begin
      frame.words.push_back(0); frame.returned.push_back(0); frame.enables.push_back(0);
    end
    for(int k=0;k<width;k++) begin
      frame.words[$][index+k]=p.dq_out[k];
      frame.returned[$][index+k]=p.dq_in[width==1?1:k];
      frame.enables[$][index+k]=p.dq_oe[k];
    end
    frame.valid_bits+=width; position+=width;
    if(position==8) begin
      position=0; byte_index++;
      if(auto_identity && !frame.opcode_omitted && byte_index==1)
        identity_layout=spi_service_types::nor_id_layout(frame.words[0][7:0],frame.qpi);
      if(identity_layout.result_bytes && byte_index==identity_layout.header_bytes &&
         identity_layout.dummy_edges) begin
        skip_trailing=!layout.clock_mode[0];
        dummy=identity_layout.dummy_edges;
      end
      if(auto_nor && !frame.qpi && cfg.monitor_dedicated_4byte && byte_index==1 &&
         cfg.monitor_dedicated_opcode(frame.selected_device,frame.words[0][7:0])) address_count=4;
      if(auto_nor && !frame.qpi && !frame.opcode_omitted && byte_index==1 &&
         ((cfg.monitor_dedicated_4byte && spi_service_types::nor_sfdp_io_opcode(frame.words[0][7:0])) ||
          (cfg.monitor_bfpt_io && spi_service_types::nor_bfpt_io_opcode(frame.words[0][7:0])))) begin
        bit [39:0] key;
        key={frame.selected_device,frame.words[0][7:0]};
        if(cfg.monitor_io_timing.exists(key)) sfdp_io=cfg.monitor_io_timing[key];
        else if(spi_service_types::nor_sfdp_io_opcode(frame.words[0][7:0]) &&
                (cfg.monitor_4bait_timing.exists(frame.selected_device) ||
                 frame.words[0][7:0] inside {8'hbc,8'hec})) begin
          frame.malformed=1; frame.reason="SFDP read timing is unavailable";
        end
      end
      if(sfdp_io.lanes && byte_index==1+address_count) begin
        mode_clocks_left=sfdp_io.mode_clocks;
        if(!mode_clocks_left) begin
          skip_trailing=!layout.clock_mode[0];
          dummy=2*sfdp_io.wait_clocks;
        end
      end
      if(auto_nor && !frame.qpi && !sfdp_io.lanes && byte_index==1+address_count &&
         (frame.words[0][7:0] inside {8'h0b,8'h6b} ||
          (cfg.monitor_dedicated_4byte && frame.words[0][7:0] inside {8'h0c,8'h3c,8'h6c}))) begin
        skip_trailing=!layout.clock_mode[0];
        dummy=16;
      end
      if(auto_quad && !sfdp_io.lanes && byte_index==5 &&
         spi_service_types::nor_mode_lanes(frame.words[0][7:0],frame.qpi)) begin
        skip_trailing=!layout.clock_mode[0];
        dummy=frame.qpi?spi_service_types::qpi_dummy_edges(qpi_parameter[frame.selected_device],1):
                        spi_service_types::quad_io_dummy_edges(frame.words[0][7:0]);
      end else if(frame.qpi && byte_index==4 && frame.words[0][7:0] inside {8'h0b,8'h0c}) begin
        skip_trailing=!layout.clock_mode[0];
        dummy=spi_service_types::qpi_dummy_edges(qpi_parameter[frame.selected_device],0);
      end
      if(phase_index<layout.phases.size() && byte_index==layout.phases[phase_index].bytes) begin
        byte_index=0; phase_index++;
        dummy=phase_index<layout.phases.size()?layout.phases[phase_index].dummy_edges:0;
        advance_phase();
      end
    end
  endfunction
endclass
