// SPDX-License-Identifier: Apache-2.0
package spi_responder_pkg;
  timeunit 1ns; timeprecision 1ps;
  class packet;
    longint unsigned ticket;
    int unsigned epoch;
    bit needs_reply;
    bit [63:0] address;
    bit [31:0] id,meta,code;
    bit write;
    bit opcode_omitted,qpi;
    int unsigned wrap_bytes,mode_width;
    logic [31:0] mode_bits;
    int unsigned delay_cycles,count;
    logic [31:0] data[$],mask[$],side[$],returned[$];
    function logic [31:0] word(int unsigned i);
      return i<data.size()?data[i]:0;
    endfunction
    function logic [31:0] strobe(int unsigned i);
      return i<mask.size()?mask[i]:'1;
    endfunction
    function logic [31:0] aux(int unsigned i);
      return i<side.size()?side[i]:0;
    endfunction
  endclass
endpackage

interface spi_responder_if  (
  input logic clk,rst_n,
  input logic cs_n,sclk,input logic [7:0] dq_in,output logic [7:0] dq_out,dq_oe
);
  timeunit 1ns; timeprecision 1ps;
  import spi_responder_pkg::*;
  import spi_service_types::nor_mode_lanes;
  import spi_service_types::qpi_basic_opcode;
  import spi_service_types::nor_block_lock_opcode;
  import spi_service_types::qpi_dummy_edges;
  import spi_service_types::qpi_wrap_bytes;
  import spi_service_types::quad_io_aligned;
  import spi_service_types::quad_io_dummy_edges;
  import spi_service_types::quad_io_address;
  import spi_service_types::quad_io_wrap_bytes;
  mailbox #(packet) requests=new();
  mailbox #(packet) replies=new();
  bit blocking_reply=0;
  bit running=0;
  typedef bit [63:0] policy_key_t;
  packet by_key[policy_key_t][$];
  function automatic void post_key(input policy_key_t k,input packet response);
    packet snapshot;
    if(response==null) $fatal(1,"Null response policy");
    snapshot=new response;
    by_key[k].push_back(snapshot);
  endfunction
  function automatic bit take_key(input policy_key_t k,output packet response);
    if(!by_key.exists(k)) return 0;
    response=by_key[k].pop_front();
    if(!by_key[k].size()) by_key.delete(k);
    return 1;
  endfunction
  bit flush_on_reset=0;
  int unsigned reset_epoch=0;
  task automatic next_reply(output packet p);
    if(blocking_reply) replies.get(p);
    else if(!replies.try_get(p)) p=new();
  endtask

  int unsigned mode=0,command_lanes=1,data_lanes=1,turnaround=1,dummy_edges=0;
  bit ddr,lsb_first;
  packet opcodes[bit[7:0]];
  // Optional stimulus policy, never a DUT reference.
  bit flash_enabled=0,write_enabled=0,four_byte=0;
  bit bfpt_io_enabled;
  bit bfpt_address_control;
  logic [15:0] bfpt_nvcr=16'hfffe;
  bit nvcr_four_byte_value=1,nvcr_apply_on_reset=1;
  time nvcr_program_delay=1ms;
  bit nvcr_pending;
  logic [15:0] nvcr_next;
  bit nor_reset_enabled,nor_reset_armed,nor_reset_default_four_byte,frame_reset_busy;
  time nor_reset_recovery=30us;
  realtime nor_reset_ready_at;
  bit dedicated_4byte_opcodes;
  longint unsigned capacity_bytes=0;
  bit bank_enabled,bank_needs_wren;
  byte unsigned current_bank,bank_write_opcode,bank_read_opcode;
  bit quad_io_enabled,quad_dummy_complete,qpi_mode,frame_qpi;
  bit qe_profile,qe_value,qe_nv,qe_volatile_wren,frame_qe;
  bit qe_pending,qe_next,qe_write_nv;
  time qe_nv_delay,qe_volatile_delay;
  realtime qe_ready_at;
  bit bfpt_qer_enabled;
  spi_service_types::nor_qer_t bfpt_qer;
  logic [7:0] qer_sr1,qer_sr2,qer_sr3,qer_next_sr1,qer_next_sr2;
  byte unsigned qpi_parameter;
  int unsigned qpi_wrap_length=8;
  byte unsigned quad_io_next;
  int unsigned quad_wrap_bytes;

  function automatic bit enable_quad_io();
    if(running) return 0;
    quad_io_enabled=1;
    return 1;
  endfunction

  function automatic bit enable_quad_status(input bit default_qe=0,
      input time nv_delay=1ms,volatile_delay=100ns);
    if(running || bfpt_qer_enabled) return 0;
    quad_io_enabled=1;
    qe_profile=1; qe_value=default_qe; qe_nv=default_qe;
    qe_nv_delay=nv_delay; qe_volatile_delay=volatile_delay;
    return 1;
  endfunction

  function automatic bit enable_bfpt_quad_status(input logic [7:0] sr1=0,sr2=0,sr3=0,
      input time write_delay=1ms);
    if(running || qe_profile || bfpt_qer_enabled || geometry==null ||
       !geometry.qer.supported || $isunknown({sr1,sr2,sr3,write_delay})) return 0;
    bfpt_qer_enabled=1;
    bfpt_qer=geometry.qer;
    qe_profile=bfpt_qer.write_bytes!=0;
    qer_sr1=sr1 & 8'hfc; qer_sr2=sr2; qer_sr3=sr3;
    qe_value=!qe_profile || |((bfpt_qer.qe_in_sr1 ? sr1 : sr2) & bfpt_qer.qe_mask);
    qe_nv=qe_value;
    qe_nv_delay=write_delay;
    return 1;
  endfunction

  function automatic bit bfpt_status_read(input logic [7:0] op);
    return bfpt_qer_enabled && (op===8'h05 ||
           (bfpt_qer.read_sr2!=0 && op===bfpt_qer.read_sr2) ||
           (bfpt_qer.read_sr3!=0 && op===bfpt_qer.read_sr3));
  endfunction

  function automatic bit bfpt_status_write(input logic [7:0] op);
    return bfpt_qer_enabled && bfpt_qer.write_bytes!=0 && op===bfpt_qer.write_op;
  endfunction

  function automatic bit reads_status(input logic [7:0] op);
    return op===8'h05 || bfpt_status_read(op) ||
           (qe_profile && !bfpt_qer_enabled && op===8'h35) ||
           (individual_locks_enabled && op===8'h15);
  endfunction

  function automatic bit qe_blocks(input logic [7:0] op);
    return qe_profile && !frame_qe &&
           op inside {8'h32,8'h34,8'h38,8'h3e,8'h6b,8'h6c,8'h77,8'h94,8'he3,8'he7,8'heb,8'hec};
  endfunction

  function automatic void finish_qe();
    if(!qe_pending || $realtime<qe_ready_at) return;
    if(wps_pending) begin
      wps=next_wps;
      if(qe_write_nv) begin retained_wps=next_wps; write_enabled=0; end
      wps_pending=0;
      qe_pending=0;
      return;
    end
    qe_value=qe_next;
    if(qe_write_nv) begin
      qe_nv=qe_next; write_enabled=0;
      if(bfpt_qer_enabled) begin qer_sr1=qer_next_sr1; qer_sr2=qer_next_sr2; end
    end
    qe_pending=0;
  endfunction

  function automatic void reset_qe();
    if(qe_pending && qe_write_nv) busy_until=0;
    qe_pending=0; qe_volatile_wren=0; qe_value=qe_nv;
    wps_pending=0; wps=retained_wps; individual_locks='1;
  endfunction

  function automatic bit quad_io_config_valid();
    byte unsigned reserved[11]='{8'heb,8'he7,8'he3,8'h77,8'hbb,8'h38,8'hff,8'hc0,8'h0c,8'h52,8'hd8};
    if(!flash_enabled || !(mode inside {0,3}) || lsb_first || ddr) return 0;
    foreach(reserved[i]) begin
      byte unsigned op;
      op=reserved[i];
      if(operations.exists(op) || aliases.exists(op) ||
         (erase_bytes.exists(op) && !(op inside {8'h52,8'hd8})) ||
         opcodes.exists(op) || op inside {flag_status_opcode,clear_flags_opcode,depth_opcode} ||
         (bank_enabled && op inside {bank_read_opcode,bank_write_opcode}) ||
         (power_enabled && op inside {sleep_op,wake_op}) ||
         (protection_enabled && op inside {protection_read_op,protection_write_op}) ||
         (suspend_enabled && op inside {suspend_opcode,resume_opcode})) return 0;
    end
    return 1;
  endfunction

  function automatic logic [23:0] quad_origin(input packet q);
    return {q.data[1][7:0],q.data[2][7:0],q.data[3][7:0]};
  endfunction
  function automatic longint unsigned bank_base(input int unsigned n);
    if(bfpt_ear_enabled()) return n==3 ? longint'(current_bank)<<24 : 0;
    if(bfpt_bar_enabled()) return n==3 ? longint'(current_bank[6:0])<<24 : 0;
    if(!bank_enabled || !(n inside {3,4})) return 0;
    return longint'(current_bank)<<(8*n);
  endfunction

  function automatic bit bfpt_bar_enabled();
    return bfpt_address_control && geometry!=null && geometry.address_mode==1 &&
           (geometry.address_switch.enter_bar || geometry.address_switch.exit_bar);
  endfunction

  function automatic bit bfpt_ear_enabled();
    return bfpt_address_control && geometry!=null && geometry.address_mode!=2 &&
           (geometry.address_switch.enter_ear || geometry.address_switch.exit_ear);
  endfunction

  function automatic bit bfpt_nvcr_enabled();
    return bfpt_address_control && geometry!=null && geometry.address_mode==1 &&
           (geometry.address_switch.enter_nvcr || geometry.address_switch.exit_nvcr);
  endfunction

  function automatic void finish_nvcr();
    if(!nvcr_pending || $realtime<busy_until) return;
    nvcr_pending=0;
    bfpt_nvcr=nvcr_next;
    if(!nvcr_apply_on_reset) four_byte=(bfpt_nvcr[0]==nvcr_four_byte_value);
  endfunction

  function automatic void reset_nvcr();
    finish_nvcr();
    if(nvcr_pending) busy_until=0;
    nvcr_pending=0;
    if(bfpt_nvcr_enabled()) four_byte=(bfpt_nvcr[0]==nvcr_four_byte_value);
  endfunction
  bit protected_sector[longint unsigned];
  localparam longint unsigned WINBOND_LOCK_CAPACITY=64'h1000000;
  bit individual_locks_enabled,wps,retained_wps,wps_pending,next_wps;
  bit [285:0] individual_locks='1;

  function automatic bit enable_winbond_block_locks(input bit default_wps=0);
    if(running || (capacity_bytes && capacity_bytes!=WINBOND_LOCK_CAPACITY)) return 0;
    individual_locks_enabled=1;
    capacity_bytes=WINBOND_LOCK_CAPACITY;
    retained_wps=default_wps; wps=default_wps;
    individual_locks='1;
    return 1;
  endfunction

  function automatic int unsigned block_lock_index(input logic [23:0] addr);
    if(addr<24'h010000) return int'(addr[15:12]);
    if(addr>=24'hff0000) return 270+int'(addr[15:12]);
    return 15+int'(addr[23:16]);
  endfunction
  bit program_error,erase_error;
  byte unsigned flag_status_opcode=8'h70,clear_flags_opcode=8'h50;
  int unsigned protection_unit=4096;
  function automatic void protect(input longint unsigned start_addr,last_addr,input bit enabled);
    longint unsigned first,last;
    if(!protection_unit || last_addr<start_addr || last_addr>=64'h10000000000) $fatal(1,"NOR range");
    first=start_addr/protection_unit; last=last_addr/protection_unit;
    for(longint unsigned i=first;i<=last;i++) begin
      if(enabled) protected_sector[i]=1; else protected_sector.delete(i);
    end
  endfunction
  // One device-defined register byte. Region limits use absolute
  // addresses, independent of the selected command bank.
  typedef struct {
    longint unsigned first,limit;
    bit complement;
  } protection_range_t;
  protection_range_t protection_map[byte unsigned];
  byte unsigned protection_read_op,protection_write_op,protection_mask;
  byte unsigned protection_value,protection_reset,freeze_mask;
  bit protection_enabled,protection_frozen,protection_inhibit;
  bit protection_error;
  int unsigned rejected_protection_writes;
  function automatic bit define_protection(input byte unsigned code,
      input longint unsigned first,limit,input bit complement=0);
    if(running || !capacity_bytes || capacity_bytes>64'h10000000000 ||
       first>limit || limit>capacity_bytes) return 0;
    protection_map[code]='{first,limit,complement};
    return 1;
  endfunction
  function automatic bit register_locked(input longint unsigned base,limit);
    protection_range_t region;
    if(!protection_enabled) return 0;
    if(!protection_map.exists(protection_value & protection_mask)) return 1;
    region=protection_map[protection_value & protection_mask];
    if(region.complement) return base<region.first || limit>region.limit;
    return region.first<region.limit && base<region.limit && limit>region.first;
  endfunction
  function automatic bit locked_range(input longint unsigned base,span);
    longint unsigned limit;
    limit=64'(base)+span;
    if(!span || limit>64'h10000000000 || (capacity_bytes && limit>capacity_bytes)) return 1;
    if(individual_locks_enabled && wps) begin
      int unsigned first,last;
      first=block_lock_index(24'(base)); last=block_lock_index(24'(limit-1));
      for(int unsigned i=first;i<=last;i++) if(individual_locks[i]) return 1;
    end else if(register_locked(base,limit)) return 1;
    foreach(protected_sector[i]) if(64'(i)*protection_unit<limit &&
        (64'(i)+1)*protection_unit>base) return 1;
    return 0;
  endfunction
  byte unsigned storage[longint unsigned];
  byte unsigned sfdp[int unsigned];
  typedef struct {
    int unsigned address_bytes,dummy_clocks,address_lanes,payload_lanes;
    bit program_data;
    longint unsigned base;
  } operation_t;
  operation_t operations[byte unsigned];
  // Select DTR independently for the address and payload of registered opcodes.
  bit address_ddr[byte unsigned],payload_ddr[byte unsigned];
  function automatic void define_operation(input byte unsigned opcode,
      input int unsigned address_bytes,dummy_clocks,address_lanes,payload_lanes,
      input bit program_data,input longint unsigned base);
    if(base>=64'h10000000000 || address_bytes>5 || !(address_lanes inside {1,2,4,8}) ||
       !(payload_lanes inside {1,2,4,8})) $fatal(1,"SPI phase definition");
    operations[opcode]='{address_bytes,dummy_clocks,address_lanes,payload_lanes,program_data,base};
  endfunction
  function automatic longint unsigned custom_address(input packet q,input operation_t op);
    longint unsigned a;
    a=0;
    for(int k=1;k<=op.address_bytes;k++) a=(a<<8)|q.data[k][7:0];
    return op.base+bank_base(op.address_bytes)+a;
  endfunction
  byte unsigned aliases[byte unsigned];
  int unsigned page_size=256,sector_size=4096;
  int unsigned erase_bytes[byte unsigned];
  spi_service_types::nor_geometry geometry;
  byte unsigned sfdp_samples[$];
  function automatic bit dedicated_opcode_conflict(input byte unsigned op,
      input spi_service_types::nor_geometry map);
    return operations.exists(op) || aliases.exists(op) ||
           (map==null?erase_bytes.exists(op):map.sizes.exists(op)) ||
           op inside {flag_status_opcode,clear_flags_opcode} ||
           (bank_enabled && op inside {bank_write_opcode,bank_read_opcode}) ||
           (suspend_enabled && op inside {suspend_opcode,resume_opcode}) ||
           (power_enabled && op inside {sleep_op,wake_op}) ||
           (protection_enabled && op inside {protection_read_op,protection_write_op}) ||
           (quad_io_enabled && (spi_service_types::nor_mode_lanes(op,0) ||
            op inside {8'h38,8'h77})) || (depth_opcode && op==depth_opcode);
  endfunction

  function automatic bit apply_sfdp();
    spi_service_types::nor_geometry candidate=new();
    candidate.image=sfdp; candidate.page_bytes=page_size;
    if(!candidate.locate() || !candidate.decode(sfdp_samples)) return 0;
    if(dedicated_4byte_opcodes) begin
      if(candidate.supports_4byte(8'h3e) && dedicated_opcode_conflict(8'h3e,candidate)) return 0;
      foreach(candidate.four_byte_sizes[op])
        if(dedicated_opcode_conflict(op,candidate)) return 0;
    end
    geometry=candidate;
    page_size=geometry.page_bytes; capacity_bytes=geometry.capacity;
    erase_bytes=geometry.sizes;
    case(geometry.address_mode)
      0:four_byte=0;
      2:four_byte=1;
      default:begin end
    endcase
    return 1;
  endfunction
  function automatic int load_sfdp(input string filename);
    int fd,v,n;
    fd=$fopen(filename,"rb");
    if(!fd) return -1;
    sfdp.delete(); n=0; v=$fgetc(fd);
    while(v>=0) begin sfdp[n++]=v; v=$fgetc(fd); end
    $fclose(fd); return n;
  endfunction
  bit [23:0] jedec_id=24'hef4018;
  bit nor_identification_enabled;
  logic [63:0] nor_unique_id;
  logic [7:0] nor_legacy_device_id;
  logic [23:0] nor_qpi_jedec_id='x;
  realtime busy_until=0,program_ns=50000,erase_ns=1000000;
  // Optional deferred NOR policy. The active operation owns its absolute
  // range even if software changes banks during a suspended read.
  bit suspend_enabled,suspended,pending_array,pending_erase;
  bit winbond_suspend_enabled,pending_chip_erase;
  byte unsigned suspend_opcode=8'h75,resume_opcode=8'h7a;
  realtime remaining_ns;
  time winbond_suspend_latency,winbond_resume_latency,winbond_resuspend_min;
  realtime resumed_work_at,resuspend_at;
  longint unsigned pending_base,pending_span;
  byte unsigned staged[longint unsigned];
  // Profile-specific nesting. The foreground is included in the limit.
  int unsigned operation_limit=1;
  bit nested_erase,distinct_banks_only;
  byte unsigned depth_opcode,launch_count;
  typedef struct {
    bit erase_op;
    longint unsigned base,span;
    realtime left_ns;
    byte unsigned bytes[longint unsigned];
  } saved_op_t;
  saved_op_t parked[$];

  function automatic bit configure_winbond_suspend(input time suspend_latency=20us,
      input time resume_latency=200ns,resuspend_min=20us);
    if(running || $isunknown({suspend_latency,resume_latency,resuspend_min}) ||
       resume_latency>200ns || resuspend_min<resume_latency) return 0;
    winbond_suspend_enabled=1;
    suspend_enabled=1;
    winbond_suspend_latency=suspend_latency;
    winbond_resume_latency=resume_latency;
    winbond_resuspend_min=resuspend_min;
    return 1;
  endfunction

  function automatic bit status_busy();
    return $realtime<busy_until && $realtime>=resumed_work_at;
  endfunction

  function automatic bit clashes(input longint unsigned a,n,b,m);
    int shift;
    shift=four_byte?32:24;
    if(distinct_banks_only)
      return (a>>shift)<=((b+m-1)>>shift) && (b>>shift)<=((a+n-1)>>shift);
    return a<b+m && b<a+n;
  endfunction
  function automatic bit admissible(input longint unsigned base,span);
    if(!span || locked_range(base,span)) return 0;
    if(!suspended) return 1;
    if(operation_limit<2 || parked.size()+1>=operation_limit ||
       parked.size()>=254 || clashes(base,span,pending_base,pending_span)) return 0;
    foreach(parked[i]) if(clashes(base,span,parked[i].base,parked[i].span)) return 0;
    return 1;
  endfunction
  function automatic void park_current();
    saved_op_t prev;
    if(!suspended) return;
    prev.base=pending_base; prev.span=pending_span; prev.erase_op=pending_erase;
    prev.left_ns=remaining_ns; prev.bytes=staged;
    parked.push_back(prev); staged.delete();
    suspended=0; remaining_ns=0;
  endfunction

  function automatic void cancel_array();
    pending_array=0; suspended=0; pending_erase=0; pending_chip_erase=0;
    resumed_work_at=0; resuspend_at=0;
    remaining_ns=0; busy_until=0; staged.delete(); parked.delete();
  endfunction
  function automatic void finish_array();
    longint unsigned remove_keys[$];
    finish_qe();
    finish_nvcr();
    if(!pending_array || suspended || $realtime<busy_until) return;
    if(pending_erase) begin
      foreach(storage[k]) if(k>=pending_base && k-pending_base<pending_span)
        remove_keys.push_back(k);
      foreach(remove_keys[i]) storage.delete(remove_keys[i]);
    end else begin
      foreach(staged[k]) storage[k]=staged[k];
    end
    if(parked.size()) begin
      saved_op_t prev;
      prev=parked.pop_back();
      pending_base=prev.base; pending_span=prev.span; pending_erase=prev.erase_op;
      remaining_ns=prev.left_ns; staged=prev.bytes;
      busy_until=0; suspended=1; pending_chip_erase=0;
      resumed_work_at=0; resuspend_at=0;
    end else cancel_array();
  endfunction
  always @(posedge clk) if(rst_n===1) finish_array();

  function automatic void start_array(input bit erase_op,
      input longint unsigned base,span,input realtime duration,input bit chip_erase=0);
    launch_count++;
    pending_base=base; pending_span=span;
    pending_erase=erase_op; pending_array=1; write_enabled=0;
    pending_chip_erase=chip_erase;
    resumed_work_at=0; resuspend_at=0;
    busy_until=$realtime+(suspend_enabled?duration:0);
    finish_array();
    if(!suspend_enabled) busy_until=$realtime+duration;
  endfunction
  function automatic void stage_byte(input longint unsigned a,input byte unsigned value);
    if(!staged.exists(a)) staged[a]=storage.exists(a)?storage[a]:8'hff;
    staged[a]&=value;
  endfunction
  function automatic byte unsigned array_byte(input longint unsigned a);
    if(a>=64'h10000000000 || (capacity_bytes && a>=capacity_bytes)) return 8'hff;
    if(suspended && a>=pending_base && a-pending_base<pending_span) return 8'hff;
    foreach(parked[i]) if(a>=parked[i].base && a-parked[i].base<parked[i].span)
      return 8'hff;
    return storage.exists(a)?storage[a]:8'hff;
  endfunction
  function automatic bit is_dedicated(input logic [7:0] op);
    if(!dedicated_4byte_opcodes || frame_qpi || $isunknown(op)) return 0;
    return spi_service_types::nor_dedicated_4byte(op) ||
           (geometry!=null && (geometry.four_byte_sizes.exists(op) ||
            (op==8'h3e && geometry.supports_4byte(op))));
  endfunction

  function automatic int unsigned address_bytes(input logic [7:0] op);
    if(is_dedicated(op)) return 4;
    return four_byte && !frame_qpi && op!==8'h5a?4:3;
  endfunction

  function automatic longint unsigned address_of(packet tr);
    longint unsigned a;
    a=0;
    for(int j=1;j<=address_bytes(tr.data[0][7:0]);j++) a=(a<<8)|tr.data[j][7:0];
    return frame_qpi || is_dedicated(tr.data[0][7:0])?a:bank_base(address_bytes(tr.data[0][7:0]))+a;
  endfunction

  function automatic bit bfpt_read_active(input packet tr);
    logic [7:0] op;
    op=tr.data[0][7:0];
    return bfpt_io_enabled && !frame_qpi && !tr.opcode_omitted &&
           spi_service_types::nor_bfpt_io_opcode(op) && !operations.exists(op) &&
           geometry!=null && geometry.io_timing.exists(op);
  endfunction

  function automatic bit sfdp_read_address_valid(input packet tr);
    int unsigned count;
    count=address_bytes(tr.data[0][7:0]);
    if(tr.data.size()<=count) return 0;
    for(int i=1;i<=count;i++) if($isunknown(tr.data[i][7:0])) return 0;
    return 1;
  endfunction
  function automatic bit configure_protection(input byte unsigned read_op,write_op,
      field_mask,reset_value,input byte unsigned lock_mask=0);
    if(running || !field_mask || (field_mask & lock_mask) || read_op==write_op ||
       !protection_map.exists(reset_value & field_mask)) return 0;
    for(int i=0;i<2;i++) begin
      byte unsigned op;
      op=i?write_op:read_op;
      if(op inside {8'h02,8'h03,8'h04,8'h05,8'h06,8'h0b,8'h20,8'h32,8'h5a,
                    8'h60,8'h6b,8'h9f,8'hb7,8'hc7,8'he9,flag_status_opcode,clear_flags_opcode} ||
         operations.exists(op) || aliases.exists(op) || erase_bytes.exists(op) ||
         (bank_enabled && op inside {bank_write_opcode,bank_read_opcode}) ||
         (suspend_enabled && op inside {suspend_opcode,resume_opcode}) ||
         (depth_opcode && op==depth_opcode)) return 0;
    end
    protection_read_op=read_op; protection_write_op=write_op;
    protection_mask=field_mask; protection_reset=reset_value;
    protection_value=reset_value; freeze_mask=lock_mask;
    protection_frozen=|(reset_value & lock_mask);
    protection_enabled=1; return 1;
  endfunction
  // Deep power-down policy. Latch admission at CS assertion so that a
  // frame spanning a transition cannot become valid halfway through.
  typedef enum {POWER_READY,POWER_ENTERING,POWER_ASLEEP,POWER_WAKING} power_t;
  bit power_enabled,power_down;
  byte unsigned sleep_op,wake_op,electronic_id;
  int unsigned signature_dummy;
  realtime entry_ns,recovery_ns,recovery_id_ns,power_deadline=0;
  power_t frame_power;
  bit frame_busy,frame_partial;
  longint unsigned power_ignored,sleep_entries,wake_entries;

  function automatic power_t power_state();
    if(!power_enabled) return POWER_READY;
    if(power_down) return $realtime<power_deadline?POWER_ENTERING:POWER_ASLEEP;
    return $realtime<power_deadline?POWER_WAKING:POWER_READY;
  endfunction

  function automatic void configure_power(input byte unsigned enter_cmd,exit_cmd,id_byte,
      input realtime enter_ns,exit_ns,input int unsigned dummy_bytes=3,input realtime exit_id_ns=-1.0);
    if(running || enter_cmd==exit_cmd || enter_ns<0 || exit_ns<0 ||
       (exit_id_ns<0 && exit_id_ns!=-1.0) || dummy_bytes>255)
      $fatal(1,"Invalid NOR power policy");
    for(int i=0;i<2;i++) begin
      byte unsigned op;
      op=i?exit_cmd:enter_cmd;
      if(op inside {8'h02,8'h03,8'h04,8'h05,8'h06,8'h0b,8'h20,8'h32,8'h5a,
                    8'h60,8'h6b,8'h9f,8'hb7,8'hc7,8'he9,flag_status_opcode,clear_flags_opcode} ||
         operations.exists(op) || aliases.exists(op) || erase_bytes.exists(op) ||
         (bank_enabled && op inside {bank_write_opcode,bank_read_opcode}) ||
         (suspend_enabled && op inside {suspend_opcode,resume_opcode}) ||
         (protection_enabled && op inside {protection_read_op,protection_write_op}) ||
         (depth_opcode && op==depth_opcode)) $fatal(1,"NOR power opcode conflict");
    end
    sleep_op=enter_cmd; wake_op=exit_cmd; electronic_id=id_byte;
    entry_ns=enter_ns; recovery_ns=exit_ns; signature_dummy=dummy_bytes;
    recovery_id_ns=exit_id_ns<0?exit_ns:exit_id_ns;
    power_enabled=1;
  endfunction

  function automatic bit power_handles(input packet tr,input byte unsigned op);
    if(!power_enabled) return 0;
    if(frame_power==POWER_READY && (tr.opcode_omitted || (op!=sleep_op && op!=wake_op))) return 0;
    if(frame_partial) begin power_ignored++; tr.code[8]=1; return 1; end
    if(frame_power==POWER_READY && !frame_busy && op==sleep_op && tr.data.size()==1) begin
      power_down=1; power_deadline=$realtime+entry_ns;
      write_enabled=0; sleep_entries++; return 1;
    end
    if((frame_power inside {POWER_ASLEEP,POWER_READY}) && op==wake_op && !frame_busy &&
        (tr.data.size()==1 || tr.data.size()>=signature_dummy+2)) begin
      if(frame_power==POWER_ASLEEP) begin
        power_down=0;
        power_deadline=$realtime+(tr.data.size()==1?recovery_ns:recovery_id_ns);
        wake_entries++;
      end
      return 1;
    end
    power_ignored++; tr.code[8]=1;
    return 1;
  endfunction

  function automatic bit block_lock_read_driven(input packet tr,input int phase_no);
    return individual_locks_enabled && wps && !frame_busy && !frame_reset_busy &&
           frame_power==POWER_READY && !tr.opcode_omitted && phase_no==4 &&
           tr.data.size()>=4 && !$isunknown(quad_origin(tr));
  endfunction

  function automatic bit handle_block_lock(input packet tr,input byte unsigned op);
    if(!individual_locks_enabled || tr.opcode_omitted || !nor_block_lock_opcode(op)) return 0;
    if(op==8'h3d) begin
      if(frame_partial || tr.data.size()!=5 || tr.returned.size()!=1) tr.code[13]=1;
    end else if(frame_partial || !wps || frame_busy || !write_enabled || protection_inhibit) begin
      tr.code[13]=1;
    end else if(op inside {8'h7e,8'h98}) begin
      if(tr.data.size()!=1) tr.code[13]=1;
      else individual_locks=op==8'h7e?'1:'0;
    end else if(tr.data.size()!=4 || $isunknown(quad_origin(tr))) begin
      tr.code[13]=1;
    end else begin
      tr.address=quad_origin(tr);
      individual_locks[block_lock_index(quad_origin(tr))]=op==8'h36;
    end
    return 1;
  endfunction

  function automatic bit enable_nor_identification(input logic [63:0] unique_id,
                                                    input logic [7:0] legacy_device_id,
                                                    input logic [23:0] qpi_id='x);
    if(running || $isunknown({unique_id,legacy_device_id}) ||
       (qpi_id!=='x && $isunknown(qpi_id))) return 0;
    nor_identification_enabled=1;
    nor_unique_id=unique_id;
    nor_legacy_device_id=legacy_device_id;
    nor_qpi_jedec_id=qpi_id;
    return 1;
  endfunction

  function automatic bit nor_identity_driven(packet tr,input nor_id_layout_t identity,
                                               input int phase_no);
    if(frame_reset_busy || frame_power!=POWER_READY || frame_busy || phase_no<identity.header_bytes ||
       qe_blocks(tr.data[0][7:0]) ||
       !nor_id_header_valid(tr.data,identity)) return 0;
    return identity.result_bytes==2 || phase_no<identity.header_bytes+identity.result_bytes;
  endfunction

  function automatic byte unsigned lookup(packet tr,int phase_no);
    longint unsigned a;
    nor_id_layout_t identity;
    int index;
    bit [23:0] active_jedec;
    finish_array();
    if(phase_no==0 || $isunknown(tr.data[0][7:0])) return 8'hff;
    if(power_enabled && !tr.opcode_omitted && tr.data[0][7:0]===wake_op) return electronic_id;
    if(bfpt_status_read(tr.data[0][7:0])) begin
      if(tr.data[0][7:0]===8'h05) return {qer_sr1[7:2],write_enabled,$realtime<busy_until};
      if(tr.data[0][7:0]===bfpt_qer.read_sr2) return qer_sr2;
      return qer_sr3;
    end
    if(qe_profile && !bfpt_qer_enabled && tr.data[0][7:0]===8'h35)
      return {winbond_suspend_enabled && suspended,5'b0,qe_value,1'b0};
    if(individual_locks_enabled && !tr.opcode_omitted) begin
      if(tr.data[0][7:0]===8'h15) return {5'b0,wps,2'b0};
      if(tr.data[0][7:0]===8'h3d && block_lock_read_driven(tr,phase_no))
        return {7'b0,individual_locks[block_lock_index(quad_origin(tr))]};
    end
    if(nor_identification_enabled && !tr.opcode_omitted) begin
      identity=nor_id_layout(tr.data[0][7:0],frame_qpi);
      if(identity.result_bytes) begin
        if(!nor_identity_driven(tr,identity,phase_no)) return 8'hff;
        index=phase_no-identity.header_bytes;
        active_jedec=frame_qpi && !$isunknown(nor_qpi_jedec_id)?nor_qpi_jedec_id:jedec_id;
        case(tr.data[0][7:0])
          8'h9f: return active_jedec[23-index*8-:8];
          8'h4b: return nor_unique_id[63-index*8-:8];
          default: begin
            if(identity.header_bytes==5 && tr.data[3][7:0]===8'h01) index++;
            return index%2 ? nor_legacy_device_id : active_jedec[23:16];
          end
        endcase
      end
    end
    if(frame_qpi && tr.data[0][7:0] inside {8'h0b,8'h0c}) begin
      if(phase_no<4 || $realtime<busy_until || $isunknown(quad_origin(tr))) return 8'hff;
      return array_byte(quad_io_address(quad_origin(tr),phase_no-4,
                        tr.data[0][7:0]==8'h0c ? qpi_wrap_length:0));
    end
    if(bfpt_read_active(tr)) begin
      if(phase_no<turnaround || (frame_busy && !suspended) || $realtime<busy_until ||
         !sfdp_read_address_valid(tr)) return 8'hff;
      return array_byte(address_of(tr)+phase_no-turnaround);
    end
    if(quad_io_enabled && nor_mode_lanes(tr.data[0][7:0],frame_qpi)) begin
      logic [23:0] origin;
      if(phase_no<5) return 8'hff;
      origin=quad_origin(tr);
      if(!quad_io_aligned(tr.data[0][7:0],origin) ||
         $realtime<busy_until) return 8'hff;
      return array_byte(quad_io_address(origin,phase_no-5,
                        (!frame_qpi && tr.data[0][7:0] inside {8'heb,8'he7})?quad_wrap_bytes:0));
    end
    if(protection_enabled && tr.data[0][7:0]==protection_read_op) return protection_value;
    if(bfpt_bar_enabled() && !frame_qpi && tr.data[0][7:0]===8'h16)
      return {four_byte,current_bank[6:0]};
    if(bfpt_ear_enabled() && !frame_qpi && tr.data[0][7:0]===8'hc8) return current_bank;
    if(bfpt_nvcr_enabled() && !frame_qpi && tr.data[0][7:0]===8'hb5)
      return phase_no%2 ? bfpt_nvcr[7:0] : bfpt_nvcr[15:8];
    if(bank_enabled && tr.data[0][7:0]==bank_read_opcode) return current_bank;
    if(depth_opcode && tr.data[0][7:0]==depth_opcode)
      return phase_no==1?parked.size()+int'(pending_array):launch_count;
    if(tr.data[0][7:0]==flag_status_opcode)
      return {$realtime>=busy_until,suspended && pending_erase,erase_error,program_error,protection_error,suspended && !pending_erase,2'b0};
    if(is_dedicated(tr.data[0][7:0]) &&
       tr.data[0][7:0] inside {8'h13,8'h0c,8'h3c,8'h6c,8'hbc,8'hec}) begin
      if(phase_no<turnaround || (frame_busy && !suspended) || $realtime<busy_until ||
         (geometry!=null && geometry.four_byte_ptr && !geometry.supports_4byte(tr.data[0][7:0])))
        return 8'hff;
      return array_byte(address_of(tr)+phase_no-turnaround);
    end
    if(operations.exists(tr.data[0][7:0])) begin
      operation_t op;
      op=operations[tr.data[0][7:0]];
      if(op.program_data || phase_no<=op.address_bytes || $realtime<busy_until) return '1;
      a=custom_address(tr,op)+phase_no-1-op.address_bytes;
      if(a>=64'h10000000000 || (capacity_bytes && a>=capacity_bytes)) return 8'hff;
        return array_byte(a);
    end
    case(tr.data[0][7:0])
      8'h5a: begin
        if(phase_no<4) return '1;
        a={tr.data[1][7:0],tr.data[2][7:0],tr.data[3][7:0]}+phase_no-4;
        return sfdp.exists(a)?sfdp[a]:8'hff;
      end
      8'h9f: return phase_no<=3?jedec_id>>(24-phase_no*8):8'hff;
      8'h05: return {6'd0,write_enabled,status_busy()};
      8'h03,8'h0b,8'h6b: begin
        if(phase_no<turnaround || $realtime<busy_until) return 8'hff;
        a=address_of(tr)+phase_no-turnaround;
        if(a>=64'h10000000000 || (capacity_bytes && a>=capacity_bytes)) return 8'hff;
        return array_byte(a);
      end
      default:return 8'hff;
    endcase
  endfunction
  function automatic bit enable_nor_reset(input time recovery=30us,input bit default_four_byte=0);
    if(running || $isunknown(recovery)) return 0;
    nor_reset_enabled=1;
    nor_reset_recovery=recovery;
    nor_reset_default_four_byte=default_four_byte;
    return 1;
  endfunction

  function automatic bit nor_reset_opcode_conflict(input byte unsigned op,input bit include_suspend=1);
    return opcodes.exists(op) || aliases.exists(op) || operations.exists(op) ||
           erase_bytes.exists(op) || is_dedicated(op) ||
           (op inside {flag_status_opcode,clear_flags_opcode,depth_opcode}) ||
           (power_enabled && op inside {sleep_op,wake_op}) ||
           (bank_enabled && op inside {bank_read_opcode,bank_write_opcode}) ||
           (protection_enabled && op inside {protection_read_op,protection_write_op}) ||
           (include_suspend && suspend_enabled && op inside {suspend_opcode,resume_opcode});
  endfunction

  function automatic bit handle_nor_reset(packet tr);
    bit armed;
    logic [7:0] op;
    if(!nor_reset_enabled) return 0;
    armed=nor_reset_armed; nor_reset_armed=0;
    if(frame_reset_busy) begin tr.code[10]=1; return 1; end
    if(!tr.data.size() || tr.opcode_omitted) return 0;
    op=tr.data[0][7:0];
    if($isunknown(op) || !(op inside {8'h66,8'h99})) return 0;
    if(frame_partial || tr.data.size()!=1 || frame_power!=POWER_READY ||
       (op==8'h99 && !armed)) begin tr.code[10]=1; return 1; end
    if(op==8'h66) begin nor_reset_armed=1; return 1; end

    reset_qe();
    write_enabled=0; current_bank=0;
    four_byte=nor_reset_default_four_byte;
    if(geometry!=null && geometry.address_mode inside {0,2})
      four_byte=geometry.address_mode==2;
    reset_nvcr();
    cancel_array();
    qpi_mode=0; qpi_parameter=0; qpi_wrap_length=8;
    quad_io_next=0; quad_wrap_bytes=0;
    power_down=0; power_deadline=0;
    protection_value=protection_reset;
    protection_frozen=|(protection_reset & freeze_mask);
    protection_error=0; program_error=0; erase_error=0;
    launch_count=0;
    nor_reset_ready_at=$realtime+nor_reset_recovery;
    return 1;
  endfunction

  function automatic void flash_commit(packet tr);
    longint unsigned a,base;
    int unsigned addr_len;
    byte unsigned op,wire_op;
    int unsigned dedicated_erase,qpi_erase;
    bit dedicated,from_4bait;
    nor_id_layout_t identity;
    finish_array();
    if(handle_nor_reset(tr)) return;
    if(!tr.data.size() || $isunknown(tr.data[0][7:0])) return;
    wire_op=tr.data[0]; op=wire_op; addr_len=address_bytes(op); dedicated=is_dedicated(op);
    from_4bait=geometry!=null && geometry.four_byte_ptr!=0;
    dedicated_erase=0;
    qpi_erase=frame_qpi?spi_service_types::nor_qpi_block_bytes(op):0;
    if(power_handles(tr,op)) return;
    if(handle_block_lock(tr,op)) return;
    if(individual_locks_enabled && !tr.opcode_omitted) begin
      if(op==8'h15) return;
      if(op==8'h11) begin
        if(frame_partial || tr.data.size()!=2 || $isunknown(tr.data[1][7:0]) ||
           frame_busy || qe_pending || protection_inhibit || (!write_enabled && !qe_volatile_wren))
          tr.code[13]=1;
        else begin
          qe_pending=1; wps_pending=1; next_wps=tr.data[1][2]; qe_write_nv=!qe_volatile_wren;
          qe_ready_at=$realtime+(qe_write_nv?qe_nv_delay:qe_volatile_delay);
          if(qe_write_nv) busy_until=qe_ready_at;
          finish_qe();
        end
        qe_volatile_wren=0;
        return;
      end
    end
    if(bfpt_address_control && !tr.opcode_omitted && op inside {8'hb7,8'he9}) begin
      bit direct_command,requires_wren;
      direct_command=op==8'hb7 ? geometry.address_switch.enter_direct : geometry.address_switch.exit_direct;
      requires_wren=op==8'hb7 ? geometry.address_switch.enter_wren : geometry.address_switch.exit_wren;
      if(frame_qpi || frame_partial || tr.data.size()!=1 || frame_busy || suspended ||
         geometry.address_mode!=1 || !(direct_command || (requires_wren && write_enabled)))
        tr.code[9]=1;
      else four_byte=(op==8'hb7);
      return;
    end
    if(bfpt_bar_enabled() && !tr.opcode_omitted && op inside {8'h16,8'h17}) begin
      if(op==8'h16) return;
      if(frame_qpi || frame_partial || tr.data.size()!=2 || frame_busy || suspended ||
         $isunknown(tr.data[1][7:0])) tr.code[9]=1;
      else if(tr.data[1][7]!=four_byte &&
              !(tr.data[1][7]?geometry.address_switch.enter_bar:geometry.address_switch.exit_bar))
        tr.code[9]=1;
      else begin
        current_bank={1'b0,tr.data[1][6:0]};
        four_byte=tr.data[1][7];
      end
      return;
    end
    if(bfpt_ear_enabled() && !tr.opcode_omitted && op inside {8'hc5,8'hc8}) begin
      if(op==8'hc8) return;
      if(frame_qpi || frame_partial || tr.data.size()!=2 || frame_busy || suspended || !write_enabled ||
         $isunknown(tr.data[1][7:0]) || (64'(tr.data[1][7:0])<<24)>=capacity_bytes ||
         !(geometry.address_switch.enter_ear || tr.data[1][7:0]===8'h00)) tr.code[9]=1;
      else begin
        current_bank=tr.data[1][7:0];
        write_enabled=0;
      end
      return;
    end
    if(bfpt_nvcr_enabled() && !tr.opcode_omitted && op inside {8'hb1,8'hb5}) begin
      if(op==8'hb5) return;
      if(frame_qpi || frame_partial || tr.data.size()!=3 || frame_busy || suspended || !write_enabled ||
         $isunknown({tr.data[1][7:0],tr.data[2][7:0]})) begin tr.code[9]=1; return; end
      if(!(tr.data[1][0]==nvcr_four_byte_value ? geometry.address_switch.enter_nvcr :
                                              geometry.address_switch.exit_nvcr)) begin
        tr.code[9]=1; return;
      end
      nvcr_next={tr.data[2][7:0],tr.data[1][7:0]};
      nvcr_pending=1;
      write_enabled=0;
      busy_until=$realtime+nvcr_program_delay;
      finish_nvcr();
      return;
    end
    if(bfpt_status_read(op) && !tr.opcode_omitted) return;
    if(bfpt_status_write(op) && !tr.opcode_omitted) begin
      if(frame_partial || frame_busy || suspended || frame_qpi || qe_pending || !write_enabled ||
         (tr.data.size()!=1+int'(bfpt_qer.write_bytes) &&
          !(op==8'h01 && tr.data.size()==2))) begin tr.code[12]=1; return; end
      for(int i=1;i<tr.data.size();i++)
        if($isunknown(tr.data[i][7:0])) begin tr.code[12]=1; return; end
      qer_next_sr1=qer_sr1; qer_next_sr2=qer_sr2;
      if(op==8'h01) begin
        qer_next_sr1=tr.data[1][7:0] & 8'hfc;
        if(tr.data.size()==3) qer_next_sr2=tr.data[2][7:0];
        else if(bfpt_qer.clear_sr2_on_short_write) qer_next_sr2=0;
      end else qer_next_sr2=tr.data[1][7:0];
      qe_next=|((bfpt_qer.qe_in_sr1 ? qer_next_sr1 : qer_next_sr2) & bfpt_qer.qe_mask);
      qe_pending=1; qe_write_nv=1;
      qe_ready_at=$realtime+qe_nv_delay;
      busy_until=qe_ready_at;
      finish_qe();
      return;
    end
    if(qe_profile && !bfpt_qer_enabled && !tr.opcode_omitted) begin
      case(op)
        8'h35: return;
        8'h50: begin
          if(frame_partial || tr.data.size()!=1 || frame_busy || suspended || qe_pending)
            tr.code[12]=1;
          else qe_volatile_wren=1;
          return;
        end
        8'h31: begin
          if(frame_partial || tr.data.size()!=2 || $isunknown(tr.data[1][7:0]) ||
             frame_busy || suspended || frame_qpi || qe_pending ||
             (!write_enabled && !qe_volatile_wren)) begin
            tr.code[12]=1;
          end else begin
            qe_pending=1; qe_next=tr.data[1][1]; qe_write_nv=!qe_volatile_wren;
            qe_ready_at=$realtime+(qe_write_nv?qe_nv_delay:qe_volatile_delay);
            if(qe_write_nv) busy_until=qe_ready_at;
            finish_qe();
          end
          qe_volatile_wren=0;
          return;
        end
        8'h04,8'h06: qe_volatile_wren=0;
        default: ;
      endcase
    end
    if(qe_blocks(op)) begin tr.code[12]=1; return; end
    if(nor_identification_enabled && !tr.opcode_omitted) begin
      identity=nor_id_layout(op,frame_qpi);
      if(identity.result_bytes) begin
        if(frame_partial || !nor_id_header_valid(tr.data,identity) ||
           tr.returned.size()<identity.result_bytes) tr.code[11]=1;
        return;
      end
    end
    if(bfpt_read_active(tr)) begin
      if(frame_partial || !sfdp_read_address_valid(tr) || !quad_dummy_complete ||
         $isunknown(tr.mode_bits) || (frame_busy && !suspended)) tr.code[9]=1;
      else begin
        tr.address=address_of(tr);
        if(capacity_bytes && tr.address>=capacity_bytes) tr.code[9]=1;
      end
      return;
    end
    if(dedicated) begin
      if(frame_partial || tr.data.size()<5) begin tr.code[9]=1; return; end
      for(int i=1;i<=4;i++) if($isunknown(tr.data[i][7:0])) begin
        tr.code[9]=1; return;
      end
      if(from_4bait && !geometry.supports_4byte(wire_op)) begin tr.code[9]=1; return; end
      tr.address=address_of(tr);
      if(wire_op==8'h3e) begin
        if(tr.data.size()==5) begin tr.code[9]=1; return; end
        for(int i=5;i<tr.data.size();i++) if($isunknown(tr.data[i][7:0])) begin
          tr.code[9]=1; return;
        end
      end
      if(wire_op inside {8'hbc,8'hec} ||
         (from_4bait && spi_service_types::nor_sfdp_io_opcode(wire_op))) begin
        if(!from_4bait || !quad_dummy_complete || $isunknown(tr.mode_bits) ||
           (frame_busy && !suspended) || (capacity_bytes && tr.address>=capacity_bytes))
          tr.code[9]=1;
        return;
      end
      op=spi_service_types::nor_4byte_base_opcode(op);
      if(from_4bait && geometry.four_byte_sizes.exists(wire_op))
        dedicated_erase=geometry.four_byte_sizes[wire_op];
      else if(!from_4bait && wire_op inside {8'h21,8'hdc})
        dedicated_erase=wire_op==8'h21?4096:65536;
    end
    if(quad_io_enabled && !frame_qpi && op==8'h38) begin
      if(frame_partial || tr.data.size()!=1 || (frame_busy && !suspended)) tr.code[9]=1;
      else begin qpi_mode=1; qpi_parameter=0; end
      return;
    end
    if(frame_qpi && op inside {8'hff,8'hc0}) begin
      if(frame_partial || (frame_busy && !suspended) || tr.data.size()!=(op==8'hc0 ? 2:1) ||
         (op==8'hc0 && $isunknown({tr.data[1][5:4],tr.data[1][1:0]}))) tr.code[9]=1;
      else if(op==8'hff) qpi_mode=0;
      else begin
        qpi_parameter=tr.data[1][7:0];
        qpi_wrap_length=qpi_wrap_bytes(qpi_parameter);
        if(quad_wrap_bytes) quad_wrap_bytes=qpi_wrap_length;
      end
      return;
    end
    if(frame_qpi && op inside {8'h0b,8'h0c}) begin
      if(frame_partial || tr.data.size()<4 || !quad_dummy_complete || $isunknown(quad_origin(tr)) ||
         (frame_busy && !suspended)) tr.code[9]=1;
      else begin
        tr.address=quad_origin(tr);
        if(op==8'h0c) tr.wrap_bytes=qpi_wrap_length;
      end
      return;
    end
    if(quad_io_enabled && !frame_qpi && op==8'h77) begin
      if(frame_partial || tr.data.size()!=5 || frame_busy || $isunknown(tr.data[4][6:4]))
        tr.code[9]=1;
      else begin
        quad_wrap_bytes=quad_io_wrap_bytes(tr.data[4][7:0]);
        qpi_wrap_length=8<<tr.data[4][6:5];
      end
      return;
    end
    if(quad_io_enabled && nor_mode_lanes(op,frame_qpi)) begin
      if(frame_partial || tr.data.size()<5 || !quad_dummy_complete ||
         !quad_io_aligned(op,quad_origin(tr)) || $isunknown(tr.data[4][5:4]) ||
         (frame_busy && !suspended)) tr.code[9]=1;
      else begin
        quad_io_next=(tr.data[4][5:4]==2'b10)?op:0;
        tr.address=quad_origin(tr);
        tr.wrap_bytes=(!frame_qpi && op inside {8'heb,8'he7})?quad_wrap_bytes:0;
      end
      return;
    end
    if(frame_qpi && !(qpi_basic_opcode(op) ||
       (suspend_enabled && op inside {suspend_opcode,resume_opcode}))) begin
      tr.code[9]=1;
      return;
    end
    if(suspend_enabled && tr.data.size()==1) begin
      if(op==suspend_opcode) begin
        if(pending_array && !suspended && (!winbond_suspend_enabled ||
           (!frame_partial && !pending_chip_erase && $realtime>=resuspend_at && status_busy()))) begin
          remaining_ns=busy_until-$realtime;
          suspended=1;
          busy_until=winbond_suspend_enabled?$realtime+winbond_suspend_latency:0;
        end
        return;
      end
      if(op==resume_opcode) begin
        if(suspended && (!winbond_suspend_enabled || (!frame_partial && !status_busy()))) begin
          resumed_work_at=$realtime+(winbond_suspend_enabled?winbond_resume_latency:0);
          resuspend_at=$realtime+(winbond_suspend_enabled?winbond_resuspend_min:0);
          busy_until=resumed_work_at+remaining_ns; suspended=0; write_enabled=0;
        end
        return;
      end
    end
    if($realtime<busy_until) return;
    if(bank_enabled && op==bank_write_opcode) begin
      if(tr.data.size()==2 && (!bank_needs_wren || write_enabled)) begin
        current_bank=tr.data[1][7:0];
        if(bank_needs_wren) write_enabled=0;
      end
      return;
    end
    if(op==clear_flags_opcode) begin
      erase_error=0; program_error=0; protection_error=0; return;
    end
    if(protection_enabled && op==protection_write_op) begin
      if(!write_enabled || suspended || protection_inhibit || protection_frozen ||
         tr.data.size()!=2 || $isunknown(tr.data[1][7:0]) ||
         !protection_map.exists(tr.data[1][7:0] & protection_mask)) begin
        protection_error=1; rejected_protection_writes++;
      end else begin
        protection_value=tr.data[1][7:0];
        protection_frozen=|(protection_value & freeze_mask);
      end
      write_enabled=0;
      return;
    end
    if(suspended) begin
      if(op==8'h06) begin
        write_enabled=(bank_enabled && bank_needs_wren) || operation_limit>1;
        return;
      end
      if(op==8'h04) begin write_enabled=0; return; end
      if(dedicated_erase || qpi_erase || (!dedicated && (erase_bytes.exists(op) || op inside {8'h20,8'h60,8'hc7}))) begin
        if(!nested_erase || operation_limit<2 || op inside {8'h60,8'hc7}) begin
          erase_error=1;
          if(!qpi_erase) write_enabled=0;
          return;
        end
      end else if(op inside {8'h02,8'h32} ||
                  (operations.exists(op) && operations[op].program_data)) begin
        if(operation_limit<2) begin program_error=1; write_enabled=0; return; end
      end else return;
    end
    if(qpi_erase) begin
      if(frame_partial || tr.data.size()!=4 || !sfdp_read_address_valid(tr) || !write_enabled) begin
        tr.code[9]=1; return;
      end
      a=address_of(tr); base=a-a%qpi_erase;
      tr.address=a;
      if((geometry!=null && (!erase_bytes.exists(op) || erase_bytes[op]!=qpi_erase ||
                            !geometry.permits(base,op))) || !admissible(base,qpi_erase)) begin
        erase_error=1; tr.code[9]=1; return;
      end
      park_current(); start_array(1,base,qpi_erase,erase_ns); return;
    end
    if(dedicated_erase || (!dedicated && erase_bytes.exists(op))) begin
      int unsigned span;
      if(!write_enabled || tr.data.size()!=1+addr_len) return;
      span=dedicated?dedicated_erase:erase_bytes[op];
      a=address_of(tr); base=a-a%span;
      if((geometry!=null && (!geometry.permits(base,(dedicated && from_4bait)?wire_op:op,dedicated && from_4bait) ||
           (dedicated && !from_4bait && (!erase_bytes.exists(op) || erase_bytes[op]!=span)))) ||
         !admissible(base,span)) begin
        erase_error=1; write_enabled=0; return;
      end
      park_current(); start_array(1,base,span,erase_ns); return;
    end
    if(!dedicated && operations.exists(op)) begin
      operation_t cfg;
      cfg=operations[op];
      if(cfg.program_data && write_enabled && tr.data.size()>1+cfg.address_bytes) begin
        a=custom_address(tr,cfg); base=a-a%page_size;
        if(!admissible(base,page_size)) begin program_error=1; write_enabled=0; return; end
        park_current();
        for(int i=1+cfg.address_bytes;i<tr.data.size();i++) begin
          if(capacity_bytes && a>=capacity_bytes) break;
          stage_byte(a,tr.data[i][7:0]); a=base+(a+1)%page_size;
        end
        start_array(0,base,page_size,program_ns);
      end
      return;
    end
    case(op)
      8'h06:write_enabled=1;
      8'h04:write_enabled=0;
      8'hb7:four_byte=1;
      8'he9:four_byte=0;
      8'h02,8'h32: if(write_enabled && tr.data.size()>addr_len+1) begin
        a=address_of(tr); base=a-a%page_size;
        if(!admissible(base,page_size)) begin program_error=1; write_enabled=0; return; end
        park_current();
        for(int i=addr_len+1;i<tr.data.size();i++) begin
          if(capacity_bytes && a>=capacity_bytes) break;
          stage_byte(a,tr.data[i][7:0]);
          a=base+(a+1)%page_size;
        end
        start_array(0,base,page_size,program_ns);
      end
      8'h20: if(write_enabled && tr.data.size()==addr_len+1) begin
        // The legacy 20h default is only available without SFDP.
        if(geometry!=null || !sector_size) begin erase_error=1; write_enabled=0; return; end
        a=address_of(tr); base=a-a%sector_size;
        if(!admissible(base,sector_size)) begin erase_error=1; write_enabled=0; return; end
        park_current(); start_array(1,base,sector_size,erase_ns);
      end
      8'hc7,8'h60:if(write_enabled) begin
        if(individual_locks_enabled ? locked_range(0,capacity_bytes) :
           (protected_sector.num() || register_locked(0,capacity_bytes))) begin
          erase_error=1; write_enabled=0; return;
        end
        start_array(1,0,64'h10000000000,erase_ns,1);
      end
    endcase
  endfunction

  task automatic idle();
    dq_out=0; dq_oe=0;
  endtask

  typedef spi_service_types::phase_t phase_t;
  typedef phase_t plan_t[$];
  typedef spi_service_types::word_t word_plan_t[$];
  typedef struct {plan_t phases; word_plan_t words; int clock_mode;} selection_t;
  mailbox #(selection_t) plans=new();

  task automatic post_words(input word_plan_t plan,input int clock_mode=-1);
    selection_t selection;
    if(!spi_service_types::valid_words(plan,1)) $fatal(1,"Invalid SPI word plan");
    if(clock_mode < -1 || clock_mode>3) $fatal(1,"Invalid SPI clock mode");
    selection.clock_mode=clock_mode;
    selection.words=plan;
    plans.put(selection);
  endtask

  task automatic respond_words(input word_plan_t plan,input bit [1:0] selected_mode);
    packet q;
    bit complete;
    q=new(); q.meta=selected_mode; complete=0; dq_oe=0;
    fork
      begin
        foreach(plan[i]) begin
          int unsigned n,bits_n,pin_base;
          logic [31:0] received[$];
          bit transmit,receive;
          n=plan[i].lanes; bits_n=plan[i].width;
          transmit=plan[i].direction!=0;
          receive=plan[i].direction inside {0,2};
          pin_base=(n==1 && plan[i].direction!=3)?1:0;
          repeat((bits_n+31)/32) received.push_back(0);
          dq_oe=0;
          repeat(plan[i].gap) @(sclk);
          for(int unsigned j=0;j<bits_n;j+=n) begin
            int unsigned idx;
            idx=plan[i].lsb?j:bits_n-n-j;
            if(!plan[i].ddr && selected_mode[0]) @(sclk);
            if(transmit) begin
              dq_out=(plan[i].reply[idx/32]>>(idx%32))<<pin_base;
              dq_oe=((1<<n)-1)<<pin_base;
            end
            @(sclk);
            if(receive) for(int k=0;k<n;k++)
              received[(idx+k)/32][(idx+k)%32]=dq_in[k];
            @(posedge clk);
            if(!plan[i].ddr && !selected_mode[0]) @(sclk);
          end
          foreach(received[k]) begin
            logic [31:0] valid_mask,value;
            valid_mask='1;
            if(k==received.size()-1 && bits_n%32) valid_mask=valid_mask>>(32-bits_n%32);
            value=transmit?(plan[i].reply[k]&valid_mask):0;
            q.data.push_back(receive?received[k]:value);
            q.returned.push_back(value);
            q.mask.push_back(transmit?valid_mask:0);
            q.side.push_back(i); q.count++;
          end
        end
        dq_oe=0; complete=1;
        forever begin @(sclk); if(cs_n===0) q.code=2; end
      end
      @(posedge cs_n);
    join_any
    disable fork;
    if(!complete) q.code=1;
    idle(); notify_request(q);
  endtask

  task automatic post_phases(input plan_t plan,input int clock_mode=-1);
    selection_t selection;
    if(!plan.size()) $fatal(1,"Empty SPI plan");
    foreach(plan[i]) if(!(plan[i].lanes inside {1,2,4,8}))
      $fatal(1,"Invalid SPI lane count");
    if(clock_mode < -1 || clock_mode>3) $fatal(1,"Invalid SPI clock mode");
    selection.clock_mode=clock_mode;
    selection.phases=plan;
    plans.put(selection);
  endtask

  task automatic respond_phases(input plan_t plan,input bit [1:0] selected_mode);
    packet q;
    bit complete;
    q=new(); q.meta=selected_mode; complete=0; dq_oe=0;
    fork
      begin
        foreach(plan[i]) begin
          int width;
          width=plan[i].lanes;
          dq_oe=0;
          repeat(plan[i].dummy_edges) @(sclk);
          for(int j=0;j<plan[i].bytes.size();j++) begin
            logic [7:0] octet;
            octet=0;
            for(int k=0;k<8;k+=width) begin
              int offset;
              offset=plan[i].lsb?k:8-width-k;
              if(!plan[i].ddr && selected_mode[0]) @(sclk);
              if(plan[i].read_en) begin
                dq_oe=width==1?2:(1<<width)-1;
                dq_out=(plan[i].bytes[j]>>offset)<<(width==1?1:0);
              end else dq_oe=0;
              @(sclk);
              for(int bit_no=0;bit_no<width;bit_no++) begin
                octet[offset+bit_no]=plan[i].read_en?
                  dq_out[width==1?1:bit_no]:dq_in[bit_no];
              end
              @(posedge clk);
              if(!plan[i].ddr && !selected_mode[0]) @(sclk);
            end
            q.data.push_back(octet);
            q.mask.push_back(plan[i].read_en?'hff:0);
            q.side.push_back(i); q.count++;
          end
        end
        dq_oe=0; complete=1;
        forever begin @(sclk); if(cs_n===0) q.code=2; end
      end
      @(posedge cs_n);
    join_any
    disable fork;
    if(!complete) q.code=1;
    idle(); notify_request(q);
  endtask

  task automatic respond();
    packet q,r;
    selection_t selection;
    wait(cs_n===0);
    frame_qpi=flash_enabled && quad_io_enabled && qpi_mode;
    frame_reset_busy=nor_reset_enabled && $realtime<nor_reset_ready_at;
    if(flash_enabled && (power_enabled || quad_io_enabled || dedicated_4byte_opcodes ||
                         nor_reset_enabled || nor_identification_enabled || bfpt_io_enabled ||
                         bfpt_qer_enabled || bfpt_address_control)) begin
      finish_array();
      frame_qe=qe_value;
      quad_dummy_complete=0;
      frame_partial=0; frame_power=power_state();
      frame_busy=pending_array || suspended || $realtime<busy_until;
    end
    if(!frame_reset_busy && !nor_reset_armed && !quad_io_next && !frame_qpi &&
       !(flash_enabled && power_enabled && frame_power!=POWER_READY) &&
       plans.try_get(selection)) begin
      nor_reset_armed=0;
      if(selection.words.size()) respond_words(selection.words,selection.clock_mode<0?mode:selection.clock_mode[1:0]);
      else respond_phases(selection.phases,selection.clock_mode<0?mode:selection.clock_mode[1:0]);
      return;
    end
    q=new(); q.qpi=frame_qpi; if(flash_enabled) r=new(); else next_reply(r);
    if(flash_enabled && quad_io_enabled && quad_io_next &&
       (!power_enabled || frame_power==POWER_READY)) begin
      q.opcode_omitted=1;
      q.data.push_back(quad_io_next);
    end
    fork
      begin
        int lanes,n,phase_no,idx;
        logic [31:0] reply_byte;
        logic [31:0] v;
        bit double_rate,quad_read,quad_wrap,qpi_read,dedicated,sfdp_io,power_reply;
        spi_service_types::nor_io_t io_timing;
        nor_id_layout_t identity;
        logic [7:0] decode_op;
        phase_no=q.opcode_omitted?1:0;
        forever begin
          double_rate=ddr; identity='0; power_reply=0;
          lanes=phase_no==0?command_lanes:data_lanes;
          if(flash_enabled) begin
            lanes=frame_qpi?4:1;
            if(phase_no==1) begin
              if((!power_enabled || (frame_power==POWER_READY && !(q.data[0][7:0] inside {sleep_op,wake_op}))) &&
                 !$isunknown(q.data[0][7:0]) && aliases.exists(q.data[0][7:0]))
                q.data[0]=aliases[q.data[0][7:0]];
              dedicated=is_dedicated(q.data[0][7:0]);
              sfdp_io=bfpt_read_active(q) || (dedicated &&
                      (q.data[0][7:0] inside {8'hbc,8'hec} ||
                       (geometry!=null && geometry.four_byte_ptr &&
                        spi_service_types::nor_sfdp_io_opcode(q.data[0][7:0]))));
              io_timing='0;
              if(sfdp_io && geometry!=null && geometry.io_timing.exists(q.data[0][7:0]))
                io_timing=geometry.io_timing[q.data[0][7:0]];
              decode_op=dedicated?spi_service_types::nor_4byte_base_opcode(q.data[0][7:0]):q.data[0][7:0];
              turnaround=1+address_bytes(q.data[0][7:0]);
              if(bfpt_bar_enabled() && q.data[0][7:0]===8'h16) turnaround=1;
              if(bfpt_ear_enabled() && q.data[0][7:0]===8'hc8) turnaround=1;
              if(bfpt_nvcr_enabled() && q.data[0][7:0]===8'hb5) turnaround=1;
              dummy_edges=(decode_op inside {8'h0b,8'h6b,8'h5a} ||
                           (dedicated && decode_op===8'h3b))?16:0;
              if(sfdp_io) dummy_edges=2*io_timing.wait_clocks;
            end
            quad_read=quad_io_enabled && phase_no && !sfdp_io &&
                      nor_mode_lanes(q.data[0][7:0],frame_qpi)!=0;
            quad_wrap=quad_io_enabled && !frame_qpi && phase_no && q.data[0][7:0]===8'h77;
            qpi_read=frame_qpi && phase_no && q.data[0][7:0] inside {8'h0b,8'h0c};
            power_reply=power_enabled && phase_no && !q.opcode_omitted &&
                        q.data[0][7:0]===wake_op &&
                        (frame_power inside {POWER_READY,POWER_ASLEEP}) &&
                        !frame_busy && phase_no>signature_dummy;
            if(nor_identification_enabled && phase_no && !q.opcode_omitted)
              identity=nor_id_layout(q.data[0][7:0],frame_qpi);
            if(identity.result_bytes) begin
              lanes=identity.lanes; turnaround=identity.header_bytes;
              dummy_edges=identity.dummy_edges; double_rate=0;
            end else if(quad_read || quad_wrap) begin
              turnaround=5;
              dummy_edges=frame_qpi?qpi_dummy_edges(qpi_parameter,1):
                         quad_read?quad_io_dummy_edges(q.data[0][7:0]):0;
              lanes=quad_read?nor_mode_lanes(q.data[0][7:0],frame_qpi):4;
              double_rate=0;
            end else if(phase_no && reads_status(q.data[0][7:0])) begin
              turnaround=1; dummy_edges=0; double_rate=0;
            end else if(frame_qpi) begin
              turnaround=phase_no && q.data[0][7:0]===8'h05 ? 1:4;
              dummy_edges=qpi_read?qpi_dummy_edges(qpi_parameter,0):0;
            end else if(phase_no && operations.exists(q.data[0][7:0])) begin
              operation_t op;
              op=operations[q.data[0][7:0]];
              turnaround=1+op.address_bytes; dummy_edges=2*op.dummy_clocks;
              lanes=phase_no<turnaround?op.address_lanes:op.payload_lanes;
              if(phase_no<turnaround && address_ddr.exists(q.data[0][7:0]))
                double_rate=address_ddr[q.data[0][7:0]];
              if(phase_no>=turnaround && payload_ddr.exists(q.data[0][7:0]))
                double_rate=payload_ddr[q.data[0][7:0]];
            end else if(phase_no && sfdp_io && io_timing.lanes) begin
              double_rate=0;
              lanes=phase_no<turnaround ? spi_service_types::nor_sfdp_address_lanes(q.data[0][7:0]) :
                                          io_timing.lanes;
            end else if(phase_no && dedicated) begin
              double_rate=0;
              if(sfdp_io && phase_no<turnaround)
                lanes=spi_service_types::nor_sfdp_address_lanes(q.data[0][7:0]);
              else if(q.data[0][7:0]===8'h3e) lanes=4;
              else if(phase_no>=turnaround) begin
                if(decode_op inside {8'h6b,8'h32}) lanes=4;
                else if(decode_op===8'h3b) lanes=2;
              end
            end else if(phase_no>=turnaround && phase_no && q.data[0] inside {8'h6b,8'h32}) lanes=4;
          end
          if(!flash_enabled && phase_no==1) begin
            packet match;
            if(take_key(q.data[0][7:0],match)) r=match;
          end
          reply_byte=flash_enabled?lookup(q,phase_no):r.word(phase_no);
          n=8/lanes; v=0;
          if(sfdp_io && phase_no==turnaround) begin
            dq_oe=0;
            q.mode_width=0;
            q.mode_bits=0;
            repeat(io_timing.mode_clocks) begin
              if(mode[0]) @(sclk);
              @(sclk);
              q.mode_bits=(q.mode_bits<<lanes) | (dq_in & ((1<<lanes)-1));
              q.mode_width+=lanes;
              if(!mode[0]) @(sclk);
            end
          end
          if(phase_no==turnaround && dummy_edges) begin
            dq_oe=0; repeat(dummy_edges) @(sclk);
          end
          if((quad_read || qpi_read || sfdp_io) && phase_no==turnaround) quad_dummy_complete=1;
          for(int k=0;k<n;k++) begin
            if(!double_rate && mode[0]) @(sclk);
            idx=lsb_first?k*lanes:8-(k+1)*lanes;
            dq_oe=lanes==1?2:(phase_no>=turnaround?(1<<lanes)-1:0);
            if(flash_enabled && quad_io_enabled && (!phase_no || quad_wrap ||
               (quad_read && (phase_no<turnaround || !quad_io_aligned(q.data[0][7:0],quad_origin(q)) ||
                              (frame_busy && !suspended))))) dq_oe=0;
            else if(frame_qpi && !(qpi_read || quad_read || reads_status(q.data[0][7:0])))
              dq_oe=0;
            else if(!frame_qpi && flash_enabled && phase_no && operations.exists(q.data[0][7:0])) begin
              if(phase_no<turnaround || operations[q.data[0][7:0]].program_data) dq_oe=0;
            end else if(flash_enabled && phase_no && q.data[0]==8'h32) dq_oe=0;
            if(flash_enabled && phase_no && dedicated &&
               (phase_no<turnaround || !(decode_op inside {8'h03,8'h0b,8'h3b,8'h6b,8'hbb,8'heb}) ||
                (sfdp_io && (!io_timing.lanes || $isunknown(q.mode_bits) ||
                            (frame_busy && !suspended))))) dq_oe=0;
            if(sfdp_io && (phase_no<turnaround || !sfdp_read_address_valid(q) ||
               $isunknown(q.mode_bits) || (frame_busy && !suspended))) dq_oe=0;
            if(flash_enabled && power_enabled) begin
              if(!phase_no || frame_power!=POWER_READY || (!q.opcode_omitted && q.data[0]===sleep_op)) dq_oe=0;
              if(phase_no && !q.opcode_omitted && q.data[0]===wake_op)
                dq_oe=power_reply?(frame_qpi?8'h0f:8'h02):0;
            end
            if(identity.result_bytes)
              dq_oe=nor_identity_driven(q,identity,phase_no) ? (lanes==1?2:(1<<lanes)-1) : 0;
            else if(!phase_no && nor_identification_enabled) dq_oe=0;
            if(individual_locks_enabled && phase_no && !q.opcode_omitted) begin
              if(q.data[0][7:0]===8'h3d)
                dq_oe=block_lock_read_driven(q,phase_no)?(frame_qpi?8'h0f:8'h02):0;
              else if(nor_block_lock_opcode(q.data[0][7:0]) || q.data[0][7:0]===8'h11)
                dq_oe=0;
            end
            if(phase_no && (qe_blocks(q.data[0][7:0]) || bfpt_status_write(q.data[0][7:0]) ||
               (qe_profile && !bfpt_qer_enabled && q.data[0][7:0] inside {8'h31,8'h50}))) dq_oe=0;
            if(phase_no && bfpt_address_control &&
               (q.data[0][7:0] inside {8'hb7,8'he9} ||
                (bfpt_bar_enabled() && q.data[0][7:0]===8'h17) ||
                (bfpt_ear_enabled() && q.data[0][7:0]===8'hc5) ||
                (bfpt_nvcr_enabled() && q.data[0][7:0]===8'hb1))) dq_oe=0;
            if(nor_reset_enabled && (frame_reset_busy || !phase_no ||
               (q.data[0][7:0] inside {8'h66,8'h99}))) dq_oe=0;
            dq_out=lanes==1?((reply_byte>>idx)&1)<<1:(reply_byte>>idx);
            @(sclk);
            frame_partial=(k+1<n);
            v|=(dq_in & ((1<<lanes)-1))<<idx;
            if(!double_rate && !mode[0] && k!=n-1) @(sclk);
          end
          q.data.push_back(v);
          if(phase_no && q.data[0][7:0]===8'h3d && block_lock_read_driven(q,phase_no))
            q.returned.push_back(reply_byte[7:0]);
          if(power_reply && dq_oe!=0) q.returned.push_back(reply_byte[7:0]);
          if(identity.result_bytes && nor_identity_driven(q,identity,phase_no))
            q.returned.push_back(reply_byte[7:0]);
          if((quad_read || qpi_read || sfdp_io || (dedicated && decode_op inside {8'h03,8'h0b,8'h3b,8'h6b}))
             && phase_no>=turnaround) q.returned.push_back(reply_byte[7:0]);
          if(phase_no==0 && opcodes.exists(v[7:0])) r=opcodes[v[7:0]];
          if(!double_rate && !mode[0]) @(sclk);
          phase_no++;
        end
      end
      @(posedge cs_n);
    join_any
    disable fork;
    if(flash_enabled) flash_commit(q);
    idle(); notify_request(q);
  endtask

  task automatic serve();
    if(running) $fatal(1,"Responder already active");
    if(individual_locks_enabled) begin
      byte unsigned reserved[7]='{8'h11,8'h15,8'h36,8'h39,8'h3d,8'h7e,8'h98};
      if(!flash_enabled || !qe_profile || bfpt_qer_enabled || capacity_bytes!=WINBOND_LOCK_CAPACITY)
        $fatal(1,"Winbond block locks require a 16 MiB Quad status profile");
      foreach(reserved[i])
        if(nor_reset_opcode_conflict(reserved[i])) $fatal(1,"Winbond block lock opcode conflict");
      foreach(aliases[op]) if(nor_block_lock_opcode(aliases[op]) || aliases[op] inside {8'h11,8'h15})
        $fatal(1,"Winbond block lock and WPS opcodes cannot be alias targets");
    end
    if(winbond_suspend_enabled && (!qe_profile || bfpt_qer_enabled || !suspend_enabled ||
       suspend_opcode!=8'h75 || resume_opcode!=8'h7a ||
       nor_reset_opcode_conflict(8'h75,0) || nor_reset_opcode_conflict(8'h7a,0)))
      $fatal(1,"Winbond suspend requires the Quad status profile and distinct 75h and 7Ah opcodes");
    if(bfpt_address_control) begin
      if(!flash_enabled || ddr || lsb_first || !(mode inside {0,3}) || geometry==null ||
         ((bfpt_bar_enabled() || bfpt_ear_enabled()) && bank_enabled))
        $fatal(1,"Invalid BFPT address mode profile");
      if(nor_reset_opcode_conflict(8'hb7) || nor_reset_opcode_conflict(8'he9) ||
         (bfpt_bar_enabled() && (nor_reset_opcode_conflict(8'h16) || nor_reset_opcode_conflict(8'h17))) ||
         (bfpt_ear_enabled() && (nor_reset_opcode_conflict(8'hc5) || nor_reset_opcode_conflict(8'hc8))) ||
         (bfpt_nvcr_enabled() && ($isunknown({bfpt_nvcr,nvcr_program_delay}) ||
                                  nor_reset_opcode_conflict(8'hb1) || nor_reset_opcode_conflict(8'hb5))))
        $fatal(1,"BFPT address mode opcode conflict");
      foreach(aliases[op])
        if(aliases[op] inside {8'hb7,8'he9} || (bfpt_bar_enabled() && aliases[op] inside {8'h16,8'h17}) ||
           (bfpt_ear_enabled() && aliases[op] inside {8'hc5,8'hc8}) ||
           (bfpt_nvcr_enabled() && aliases[op] inside {8'hb1,8'hb5}))
          $fatal(1,"BFPT address mode opcodes cannot be alias targets");
    end
    if(bfpt_qer_enabled) begin
      if(!flash_enabled || ddr || lsb_first || !(mode inside {0,3}) ||
         geometry==null || geometry.qer!=bfpt_qer)
        $fatal(1,"Invalid BFPT Quad Enable profile");
      for(int i=1;i<256;i++) begin
        byte unsigned op;
        op=8'(i);
        if(!bfpt_status_read(op) && !bfpt_status_write(op)) continue;
        if(nor_reset_opcode_conflict(op)) $fatal(1,"BFPT Quad Enable opcode conflict");
      end
      foreach(aliases[op])
        if(bfpt_status_read(aliases[op]) || bfpt_status_write(aliases[op]))
          $fatal(1,"BFPT Quad Enable cannot be an alias target");
    end else if(qe_profile) begin
      byte unsigned reserved[3]='{8'h31,8'h35,8'h50};
      foreach(reserved[i])
        if(nor_reset_opcode_conflict(reserved[i])) $fatal(1,"NOR Quad status opcode conflict");
      foreach(aliases[op])
        if(aliases[op] inside {8'h31,8'h35,8'h50}) $fatal(1,"NOR Quad status cannot be an alias target");
    end
    if(nor_reset_enabled) begin
      if(!flash_enabled || ddr || lsb_first || !(mode inside {0,3}) ||
         nor_reset_opcode_conflict(8'h66) || nor_reset_opcode_conflict(8'h99))
        $fatal(1,"Invalid NOR software reset profile or opcode conflict");
      foreach(aliases[op])
        if(aliases[op] inside {8'h66,8'h99}) $fatal(1,"NOR reset opcodes cannot be alias targets");
    end
    if(nor_identification_enabled) begin
      byte unsigned reserved[5]='{8'h4b,8'h90,8'h92,8'h94,8'h9f};
      if(!flash_enabled || ddr || lsb_first || !(mode inside {0,3}))
        $fatal(1,"NOR identification requires the SDR flash profile");
      foreach(reserved[i])
        if(nor_reset_opcode_conflict(reserved[i])) $fatal(1,"NOR identification opcode conflict");
      foreach(aliases[op])
        if(aliases[op] inside {8'h4b,8'h90,8'h92,8'h94,8'h9f})
          $fatal(1,"NOR identification opcodes cannot be alias targets");
    end
    if(quad_io_enabled && !quad_io_config_valid()) $fatal(1,"Invalid NOR Quad I/O profile");
    if(dedicated_4byte_opcodes) begin
      if(!flash_enabled || ddr || lsb_first || !(mode inside {0,3}))
        $fatal(1,"Dedicated four-byte NOR instructions require the SDR flash profile");
      for(int i=0;i<256;i++) begin
        byte unsigned op;
        op=8'(i);
        if(!is_dedicated(op)) continue;
        if(dedicated_opcode_conflict(op,geometry)) $fatal(1,"Dedicated four-byte NOR opcode conflict");
      end
    end
    reset_nvcr();
    running=1;
    idle();
    forever begin
      wait(rst_n===1);
      fork
        begin forever respond(); end
        wait(rst_n!==1);
      join_any
      disable fork;
      idle();
      current_bank=0; write_enabled=0; quad_io_next=0; quad_wrap_bytes=0;
      if(bfpt_address_control) four_byte=geometry.address_mode==2;
      nor_reset_armed=0; nor_reset_ready_at=0; frame_reset_busy=0;
      qpi_mode=0; frame_qpi=0; qpi_parameter=0; qpi_wrap_length=8;
      power_down=0; power_deadline=0; frame_power=POWER_READY; frame_busy=0;
      protection_value=protection_reset;
      protection_frozen=|(protection_reset & freeze_mask);
      protection_error=0; rejected_protection_writes=0;
      finish_qe();
      reset_qe();
      reset_nvcr();
      if(pending_array) cancel_array();
      launch_count=0;
      reset_epoch++;
      if(flush_on_reset) discard_queued();
    end
  endtask

  longint unsigned last_ticket=0;
  task automatic notify_request(input packet q,input bit reactive=0);
    packet snapshot;
    last_ticket++;
    q.ticket=last_ticket; q.epoch=reset_epoch;
    q.needs_reply=reactive;
    snapshot=new q;

    requests.put(snapshot);
  endtask
  function automatic void discard_queued();
    packet old;
    selection_t old_plan;
    while(plans.try_get(old_plan)) begin end
    by_key.delete();
    while(requests.try_get(old)) begin end
    while(replies.try_get(old)) begin end

  endfunction
endinterface
