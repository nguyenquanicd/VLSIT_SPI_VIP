// SPDX-License-Identifier: Apache-2.0


task automatic transfer_block(
  input int unsigned mode, lanes, bits_per_word, lsb_first, read_index, dummy,
  inout logic [31:0] words[$],
  input logic [31:0] masks[$],
  output logic [31:0] responses[$],
  output int unsigned status
);
  status=0; responses.delete();
  begin : execute_block
  int mask,index;
  logic [31:0] rxword;
  if(!words.size() || mode>3 || !(lanes inside {1,2,4,8}) ||
     !bits_per_word || bits_per_word>32 || bits_per_word%lanes) begin status=1; return; end
  mask=(1<<lanes)-1; sclk=mode[1]; tick(); cs_n=0;
  foreach(words[i]) begin
    if(i==read_index) begin
      dq_oe=0; repeat(dummy) begin tick(); sclk=!sclk; tick(); sclk=!sclk; end
    end
    dq_oe=lanes==1?1:(i>=read_index?0:mask); rxword=0;
    for(int j=0;j<bits_per_word;j+=lanes) begin
      index=lsb_first?j:bits_per_word-lanes-j;
      if(!mode[0]) dq_out=(words[i]>>index)&mask;
      tick(); sclk=!sclk;
      if(mode[0]) dq_out=(words[i]>>index)&mask;
      else rxword|=(lanes==1?{31'b0,dq_in[1]}:(dq_in&mask))<<index;
      tick(); sclk=!sclk;
      if(mode[0]) rxword|=(lanes==1?{31'b0,dq_in[1]}:(dq_in&mask))<<index;
    end
    responses.push_back(rxword);
  end
  tick(); cs_n=1; dq_oe=0; tick();
  end
endtask


task automatic exchange_phases(input byte unsigned header[$],input int unsigned command_width,
  input int unsigned data_width,input bit ddr,input int unsigned gap_edges,
  inout byte unsigned payload[$],input bit reading);
  int m;
  if(!(command_width inside {1,2,4,8}) || !(data_width inside {1,2,4,8})) $fatal(1,"SPI lanes");
  tick(); sclk=0; cs_n=0;
  m=(1<<command_width)-1; dq_oe=m;
  foreach(header[i]) for(int k=8-command_width;k>=0;k-=command_width) begin
    dq_out=(header[i]>>k)&m; tick(); sclk=1; tick(); sclk=0;
  end
  dq_oe=0; repeat(gap_edges) begin tick(); sclk=!sclk; end
  m=(1<<data_width)-1; dq_oe=reading?0:m;
  foreach(payload[i]) begin
    if(reading) payload[i]=0;
    for(int k=8-data_width;k>=0;k-=data_width) begin
      dq_out=(payload[i]>>k)&m; tick(); sclk=!sclk;
      if(reading) payload[i]|=(data_width==1?int'(dq_in[1]):(dq_in&m))<<k;
      if(!ddr) begin tick(); sclk=!sclk; end
    end
  end
  tick(); cs_n=1; dq_oe=0; sclk=0;
endtask


// Independent mode, bit order, lane count and edge rate for each phase.
typedef spi_service_types::phase_t phase_t;
task automatic transaction(input bit[1:0] mode,inout phase_t phases[$],output int status,
    input int unsigned setup_extra=0,hold_extra=0);
  int lane_count,index;
  status=1;
  if(!phases.size() || $isunknown({setup_extra,hold_extra})) return;
  foreach(phases[i]) if(!(phases[i].lanes inside {1,2,4,8})) return;
  sclk=mode[1]; dq_oe=0; tick(); cs_n=0;
  repeat(setup_extra) tick();
  foreach(phases[i]) begin
    lane_count=phases[i].lanes;
    dq_oe=0;
    repeat(phases[i].dummy_edges) begin tick(); sclk=!sclk; end
    dq_oe=phases[i].read_en?0:(1<<lane_count)-1;
    for(int j=0;j<phases[i].bytes.size();j++) begin
      for(int k=0;k<8;k+=lane_count) begin
        index=phases[i].lsb?k:8-k-lane_count;
        if(!phases[i].ddr && mode[0]) begin tick(); sclk=!sclk; end
        if(!phases[i].read_en) dq_out=phases[i].bytes[j]>>index;
        tick();
        if(phases[i].read_en) for(int l=0;l<lane_count;l++)
          phases[i].bytes[j][index+l]=dq_in[lane_count==1?1:l];
        sclk=!sclk;
        // Retain this symbol through the monitor sample before launching
        // a new DDR symbol or changing ownership at a phase boundary.
        sample_edge();
        if(!phases[i].ddr && !mode[0]) begin tick(); sclk=!sclk; end
      end
    end
  end
  repeat(hold_extra) tick();
  tick(); cs_n=1; dq_oe=0; sclk=mode[1]; status=0;
endtask


// Physical selections own their flash wire-mode and read-parameter state.
byte unsigned quad_io_next[int unsigned],qpi_parameter[int unsigned];
bit qpi_enabled[int unsigned];
bit sfdp_four_byte_mode[int unsigned];
int unsigned quad_reset_epoch=0;
always @(negedge rst_n) begin
  quad_io_next.delete(); qpi_enabled.delete(); qpi_parameter.delete();
  sfdp_four_byte_mode.delete();
  quad_reset_epoch++;
end

// Bank register and array commands each occupy a separate chip select.
task automatic nor_frame(input bit [1:0] mode,input logic [7:0] header[$],
    input bit rd,input int unsigned lanes,dummy_edges,
    inout logic [7:0] payload[$],output int status);
  phase_t cmd,data_phase,plan[$];
  bit qpi;
  qpi=qpi_enabled.exists(selected_device);
  status=1;
  if(quad_io_next.exists(selected_device)) return;
  if(qpi && (!header.size() ||
     !(spi_service_types::qpi_basic_opcode(header[0]) || (rd && header[0]===8'h35)))) return;
  cmd.lanes=qpi?4:1; cmd.bytes=header; plan.push_back(cmd);
  if(payload.size()) begin
    data_phase.read_en=rd; data_phase.lanes=qpi?4:lanes;
    data_phase.dummy_edges=dummy_edges; data_phase.bytes=payload;
    plan.push_back(data_phase);
  end
  transaction(mode,plan,status);
  if(!status && rd && payload.size()) payload=plan[1].bytes;
endtask

task automatic nor_quad_read(input bit [1:0] mode,input byte unsigned opcode,
    input logic [23:0] address,input bit continue_read,
    inout logic [7:0] payload[$],output int status,
    input int unsigned setup_extra=0,hold_extra=0);
  phase_t command,address_mode,data_phase,phases[$];
  int unsigned device,epoch,lanes;
  bit qpi;
  status=1; device=selected_device; epoch=quad_reset_epoch;
  qpi=qpi_enabled.exists(device); lanes=spi_service_types::nor_mode_lanes(opcode,qpi);
  if(rst_n!==1 || !(mode inside {0,3}) || !lanes ||
     !spi_service_types::quad_io_aligned(opcode,address)) return;
  if(quad_io_next.exists(device)) begin
    if(quad_io_next[device]!=opcode) return;
  end else begin
    command.lanes=qpi?4:1; command.dummy_edges=0; command.bytes='{opcode};
    phases.push_back(command);
  end
  address_mode.lanes=lanes; address_mode.dummy_edges=0;
  address_mode.bytes='{address[23:16],address[15:8],address[7:0],continue_read?8'ha0:8'hff};
  phases.push_back(address_mode);
  data_phase.lanes=lanes; data_phase.read_en=1;
  data_phase.dummy_edges=qpi?spi_service_types::qpi_dummy_edges(qpi_parameter[device],1):
                             spi_service_types::quad_io_dummy_edges(opcode);
  data_phase.bytes=payload; phases.push_back(data_phase);
  transaction(mode,phases,status,setup_extra,hold_extra);
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  if(!status) begin
    payload=phases[$].bytes;
    if(continue_read) quad_io_next[device]=opcode;
    else quad_io_next.delete(device);
  end
endtask

task automatic nor_quad_wrap(input bit [1:0] mode,input int unsigned wrap_bytes,
    output int status,input int unsigned setup_extra=0,hold_extra=0);
  phase_t command,data_phase,phases[$];
  logic [7:0] setting;
  int unsigned epoch;
  status=1; epoch=quad_reset_epoch;
  if(rst_n!==1 || !(mode inside {0,3}) || quad_io_next.exists(selected_device) ||
     qpi_enabled.exists(selected_device)) return;
  case(wrap_bytes)
    0:setting=8'h10;
    8:setting=8'h00;
    16:setting=8'h20;
    32:setting=8'h40;
    64:setting=8'h60;
    default:return;
  endcase
  command.lanes=1; command.dummy_edges=0; command.bytes='{8'h77};
  data_phase.lanes=4; data_phase.dummy_edges=0; data_phase.bytes='{0,0,0,setting};
  phases.push_back(command); phases.push_back(data_phase);
  transaction(mode,phases,status,setup_extra,hold_extra);
  if(rst_n!==1 || epoch!=quad_reset_epoch) status=1;
endtask

task automatic nor_qpi_control(input bit [1:0] mode,input byte unsigned opcode,
    input logic [7:0] parameters,output int status,
    input int unsigned setup_extra=0,hold_extra=0,input bit check_qe=0);
  phase_t cmd,plan[$];
  logic [7:0] sr2;
  int unsigned device,epoch;
  bit qpi;
  status=1; device=selected_device; epoch=quad_reset_epoch;
  qpi=qpi_enabled.exists(device);
  if(rst_n!==1 || !(mode inside {0,3}) || quad_io_next.exists(device)) return;
  if(qpi ? !(opcode inside {8'hff,8'hc0}) : opcode!=8'h38) return;
  if(opcode==8'hc0 && $isunknown(parameters)) return;
  if(check_qe && opcode==8'h38) begin
    nor_wait(mode,1,status); if(status) return;
    nor_read_quad_status(mode,sr2,status); if(status) return;
    if(sr2[1]!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=4; return; end
  end
  cmd.lanes=qpi?4:1; cmd.dummy_edges=0; cmd.bytes='{opcode};
  if(opcode==8'hc0) cmd.bytes.push_back(parameters);
  plan.push_back(cmd);
  transaction(mode,plan,status,setup_extra,hold_extra);
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  if(!status) case(opcode)
    8'h38: begin qpi_enabled[device]=1; qpi_parameter[device]=0; end
    8'hff: begin qpi_enabled.delete(device); qpi_parameter.delete(device); end
    8'hc0: qpi_parameter[device]=parameters;
    default: ;
  endcase
endtask

task automatic nor_read_quad_status(input bit [1:0] mode,
    output logic [7:0] sr2,output int status);
  logic [7:0] payload[$];
  sr2='x; status=1;
  if(rst_n!==1 || !(mode inside {0,3})) return;
  payload='{0};
  nor_frame(mode,'{8'h35},1,1,0,payload,status);
  if(status) return;
  sr2=payload[0];
  if($isunknown(sr2)) status=4;
endtask

task automatic nor_set_qe(input bit [1:0] mode,input bit value,volatile_write,
    input time refresh_time,input int unsigned polls,
    output logic [7:0] sr2,output int status);
  logic [7:0] payload[$],empty[$];
  int unsigned device,epoch;
  sr2='x; status=1;
  device=selected_device; epoch=quad_reset_epoch;
  if(rst_n!==1 || !(mode inside {0,3}) || qpi_enabled.exists(device) || !polls) return;
  nor_wait(mode,polls,status); if(status) return;
  nor_read_quad_status(mode,sr2,status); if(status) return;
  if(volatile_write) begin
    nor_frame(mode,'{8'h04},0,1,0,empty,status); if(status) return;
    nor_frame(mode,'{8'h50},0,1,0,empty,status);
  end else nor_frame(mode,'{8'h06},0,1,0,empty,status);
  if(status) return;
  payload='{sr2};
  payload[0][1]=value;
  nor_frame(mode,'{8'h31},0,1,0,payload,status); if(status) return;
  if(volatile_write && refresh_time) #(refresh_time);
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  nor_wait(mode,polls,status); if(status) return;
  nor_read_quad_status(mode,sr2,status);
  if(!status && sr2[1]!==value) status=4;
endtask

// Use the BFPT-selected nonvolatile QE procedure. A write-only SR2 needs a caller image.
task automatic nor_set_sfdp_qe(input bit [1:0] mode,input bit value,
    input int unsigned polls,output logic observed_qe,output int status,
    input logic [7:0] sr2_shadow='x);
  spi_service_types::nor_geometry device_map;
  spi_service_types::nor_qer_t layout;
  logic [7:0] payload[$],empty[$],sr1,sr2,read_op;
  int unsigned device,epoch;
  observed_qe='x; status=1;
  device=selected_device; epoch=quad_reset_epoch;
  if(rst_n!==1 || !(mode inside {0,3}) || !polls || qpi_enabled.exists(device) ||
     quad_io_next.exists(device)) return;
  device_map=get_device_geometry(device);
  if(device_map==null || !device_map.qer.supported) return;
  layout=device_map.qer;
  if(!layout.write_bytes) begin observed_qe=1; status=0; return; end
  if(!layout.qe_in_sr1 && !layout.read_sr2 && $isunknown(sr2_shadow)) return;
  nor_wait(mode,polls,status); if(status) return;
  if(layout.qe_in_sr1 || layout.write_bytes==2) begin
    payload='{0};
    nor_frame(mode,'{8'h05},1,1,0,payload,status); if(status) return;
    sr1=payload[0];
    if($isunknown(sr1)) begin status=4; return; end
  end
  if(layout.read_sr2) begin
    payload='{0};
    nor_frame(mode,'{layout.read_sr2},1,1,0,payload,status); if(status) return;
    sr2=payload[0];
    if($isunknown(sr2)) begin status=4; return; end
  end else sr2=sr2_shadow;
  if(layout.qe_in_sr1) begin
    observed_qe=|(sr1 & layout.qe_mask);
    payload='{(sr1 & ~layout.qe_mask) | (value ? layout.qe_mask : 8'h00)};
  end else begin
    if(layout.read_sr2) observed_qe=|(sr2 & layout.qe_mask);
    sr2=(sr2 & ~layout.qe_mask) | (value ? layout.qe_mask : 8'h00);
    payload='{sr2};
    if(layout.write_bytes==2) payload.push_front(sr1);
  end
  if(observed_qe===value) return;
  observed_qe='x;
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  nor_frame(mode,'{8'h06},0,1,0,empty,status); if(status) return;
  begin
    logic [7:0] wel_sample[$];
    wel_sample='{0};
    nor_frame(mode,'{8'h05},1,1,0,wel_sample,status); if(status) return;
    if(wel_sample[0][1]!==1'b1) begin status=4; return; end
  end
  nor_frame(mode,'{layout.write_op},0,1,0,payload,status); if(status) return;
  nor_wait(mode,polls,status); if(status) return;
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  read_op=layout.qe_in_sr1 ? 8'h05 : layout.read_sr2;
  payload='{0};
  if(!read_op) begin
    nor_frame(mode,'{8'h05},1,1,0,payload,status);
    if(!status && payload[0][1]!==1'b0) status=4;
    return;
  end
  nor_frame(mode,'{read_op},1,1,0,payload,status); if(status) return;
  observed_qe=|(payload[0] & layout.qe_mask);
  if($isunknown(payload[0]) || observed_qe!==value) status=4;
endtask

task automatic nor_read_identity(input bit [1:0] mode,input logic [7:0] opcode,
    output logic [63:0] identity,output int unsigned length,output int status,
    input bit device_first=0);
  spi_service_types::nor_id_layout_t shape;
  phase_t instruction,address_phase,response,plan[$];
  int unsigned device,epoch;
  bit qpi;
  identity='0; length=0; status=1;
  device=selected_device; epoch=quad_reset_epoch;
  if(rst_n!==1 || $isunknown({device,opcode}) || device>=device_count ||
     !(mode inside {0,3}) || cs_n!==1 || quad_io_next.exists(device)) return;
  qpi=qpi_enabled.exists(device);
  shape=spi_service_types::nor_id_layout(opcode,qpi);
  if(!shape.result_bytes || (device_first && shape.header_bytes!=5)) return;

  instruction='{lanes:(qpi?4:1),ddr:0,read_en:0,lsb:0,dummy_edges:0,bytes:'{opcode}};
  plan.push_back(instruction);
  if(shape.header_bytes>1) begin
    address_phase='{lanes:shape.lanes,ddr:0,read_en:0,lsb:0,dummy_edges:0,bytes:'{0,0,0}};
    if(shape.header_bytes==5) begin
      address_phase.bytes[2]=device_first?8'h01:8'h00;
      address_phase.bytes.push_back(8'hff);
    end
    plan.push_back(address_phase);
  end
  response='{lanes:shape.lanes,ddr:0,read_en:1,lsb:0,dummy_edges:shape.dummy_edges,bytes:{}};
  repeat(shape.result_bytes) response.bytes.push_back(0);
  plan.push_back(response);
  transaction(mode,plan,status);
  if(status) return;
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  response=plan[$];
  foreach(response.bytes[i]) begin
    if($isunknown(response.bytes[i])) begin status=2; identity='0; return; end
    identity=(identity<<8)|response.bytes[i];
  end
  length=shape.result_bytes;
endtask

task automatic nor_soft_reset(input bit [1:0] mode,input time recovery,output int status,
                              input time select_gap=50ns);
  int unsigned device,epoch;
  phase_t command_word,plan[$];
  bit settled;
  status=1; device=selected_device; epoch=quad_reset_epoch; settled=0;
  if(rst_n!==1 || !(mode inside {0,3}) || $isunknown({device,recovery,select_gap}) ||
     device>=device_count || quad_io_next.exists(device) || cs_n!==1) return;
  command_word.lanes=qpi_enabled.exists(device)?4:1;
  command_word.bytes='{8'h66};
  plan='{command_word};
  transaction(mode,plan,status);
  if(status) return;
  if(select_gap) #(select_gap);
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device || cs_n!==1) begin status=1; return; end
  plan[0].bytes='{8'h99};
  transaction(mode,plan,status);
  if(status) return;
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end

  qpi_enabled.delete(device); qpi_parameter.delete(device); quad_io_next.delete(device);
  sfdp_four_byte_mode.delete(device);
  if(device==0) geometry=null;
  else geometry_by_device.delete(device);
  if(!recovery) return;
  fork begin
    fork
      begin #(recovery); settled=1; end
      wait(rst_n!==1 || epoch!=quad_reset_epoch);
    join_any
    disable fork;
  end join
  if(!settled || rst_n!==1 || epoch!=quad_reset_epoch) status=1;
endtask

task automatic nor_qpi_read(input bit [1:0] mode,input byte unsigned opcode,
    input logic [23:0] address,inout logic [7:0] payload[$],output int status,
    input int unsigned setup_extra=0,hold_extra=0);
  phase_t command,data_phase,phases[$];
  int unsigned device,epoch;
  status=1; device=selected_device; epoch=quad_reset_epoch;
  if(rst_n!==1 || !(mode inside {0,3}) || !qpi_enabled.exists(device) ||
     quad_io_next.exists(device) || $isunknown(address) || !(opcode inside {8'h0b,8'h0c})) return;
  command.lanes=4; command.dummy_edges=0; command.bytes='{opcode,address[23:16],address[15:8],address[7:0]};
  data_phase.lanes=4; data_phase.read_en=1; data_phase.bytes=payload;
  data_phase.dummy_edges=spi_service_types::qpi_dummy_edges(qpi_parameter[device],0);
  phases.push_back(command); phases.push_back(data_phase);
  transaction(mode,phases,status,setup_extra,hold_extra);
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  if(!status) payload=phases[$].bytes;
endtask

task automatic nor_wait(input bit [1:0] mode,input int unsigned polls,output int status);
  logic [7:0] sample_q[$];
  sample_q.push_back(0);
  repeat(polls) begin
    nor_frame(mode,'{8'h05},1,1,0,sample_q,status);
    if(status) return;
    if(sample_q[0][0]===0) return;
    if(sample_q[0][0]!==1) begin status=4; return; end
  end
  status=3;
endtask

task automatic bank_transfer(input bit [1:0] mode,input bit four_byte,
    input byte unsigned select_op,read_bank_op,input bit bank_wren,
    input bit [39:0] start_addr,input bit [1:0] action,input bit quad,
    input int unsigned page_bytes,erase_size,polls,input byte unsigned erase_op,flag_op,
    inout logic [7:0] payload[$],output int unsigned completed,output int status);
  longint unsigned cursor,window,remaining,chunk;
  int n;
  byte unsigned bank,opcode;
  logic [7:0] header[$],data_q[$],empty[$];
  completed=0; status=1; cursor=start_addr;
  n=four_byte?4:3; window=64'd1<<(8*n);
  if(!polls || action==3 || select_op==read_bank_op) return;
  if(action==2) begin
    if(!erase_size || erase_size>window || window%erase_size ||
       cursor%erase_size || payload.size()) return;
    remaining=erase_size;
  end else begin
    if(!payload.size()) return;
    if(action==1 && (!page_bytes || page_bytes>window || window%page_bytes)) return;
    remaining=payload.size();
  end
  if(cursor+remaining>window*256) return;
  nor_wait(mode,polls,status); if(status) return;
  while(remaining) begin
    bank=cursor/window;
    if(bank_wren) begin
      nor_frame(mode,'{8'h06},0,1,0,empty,status); if(status) return;
    end
    data_q='{bank};
    nor_frame(mode,'{select_op},0,1,0,data_q,status); if(status) return;
    nor_wait(mode,polls,status); if(status) return;
    data_q[0]='x;
    nor_frame(mode,'{read_bank_op},1,1,0,data_q,status); if(status) return;
    if(data_q[0]!==bank) begin status=4; return; end
    chunk=window-cursor%window;
    if(chunk>remaining) chunk=remaining;
    if(action==1 && chunk>page_bytes-cursor%page_bytes)
      chunk=page_bytes-cursor%page_bytes;
    if(action!=0) begin
      nor_frame(mode,'{8'h06},0,1,0,empty,status); if(status) return;
      nor_frame(mode,'{8'h05},1,1,0,data_q,status); if(status) return;
      if(data_q[0][1]!==1) begin status=4; return; end
    end
    case(action)
      0:opcode=quad?8'h6b:8'h03;
      1:opcode=quad?8'h32:8'h02;
      default:opcode=erase_op;
    endcase
    header='{opcode};
    for(int i=n-1;i>=0;i--) header.push_back(cursor[8*i+:8]);
    data_q.delete();
    if(action!=2) for(int i=0;i<chunk;i++) data_q.push_back(payload[completed+i]);
    nor_frame(mode,header,action==0,quad?4:1,(quad && action==0)?16:0,data_q,status);
    if(status) return;
    if(action==0) begin
      foreach(data_q[i]) payload[completed+i]=data_q[i];
    end else begin
      nor_wait(mode,polls,status); if(status) return;
      if(flag_op) begin
        data_q='{8'h00};
        nor_frame(mode,'{flag_op},1,1,0,data_q,status); if(status) return;
        if(data_q[0][5:4]!==0) begin status=5; return; end
      end
    end
    completed+=chunk; cursor+=chunk; remaining-=chunk;
  end
endtask


// One explicit SFDP Dual/Quad read, with optional sub-byte mode clocks.
task automatic nor_sfdp_io_read(input bit [1:0] mode,input byte unsigned opcode,
    input logic [31:0] address,mode_pattern,
    inout logic [7:0] payload[$],output int unsigned status,input int unsigned address_bytes=0);
  spi_service_types::nor_geometry map;
  spi_service_types::nor_io_t timing;
  int unsigned lanes[$],widths[$],directions[$],gaps[$],offsets[$],mode_width,addr_bytes;
  bit ddrs[$],lsbs[$];
  bit [1:0] flags[$];
  logic [31:0] tx[$],rx[$];
  status=1;
  if(rst_n!==1 || !(mode inside {0,3}) || $isunknown(address) ||
     !payload.size() || 64'(address)+payload.size()>64'h100000000 ||
     qpi_enabled.exists(selected_device) || quad_io_next.exists(selected_device)) return;
  map=get_device_geometry(selected_device);
  if(map==null || !map.io_timing.exists(opcode) ||
     64'(address)+payload.size()>map.capacity) return;
  if(spi_service_types::nor_sfdp_io_opcode(opcode)) begin
    if(!(address_bytes inside {0,4})) return;
    addr_bytes=4;
  end else begin
    addr_bytes=address_bytes ? address_bytes : ((map.address_mode==2 ||
                 (sfdp_four_byte_mode.exists(selected_device) && sfdp_four_byte_mode[selected_device])) ? 4 : 3);
    if(!(addr_bytes inside {3,4}) || (map.address_mode==0 && addr_bytes!=3) ||
       (map.address_mode==2 && addr_bytes!=4) ||
       (addr_bytes==3 && 64'(address)+payload.size()>64'h1000000)) return;
  end
  timing=map.io_timing[opcode];
  mode_width=timing.lanes*timing.mode_clocks;
  for(int i=0;i<mode_width;i++) if($isunknown(mode_pattern[i])) return;

  lanes='{1,spi_service_types::nor_sfdp_address_lanes(opcode)}; widths='{8,8*addr_bytes}; directions='{0,0};
  gaps='{0,0}; ddrs='{0,0}; lsbs='{0,0}; tx='{32'(opcode),address};
  if(mode_width) begin
    lanes.push_back(timing.lanes); widths.push_back(mode_width);
    directions.push_back(0); gaps.push_back(0); ddrs.push_back(0); lsbs.push_back(0);
    tx.push_back(mode_pattern);
  end
  foreach(payload[i]) begin
    lanes.push_back(timing.lanes); widths.push_back(8);
    directions.push_back(1); gaps.push_back(i==0?2*timing.wait_clocks:0);
    ddrs.push_back(0); lsbs.push_back(0);
  end
  word_stream(mode,lanes,widths,directions,ddrs,lsbs,gaps,tx,rx,offsets,flags,status);
  foreach(rx[i]) payload[i]=rx[i][7:0];
endtask

// Select the global addressing width using the mechanisms advertised for this direction.
task automatic nor_set_sfdp_address_mode(input bit [1:0] mode,input bit four_byte,
    input int unsigned polls,output int status);
  spi_service_types::nor_geometry map;
  spi_service_types::nor_address_switch_t methods;
  bit direct_command,requires_wren,bank_register;
  int unsigned device,epoch;
  logic [7:0] payload[$],empty[$],requested_bank,opcode;
  status=1;
  device=selected_device; epoch=quad_reset_epoch;
  if(rst_n!==1 || !(mode inside {0,3}) || !polls || qpi_enabled.exists(device) ||
     quad_io_next.exists(device)) return;
  map=get_device_geometry(device);
  if(map==null) return;
  if(map.address_mode!=1) begin
    if(four_byte==(map.address_mode==2)) status=0;
    return;
  end
  methods=map.address_switch;
  direct_command=four_byte ? methods.enter_direct : methods.exit_direct;
  requires_wren=four_byte ? methods.enter_wren : methods.exit_wren;
  bank_register=four_byte ? methods.enter_bar : methods.exit_bar;
  if(!(direct_command || requires_wren || bank_register)) return;
  nor_wait(mode,polls,status); if(status) return;
  if(direct_command || requires_wren) begin
    if(!direct_command) begin
      nor_frame(mode,'{8'h06},0,1,0,empty,status); if(status) return;
      payload='{0};
      nor_frame(mode,'{8'h05},1,1,0,payload,status); if(status) return;
      if(payload[0][1]!==1'b1) begin status=4; return; end
    end
    opcode=four_byte ? 8'hb7 : 8'he9;
    if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
    sfdp_four_byte_mode.delete(device);
    nor_frame(mode,'{opcode},0,1,0,empty,status); if(status) return;
    if(!direct_command) begin
      nor_frame(mode,'{8'h04},0,1,0,empty,status); if(status) return;
    end
  end else begin
    payload='{0};
    nor_frame(mode,'{8'h16},1,1,0,payload,status); if(status) return;
    if($isunknown(payload[0])) begin status=4; return; end
    requested_bank={four_byte,payload[0][6:0]};
    if(payload[0]!==requested_bank) begin
      if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
      sfdp_four_byte_mode.delete(device);
      payload='{requested_bank};
      nor_frame(mode,'{8'h17},0,1,0,payload,status); if(status) return;
      payload='{0};
      nor_frame(mode,'{8'h16},1,1,0,payload,status); if(status) return;
      if(payload[0]!==requested_bank) begin status=4; return; end
    end
  end
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  sfdp_four_byte_mode[device]=four_byte;
endtask

// Set A[31:24] for an ordinary three-byte array command through the volatile EAR.
task automatic nor_set_sfdp_ear(input bit [1:0] mode,input logic [7:0] segment,
    input int unsigned polls,output logic [7:0] observed,output int status);
  spi_service_types::nor_geometry map;
  logic [7:0] payload[$],empty[$];
  int unsigned device,epoch;
  observed='x; status=1;
  device=selected_device; epoch=quad_reset_epoch;
  if(rst_n!==1 || !(mode inside {0,3}) || !polls || $isunknown(segment) ||
     qpi_enabled.exists(device) || quad_io_next.exists(device)) return;
  map=get_device_geometry(device);
  if(map==null || map.address_mode==2 || (64'(segment)<<24)>=map.capacity ||
     !(map.address_switch.enter_ear || (map.address_switch.exit_ear && segment==0))) return;
  if(sfdp_four_byte_mode.exists(device) && sfdp_four_byte_mode[device]) return;
  nor_wait(mode,polls,status); if(status) return;
  payload='{0};
  nor_frame(mode,'{8'hc8},1,1,0,payload,status); if(status) return;
  observed=payload[0];
  if($isunknown(observed)) begin status=4; return; end
  if(observed===segment) return;
  observed='x;
  nor_frame(mode,'{8'h06},0,1,0,empty,status); if(status) return;
  payload='{0};
  nor_frame(mode,'{8'h05},1,1,0,payload,status); if(status) return;
  if(payload[0][1]!==1'b1) begin status=4; return; end
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  payload='{segment};
  nor_frame(mode,'{8'hc5},0,1,0,payload,status);
  if(status) return;
  nor_frame(mode,'{8'h04},0,1,0,empty,status); if(status) return;
  payload='{0};
  nor_frame(mode,'{8'hc8},1,1,0,payload,status); if(status) return;
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  observed=payload[0];
  if(observed!==segment) status=4;
endtask

task automatic nor_read_sfdp_nvcr(input bit [1:0] mode,input int unsigned polls,
    output logic [15:0] observed,output int status,
    input bit adopt_reset_width=0,four_byte_value=1);
  spi_service_types::nor_geometry map;
  logic [7:0] payload[$];
  int unsigned device,epoch;
  observed='x; status=1;
  device=selected_device; epoch=quad_reset_epoch;
  if(rst_n!==1 || !(mode inside {0,3}) || !polls || qpi_enabled.exists(device) ||
     quad_io_next.exists(device)) return;
  map=get_device_geometry(device);
  if(map==null || map.address_mode!=1 || !(map.address_switch.enter_nvcr || map.address_switch.exit_nvcr)) return;
  nor_wait(mode,polls,status); if(status) return;
  payload='{0,0};
  nor_frame(mode,'{8'hb5},1,1,0,payload,status); if(status) return;
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  observed={payload[1],payload[0]};
  if($isunknown(observed)) begin status=4; return; end
  if(adopt_reset_width) sfdp_four_byte_mode[device]=(observed[0]==four_byte_value);
endtask

task automatic nor_set_sfdp_nvcr_address_mode(input bit [1:0] mode,input bit four_byte,
    input int unsigned polls,output logic [15:0] observed,output int status,
    input bit four_byte_value=1,apply_on_reset=1);
  spi_service_types::nor_geometry map;
  logic [15:0] requested;
  logic [7:0] payload[$],empty[$];
  int unsigned device,epoch;
  observed='x; status=1;
  device=selected_device; epoch=quad_reset_epoch;
  map=get_device_geometry(device);
  if(map==null || !(four_byte?map.address_switch.enter_nvcr:map.address_switch.exit_nvcr)) return;
  nor_read_sfdp_nvcr(mode,polls,observed,status); if(status) return;
  requested=observed;
  requested[0]=four_byte ? four_byte_value : !four_byte_value;
  if(observed===requested && apply_on_reset) return;
  observed='x;
  nor_frame(mode,'{8'h06},0,1,0,empty,status); if(status) return;
  payload='{0};
  nor_frame(mode,'{8'h05},1,1,0,payload,status); if(status) return;
  if(payload[0][1:0]!==2'b10) begin status=4; return; end
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  if(!apply_on_reset) sfdp_four_byte_mode.delete(device);
  payload='{requested[7:0],requested[15:8]};
  nor_frame(mode,'{8'hb1},0,1,0,payload,status); if(status) return;
  nor_read_sfdp_nvcr(mode,polls,observed,status); if(status) return;
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  if(observed!==requested) begin status=4; return; end
  if(!apply_on_reset) sfdp_four_byte_mode[device]=four_byte;
endtask

// Execute one dedicated-address read, page program or block erase.
task automatic nor_4byte_transfer(input bit [1:0] mode,input byte unsigned opcode,
    input logic [31:0] address,input int unsigned page_bytes,polls,
    input byte unsigned flag_op,inout logic [7:0] payload[$],output int status);
  logic [7:0] header[$],check_bytes[$],empty[$],quad_body[$];
  int unsigned lanes,span,dummy;
  bit reading;
  spi_service_types::nor_geometry device_map;
  status=1;
  if(rst_n!==1 || !(mode inside {0,3}) || !polls || $isunknown(address) ||
     qpi_enabled.exists(selected_device) || quad_io_next.exists(selected_device)) return;
  if(opcode inside {8'hbc,8'hec}) return;
  device_map=get_device_geometry(selected_device);
  if(device_map!=null && device_map.four_byte_ptr) begin
    if(!device_map.supports_4byte(opcode)) return;
  end else if(!spi_service_types::nor_dedicated_4byte(opcode)) return;
  if(opcode==8'h3e &&
     (device_map==null || page_bytes!=device_map.page_bytes ||
      64'(address)+payload.size()>device_map.capacity)) return;
  lanes=opcode inside {8'h34,8'h6c}?4:(opcode==8'h3c?2:1);
  dummy=opcode inside {8'h0c,8'h3c,8'h6c}?16:0;
  reading=opcode inside {8'h13,8'h0c,8'h3c,8'h6c};
  if(device_map!=null && device_map.four_byte_ptr)
    span=device_map.four_byte_sizes.exists(opcode)?device_map.four_byte_sizes[opcode]:0;
  else span=opcode==8'h21?4096:(opcode==8'hdc?65536:0);
  if(span) begin
    if(payload.size() || address%span) return;
    if(device_map!=null && device_map.four_byte_ptr && !device_map.permits(address,opcode,1)) return;
  end else if(reading) begin
    if(!payload.size() || 64'(address)+payload.size()>64'h100000000) return;
  end else begin
    if(!page_bytes || !payload.size() || payload.size()>page_bytes-address%page_bytes ||
       64'(address)+payload.size()>64'h100000000) return;
    foreach(payload[i]) if($isunknown(payload[i])) return;
  end
  nor_wait(mode,polls,status); if(status) return;
  if(reading && device_map!=null && device_map.io_timing.exists(opcode)) begin
    nor_sfdp_io_read(mode,opcode,address,32'hffffffff,payload,status);
    return;
  end
  if(!reading) begin
    nor_frame(mode,'{8'h06},0,1,0,empty,status); if(status) return;
    check_bytes='{8'h00};
    nor_frame(mode,'{8'h05},1,1,0,check_bytes,status); if(status) return;
    if(check_bytes[0][1:0]!==2'b10) begin status=4; return; end
  end
  if(opcode==8'h3e) begin
    quad_body='{address[31:24],address[23:16],address[15:8],address[7:0]};
    foreach(payload[i]) quad_body.push_back(payload[i]);
    nor_frame(mode,'{opcode},0,4,0,quad_body,status);
  end else begin
    header='{opcode,address[31:24],address[23:16],address[15:8],address[7:0]};
    nor_frame(mode,header,reading,lanes,dummy,payload,status);
  end
  if(status || reading) return;
  nor_wait(mode,polls,status); if(status) return;
  if(flag_op) begin
    check_bytes='{8'h00};
    nor_frame(mode,'{flag_op},1,1,0,check_bytes,status);
    if(status) return;
    if(check_bytes[0][5:4]!==0) begin status=5; return; end
  end
  check_bytes='{8'h00};
  nor_frame(mode,'{8'h05},1,1,0,check_bytes,status);
  if(!status && check_bytes[0][1:0]!==0) status=4;
endtask

// Launch on the currently selected bank without consuming the busy interval.
task automatic nor_launch(input bit [1:0] mode,input bit four_byte,
    input bit [31:0] address,input bit erase_en,quad,input int unsigned unit_bytes,
    input byte unsigned erase_op,input logic [7:0] payload[$],
    input int unsigned polls,output int status);
  logic [7:0] empty[$],sample_q[$],header[$];
  spi_service_types::nor_geometry device_map;
  int n;
  status=1; n=four_byte?4:3;
  if(!polls || !unit_bytes || (!four_byte && address[31:24]) ||
     ((64'd1<<(8*n))%unit_bytes)) return;
  if(qpi_enabled.exists(selected_device)) begin
    if(four_byte || !(mode inside {0,3}) || (quad && !erase_en)) return;
    if(erase_en) begin
      if(erase_op!=8'h20 && unit_bytes!=spi_service_types::nor_qpi_block_bytes(erase_op)) return;
      device_map=get_device_geometry(selected_device);
      if(device_map!=null && (!device_map.sizes.exists(erase_op) || device_map.sizes[erase_op]!=unit_bytes ||
                              !device_map.permits(address,erase_op))) return;
    end
  end
  if(erase_en) begin
    if(payload.size() || address%unit_bytes) return;
  end else begin
    if(!payload.size() || payload.size()>unit_bytes-address%unit_bytes) return;
    foreach(payload[i]) if($isunknown(payload[i])) return;
  end
  nor_wait(mode,polls,status); if(status) return;
  nor_frame(mode,'{8'h06},0,1,0,empty,status); if(status) return;
  sample_q='{8'h00};
  nor_frame(mode,'{8'h05},1,1,0,sample_q,status); if(status) return;
  if(sample_q[0][1:0]!==2'b10) begin status=4; return; end
  header.push_back(erase_en?erase_op:(quad?8'h32:8'h02));
  for(int i=n-1;i>=0;i--) header.push_back(address[8*i+:8]);
  nor_frame(mode,header,0,quad?4:1,0,payload,status);
endtask

// Action 0 samples status, 1 suspends, 2 resumes, 3 resumes and waits.
task automatic nor_control(input bit [1:0] mode,action,
    input byte unsigned pause_op,resume_op,flag_op,input int unsigned polls,
    output logic [7:0] flags,output int status);
  logic [7:0] empty[$],sample_q[$];
  status=1; flags='x;
  if(!polls || pause_op==resume_op || pause_op==flag_op || resume_op==flag_op) return;
  if(action!=0) begin
    nor_frame(mode,'{(action==1?pause_op:resume_op)},0,1,0,empty,status);
    if(status) return;
  end
  sample_q='{8'h00};
  repeat(polls) begin
    nor_frame(mode,'{flag_op},1,1,0,sample_q,status);
    if(status) return;
    flags=sample_q[0];
    if($isunknown(flags)) begin status=4; return; end
    if(flags[5:4]!=0) begin status=5; return; end
    if(flags[6] && flags[2]) begin status=4; return; end
    case(action)
      0:return;
      1:if(flags[7] && (flags[6]^flags[2])) return;
      2:if(!flags[6] && !flags[2]) return;
      3:if(flags[7] && !flags[6] && !flags[2]) return;
    endcase
  end
  status=3;
endtask


// Winbond 75h/7Ah use SR2.SUS and SR1.BUSY in either instruction mode.
task automatic nor_winbond_suspend(input bit [1:0] mode,action,input int unsigned polls,
    output logic [7:0] sr2,output int status,input time resume_guard=200ns);
  logic [7:0] sr1[$],empty[$];
  int unsigned device,epoch;
  sr2='x; status=1;
  device=selected_device; epoch=quad_reset_epoch;
  if(rst_n!==1 || !(mode inside {0,3}) || !polls || $isunknown({polls,resume_guard}) ||
     cs_n!==1 || device>=device_count || quad_io_next.exists(device)) return;
  if(action inside {2,3}) begin
    nor_read_quad_status(mode,sr2,status);
    if(status) return;
    if(!sr2[7]) begin status=6; return; end
    // SUS can be set before the suspend latency clears BUSY.
    nor_wait(mode,polls,status);
    if(status) return;
  end
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  if(action!=0) begin
    nor_frame(mode,'{(action==1?8'h75:8'h7a)},0,1,0,empty,status);
    if(status) return;
    if(action==3 && resume_guard) #(resume_guard);
  end
  sr1='{8'h00};
  repeat(polls) begin
    if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
    nor_read_quad_status(mode,sr2,status);
    if(status) return;
    if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
    if(action==0 || (action==2 && !sr2[7])) return;
    if((action==1 && sr2[7]) || (action==3 && !sr2[7])) begin
      nor_frame(mode,'{8'h05},1,1,0,sr1,status);
      if(status) return;
      if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
      if($isunknown(sr1[0])) begin status=4; return; end
      if(!sr1[0][0]) return;
    end
  end
  status=3;
endtask

// Retire only the requested foreground levels, checking each restored parent.
task automatic nor_resume_levels(input bit [1:0] mode,input byte unsigned resume_op,depth_op,flag_op,
    input int unsigned levels,polls,output int unsigned completed,remaining_depth,
    output logic [7:0] flags,output int status);
  logic [7:0] depth_bytes[$],flag_bytes[$],empty[$],initial_count;
  int unsigned initial_depth;
  completed=0; remaining_depth=0; flags='x; status=1;
  if($isunknown({levels,polls}) || !levels || levels>255 || !polls ||
     !resume_op || !depth_op || !flag_op ||
     resume_op==depth_op || resume_op==flag_op || depth_op==flag_op ||
     resume_op==8'h05 || depth_op==8'h05 || flag_op==8'h05) return;
  depth_bytes='{0,0}; flag_bytes='{0};
  for(int step=0;step<=levels;step++) begin
    nor_frame(mode,'{depth_op},1,1,0,depth_bytes,status); if(status) return;
    nor_frame(mode,'{flag_op},1,1,0,flag_bytes,status); if(status) return;
    flags=flag_bytes[0];
    if($isunknown({flags,depth_bytes[0],depth_bytes[1]})) begin status=4; return; end
    if(flags[5:4]!=0) begin status=5; return; end
    if(!flags[7] || (depth_bytes[0]!=0 ? !(flags[6]^flags[2]) : (flags[6] || flags[2]))) begin
      status=6; return;
    end
    if(step==0) begin
      initial_depth=depth_bytes[0]; initial_count=depth_bytes[1];
      remaining_depth=initial_depth;
      if(levels>initial_depth) begin status=6; return; end
    end else if(depth_bytes[0]!=initial_depth-step || depth_bytes[1]!=initial_count) begin
      status=6; return;
    end
    remaining_depth=depth_bytes[0]; completed=step;
    if(step==levels) return;
    nor_frame(mode,'{resume_op},0,1,0,empty,status); if(status) return;
    nor_wait(mode,polls,status); if(status) return;
  end
endtask

// Depth is a profile-specific register. Never resume a parent implicitly.
task automatic nor_nested(input bit [1:0] mode,input bit four_byte,
    input bit [31:0] address,input bit erase_en,quad,input int unsigned unit_bytes,
    input byte unsigned erase_op,depth_op,flag_op,input logic [7:0] payload[$],
    input int unsigned polls,output int unsigned parent_depth,
    output logic [7:0] flags,output int status);
  logic [7:0] response[$];
  logic [7:0] parent_flags,expected_count;
  parent_depth=0; flags='x; status=1;
  if(!polls || !depth_op || !flag_op || depth_op==flag_op) return;
  response='{8'h00,8'h00};
  nor_frame(mode,'{depth_op},1,1,0,response,status); if(status) return;
  if($isunknown(response[0]) || response[0] inside {0,255}) begin status=6; return; end
  parent_depth=response[0];
  if($isunknown(response[1])) begin status=6; return; end
  expected_count=response[1]+8'd1;
  void'(response.pop_back());
  nor_frame(mode,'{flag_op},1,1,0,response,status); if(status) return;
  flags=response[0]; parent_flags=flags;
  if($isunknown(flags) || !flags[7] || !(flags[6]^flags[2])) begin status=6; return; end
  if(flags[5:4]!=0) begin status=5; return; end
  nor_launch(mode,four_byte,address,erase_en,quad,unit_bytes,erase_op,payload,polls,status);
  if(status) return;
  nor_wait(mode,polls,status); if(status) return;
  nor_frame(mode,'{flag_op},1,1,0,response,status); if(status) return;
  flags=response[0];
  if($isunknown(flags)) begin status=4; return; end
  if(flags[5:4]!=0) begin status=5; return; end
  if(!flags[7] || {flags[6],flags[2]}!=={parent_flags[6],parent_flags[2]}) begin
    status=6; return;
  end
  response.push_back(0);
  nor_frame(mode,'{depth_op},1,1,0,response,status); if(status) return;
  if(response[0]!==parent_depth[7:0] || response[1]!==expected_count) status=6;
endtask

// Keep the legacy geometry handle for the default chip select.
spi_service_types::nor_geometry geometry;
spi_service_types::nor_geometry geometry_by_device[int unsigned];
always @(negedge rst_n) begin
  geometry=null;
  geometry_by_device.delete();
end

function automatic spi_service_types::nor_geometry get_device_geometry(input int unsigned index);
  if($isunknown({index,device_count}) || index>=device_count) return null;
  if(index==0) return geometry;
  return geometry_by_device.exists(index)?geometry_by_device[index]:null;
endfunction

task automatic fetch_sfdp(input bit [1:0] mode,input spi_service_types::nor_geometry candidate,
    input int unsigned offset,count,output int status);
  logic [7:0] header[$],data_q[$];
  header='{8'h5a,offset[23:16],offset[15:8],offset[7:0]};
  repeat(count) data_q.push_back(0);
  nor_frame(mode,header,1,1,16,data_q,status);
  if(status) return;
  foreach(data_q[i]) begin
    if($isunknown(data_q[i])) begin status=4; return; end
    candidate.image[offset+i]=data_q[i];
  end
endtask

task automatic fetch_sfdp_tables(input bit [1:0] mode,
    input spi_service_types::nor_geometry candidate,output int status);
  fetch_sfdp(mode,candidate,0,8,status); if(status) return;
  if(candidate.word_at(0)!=32'h50444653) begin status=1; return; end
  fetch_sfdp(mode,candidate,8,8*(int'(candidate.image[6])+1),status); if(status) return;
  if(!candidate.locate()) begin status=1; return; end
  fetch_sfdp(mode,candidate,candidate.basic,4*candidate.words,status); if(status) return;
  if(candidate.map_ptr) begin
    fetch_sfdp(mode,candidate,candidate.map_ptr,4*candidate.map_words,status);
    if(status) return;
  end
  if(candidate.four_byte_ptr)
    fetch_sfdp(mode,candidate,candidate.four_byte_ptr,4*candidate.four_byte_words,status);
endtask

task automatic resolve_sfdp(input bit [1:0] mode,input bit automatic_reads,four_byte,
    input int unsigned variable_dummy,input byte unsigned permitted[$],
    inout byte unsigned samples[$],output longint unsigned capacity,
    output int unsigned page_bytes,output byte unsigned map_id,
    output longint unsigned limits[$],output bit [3:0] type_masks[$],output int status);
  spi_service_types::nor_geometry candidate=new();
  int unsigned device;
  device=selected_device;
  capacity=0; page_bytes=0; map_id=0;
  if($isunknown({device,device_count}) || device>=device_count) begin
    limits.delete(); type_masks.delete(); status=1; return;
  end
  if(device==0) geometry=null;
  else geometry_by_device.delete(device);
  limits.delete(); type_masks.delete();
  fetch_sfdp_tables(mode,candidate,status); if(status) return;
  if(automatic_reads && candidate.map_ptr) begin
    int pos,limit;
    bit allowed[byte unsigned];
    foreach(permitted[i]) allowed[permitted[i]]=1;
    pos=candidate.map_ptr; limit=pos+4*candidate.map_words;
    while(pos<limit) begin
      bit [31:0] cmd,addr;
      int unsigned n,dummy;
      logic [7:0] header[$],value[$];
      cmd=candidate.word_at(pos);
      if(cmd[1]) break;
      status=1;
      if(!allowed.exists(cmd[15:8]) || pos+8>limit || !cmd[31:24] || samples.size()>=8) return;
      addr=candidate.word_at(pos+4);
      case(cmd[23:22])
        0:n=0;
        1:n=3;
        2:n=4;
        default:n=four_byte?4:3;
      endcase
      dummy=cmd[19:16]==15?variable_dummy:cmd[19:16];
      if(dummy>255 || (n==3 && addr[31:24])) return;
      header.push_back(cmd[15:8]);
      for(int j=int'(n)-1;j>=0;j--) header.push_back(addr[8*j+:8]);
      value.push_back(0);
      nor_frame(mode,header,1,1,2*dummy,value,status);
      if(status) return;
      if($isunknown(value[0])) begin status=4; return; end
      samples.push_back(value[0]); pos+=8;
    end
  end
  if(!candidate.decode(samples)) begin status=1; return; end
  if(device==0) geometry=candidate;
  else geometry_by_device[device]=candidate;
  capacity=candidate.capacity;
  page_bytes=candidate.page_bytes; map_id=candidate.map_id;
  foreach(candidate.regions[i]) begin
    limits.push_back(candidate.regions[i].limit);
    type_masks.push_back(candidate.regions[i].types);
  end
endtask

task automatic discover_sfdp(input bit [1:0] mode,input byte unsigned samples[$],
    output longint unsigned capacity,output int unsigned page_bytes,
    output byte unsigned map_id,output longint unsigned limits[$],
    output bit [3:0] type_masks[$],output int status);
  byte unsigned permitted[$];
  resolve_sfdp(mode,0,0,0,permitted,samples,capacity,page_bytes,map_id,limits,type_masks,status);
endtask

task automatic detect_sfdp(input bit [1:0] mode,input bit four_byte,
    input int unsigned variable_dummy,input byte unsigned permitted[$],
    output byte unsigned samples[$],output longint unsigned capacity,
    output int unsigned page_bytes,output byte unsigned map_id,
    output longint unsigned limits[$],output bit [3:0] type_masks[$],output int status);
  samples.delete();
  resolve_sfdp(mode,1,four_byte,variable_dummy,permitted,samples,capacity,page_bytes,
               map_id,limits,type_masks,status);
endtask

// Greedy aligned powers of two. Every candidate is checked over all
// intersecting regions. No command runs until the entire plan fits.
function automatic bit plan_erase(input bit [39:0] start_addr,input longint unsigned length,
    input bit four_byte,banked,input int unsigned max_commands,
    output byte unsigned opcodes[$],output int unsigned spans[$],input bit dedicated=0);
  longint unsigned cursor,window,remaining;
  byte unsigned ops[$];
  int unsigned units[$],candidates[byte unsigned];
  spi_service_types::nor_geometry device_map;
  bit qpi;
  device_map=get_device_geometry(selected_device);
  qpi=qpi_enabled.exists(selected_device);
  opcodes.delete(); spans.delete();
  if(device_map==null || !length || !max_commands) return 0;
  if(qpi && (four_byte || banked || dedicated)) return 0;
  if(dedicated) begin
    if(banked || !device_map.four_byte_ptr) return 0;
    candidates=device_map.four_byte_sizes;
  end else begin
    if((four_byte && device_map.address_mode==0) || (!four_byte && device_map.address_mode==2)) return 0;
    candidates=device_map.sizes;
  end
  window=four_byte || dedicated?64'h100000000:64'h1000000;
  cursor=start_addr; remaining=length;
  if(cursor>=device_map.capacity || length>device_map.capacity-cursor ||
     cursor+length>window*(banked?256:1)) return 0;
  while(remaining) begin
    int unsigned best;
    byte unsigned chosen;
    best=0;
    if(ops.size()>=max_commands) return 0;
    foreach(candidates[op]) begin
      int unsigned size_bytes;
      size_bytes=candidates[op];
      if(qpi && op!=8'h20 && size_bytes!=spi_service_types::nor_qpi_block_bytes(op)) continue;
      if(size_bytes>best && size_bytes<=remaining && size_bytes<=window-cursor%window &&
         device_map.permits(cursor,op,dedicated)) begin
        best=size_bytes; chosen=op;
      end
    end
    if(!best) return 0;
    ops.push_back(chosen); units.push_back(best);
    cursor+=best; remaining-=best;
  end
  opcodes=ops; spans=units; return 1;
endfunction

task automatic erase_range(input bit [1:0] mode,input bit four_byte,banked,
    input byte unsigned select_op,read_bank_op,input bit bank_wren,
    input bit [39:0] start_addr,input longint unsigned length,
    input int unsigned max_commands,polls,input byte unsigned flag_op,input bit execute_plan,
    output byte unsigned opcodes[$],output int unsigned spans[$],
    output longint unsigned completed,output int status,input bit dedicated=0);
  logic [7:0] empty[$],flags[$];
  int unsigned done;
  longint unsigned cursor;
  completed=0; cursor=start_addr; status=1;
  if(!plan_erase(start_addr,length,four_byte,banked,max_commands,opcodes,spans,dedicated)) return;
  if(!execute_plan) begin status=0; return; end
  if(!polls || (banked && select_op==read_bank_op)) return;
  if(qpi_enabled.exists(selected_device) && (!(mode inside {0,3}) || flag_op ||
                                           quad_io_next.exists(selected_device))) return;
  if(dedicated && (!(mode inside {0,3}) || qpi_enabled.exists(selected_device) ||
      quad_io_next.exists(selected_device))) return;
  foreach(opcodes[i]) begin
    if((banked && opcodes[i] inside {select_op,read_bank_op}) ||
       opcodes[i] inside {flag_op,8'h04,8'h05,8'h06,8'h60,8'hc7,8'h5a}) return;
  end
  foreach(opcodes[i]) begin
    if(banked) begin
      bank_transfer(mode,four_byte,select_op,read_bank_op,bank_wren,
                    cursor[39:0],2,0,0,spans[i],polls,opcodes[i],flag_op,empty,done,status);
      if(status) return;
    end else begin
      nor_launch(mode,four_byte || dedicated,cursor[31:0],1,0,spans[i],opcodes[i],empty,polls,status);
      if(status) return;
      nor_wait(mode,polls,status); if(status) return;
      if(flag_op) begin
        flags='{8'h00};
        nor_frame(mode,'{flag_op},1,1,0,flags,status); if(status) return;
        if(flags[0][5:4]!==0) begin status=5; return; end
      end
    end
    // An ignored opcode can leave WEL set even when the device is idle.
    flags='{8'h00};
    nor_frame(mode,'{8'h05},1,1,0,flags,status); if(status) return;
    if(flags[0][1:0]!==0) begin status=4; return; end
    cursor+=spans[i]; completed+=spans[i];
  end
endtask


task automatic nor_winbond_block_lock(input bit [1:0] mode,input logic [7:0] opcode,
    input logic [23:0] address,input int unsigned polls,output logic locked,output int status);
  logic [7:0] header[$],sample_q[$],empty[$];
  int unsigned device,epoch;
  locked='x; status=1;
  device=selected_device; epoch=quad_reset_epoch;
  if(rst_n!==1 || !(mode inside {0,3}) || cs_n!==1 || quad_io_next.exists(device) ||
     device>=device_count || !polls || $isunknown({opcode,address,polls}) ||
     !spi_service_types::nor_block_lock_opcode(opcode)) return;
  nor_wait(mode,polls,status); if(status) return;
  sample_q='{8'h00};
  nor_frame(mode,'{8'h15},1,1,0,sample_q,status); if(status) return;
  if(sample_q[0][2]!==1'b1) begin status=4; return; end
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  if(opcode!=8'h3d) begin
    nor_frame(mode,'{8'h06},0,1,0,empty,status); if(status) return;
    nor_frame(mode,'{8'h05},1,1,0,sample_q,status); if(status) return;
    if(sample_q[0][1:0]!==2'b10) begin status=4; return; end
    if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
    header='{opcode};
    if(opcode inside {8'h36,8'h39}) begin
      header.push_back(address[23:16]); header.push_back(address[15:8]); header.push_back(address[7:0]);
    end
    nor_frame(mode,header,0,1,0,empty,status); if(status) return;
    nor_wait(mode,polls,status); if(status) return;
  end
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  header='{8'h3d,address[23:16],address[15:8],address[7:0]};
  nor_frame(mode,header,1,1,0,sample_q,status); if(status) return;
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin status=1; return; end
  locked=sample_q[0][0];
  if($isunknown(locked) || (opcode!=8'h3d && locked!==(opcode inside {8'h36,8'h7e}))) status=4;
endtask

// Read or update an independent one-byte protection register over SDR.
task automatic nor_protection(input bit [1:0] mode,input byte unsigned read_op,write_op,
    input byte unsigned mask,value,input int unsigned polls,
    output logic [7:0] prior_value,observed,output int status);
  logic [7:0] payload[$],empty[$],desired;
  prior_value='x; observed='x; status=1;
  if(!polls || read_op==write_op) return;
  nor_wait(mode,polls,status); if(status) return;
  payload.push_back(0);
  nor_frame(mode,'{read_op},1,1,0,payload,status); if(status) return;
  prior_value=payload[0]; observed=prior_value;
  if($isunknown(prior_value)) begin status=4; return; end
  if(!mask) return;
  desired=(prior_value & ~mask)|(value & mask);
  if(desired==prior_value) return;
  nor_frame(mode,'{8'h06},0,1,0,empty,status); if(status) return;
  payload[0]=desired;
  nor_frame(mode,'{write_op},0,1,0,payload,status); if(status) return;
  nor_wait(mode,polls,status); if(status) return;
  nor_frame(mode,'{read_op},1,1,0,payload,status); if(status) return;
  observed=payload[0];
  if(observed!==desired) status=4;
endtask


// The controller receives its own protection profile. Never inspect peer state.
task automatic read_erase_guard(input bit [1:0] mode,input int unsigned polls,
    input byte unsigned guard_op,guard_mask,guard_code,
    output logic [7:0] observed,output int status);
  logic [7:0] data_q[$];
  observed='x;
  nor_wait(mode,polls,status);
  if(status) return;
  data_q.push_back(0);
  nor_frame(mode,'{guard_op},1,1,0,data_q,status);
  if(status) return;
  observed=data_q[0];
  if($isunknown(observed) || (observed & guard_mask)!=guard_code) status=7;
endtask

// Absolute, half-open lock intervals may overlap and need not be sorted.
// Zero guard_mask selects an exclusively static lock list.
task automatic guarded_erase(input bit [1:0] mode,input bit four_byte,banked,
    input byte unsigned select_op,read_bank_op,input bit bank_wren,
    input bit [39:0] start_addr,input longint unsigned length,
    input int unsigned max_commands,polls,input byte unsigned flag_op,
    input longint unsigned lock_first[$],lock_limit[$],
    input byte unsigned guard_op,guard_mask,guard_code,
    input longint unsigned first,limit,input bit complement,skip_locked,execute_plan,
    output logic [7:0] observed,output bit [39:0] addresses[$],
    output byte unsigned opcodes[$],output int unsigned spans[$],
    output longint unsigned skipped,completed,output int status);
  longint unsigned low_q[$],high_q[$],cursor,finish,window,omit;
  bit [39:0] places[$];
  byte unsigned ops[$],part_ops[$];
  int unsigned units[$],part_units[$];
  spi_service_types::nor_geometry device_map;
  device_map=get_device_geometry(selected_device);
  observed='x; status=1; skipped=0; completed=0;
  addresses.delete(); opcodes.delete(); spans.delete();
  if(device_map==null || !length || !max_commands || lock_first.size()!=lock_limit.size()) return;
  if(qpi_enabled.exists(selected_device) && (four_byte || banked ||
     (execute_plan && (flag_op || !(mode inside {0,3}) || quad_io_next.exists(selected_device))))) return;
  if((four_byte && device_map.address_mode==0) || (!four_byte && device_map.address_mode==2)) return;
  cursor=start_addr; window=four_byte?64'h100000000:64'h1000000;
  if(cursor>=device_map.capacity || length>device_map.capacity-cursor ||
     cursor+length>window*(banked?256:1)) return;
  if((execute_plan || guard_mask) && !polls) return;
  if(banked && (select_op==read_bank_op || select_op inside {0,8'h04,8'h05,8'h06,8'h60,8'hc7,8'h5a} ||
     read_bank_op inside {0,8'h04,8'h05,8'h06,8'h60,8'hc7,8'h5a} ||
     flag_op inside {select_op,read_bank_op})) return;
  if(flag_op inside {8'h04,8'h05,8'h06,8'h60,8'hc7,8'h5a}) return;
  low_q=lock_first; high_q=lock_limit;
  foreach(low_q[i]) if(low_q[i]>=high_q[i] || high_q[i]>device_map.capacity) return;
  if(guard_mask) begin
    if((guard_code & ~guard_mask) || first>limit || limit>device_map.capacity ||
       guard_op inside {0,8'h04,8'h05,8'h06,8'h60,8'hc7,8'h5a,flag_op} ||
       (banked && guard_op inside {select_op,read_bank_op})) return;
    if(complement) begin
      if(first) begin low_q.push_back(0); high_q.push_back(first); end
      if(limit<device_map.capacity) begin low_q.push_back(limit); high_q.push_back(device_map.capacity); end
    end else if(first<limit) begin low_q.push_back(first); high_q.push_back(limit); end
  end else if(guard_code || first || limit || complement) return;
  foreach(device_map.sizes[op]) begin
    if((guard_mask && op==guard_op) || (flag_op && op==flag_op) ||
       (banked && op inside {select_op,read_bank_op})) return;
  end
  finish=cursor+length; omit=0;
  if(!skip_locked) foreach(low_q[i]) begin
    if(cursor<high_q[i] && low_q[i]<finish) begin status=6; return; end
  end
  while(cursor<finish) begin
    longint unsigned stop_at,blocked_to;
    stop_at=finish; blocked_to=cursor;
    foreach(low_q[i]) begin
      if(low_q[i]<=cursor && high_q[i]>blocked_to) blocked_to=high_q[i];
      if(low_q[i]>cursor && low_q[i]<stop_at) stop_at=low_q[i];
    end
    if(blocked_to>cursor) begin
      if(blocked_to>finish) blocked_to=finish;
      omit+=blocked_to-cursor; cursor=blocked_to;
      continue;
    end
    if(ops.size()>=max_commands ||
       !plan_erase(cursor[39:0],stop_at-cursor,four_byte,banked,max_commands-ops.size(),
                   part_ops,part_units)) return;
    foreach(part_ops[j]) begin
      if(part_ops[j] inside {0,8'h04,8'h05,8'h06,8'h60,8'hc7,8'h5a}) return;
      places.push_back(cursor[39:0]); ops.push_back(part_ops[j]); units.push_back(part_units[j]);
      cursor+=part_units[j];
    end
  end
  if(guard_mask) begin
    read_erase_guard(mode,polls,guard_op,guard_mask,guard_code,observed,status);
    if(status) return;
  end
  addresses=places; opcodes=ops; spans=units; skipped=omit; status=0;
  if(!execute_plan) return;
  foreach(ops[i]) begin
    longint unsigned done;
    if(i && guard_mask) begin
      read_erase_guard(mode,polls,guard_op,guard_mask,guard_code,observed,status);
      if(status) return;
    end
    erase_range(mode,four_byte,banked,select_op,read_bank_op,bank_wren,
                places[i],units[i],1,polls,flag_op,1,part_ops,part_units,done,status);
    if(status) return;
    completed+=done;
  end
endtask

// Action 0 enters deep power-down, 1 releases, 2 releases with ID.
task automatic nor_power(input bit [1:0] mode,action,
    input byte unsigned enter_cmd,exit_cmd,input int unsigned dummy_bytes,settle_ns,
    output logic [7:0] signature,output int status);
  logic [7:0] header[$],payload[$];
  phase_t command,read_id,plan[$];
  int unsigned device,epoch;
  status=1; signature='x;
  device=selected_device; epoch=quad_reset_epoch;
  if(action==3 || enter_cmd==exit_cmd || dummy_bytes>255 || rst_n!==1 ||
     quad_io_next.exists(device)) return;
  header.push_back(action==0?enter_cmd:exit_cmd);
  if(action==2) begin
    repeat(dummy_bytes) header.push_back(0);
    payload.push_back(0);
  end
  if(qpi_enabled.exists(device)) begin
    if(!(mode inside {0,3})) return;
    command.lanes=4; command.bytes=header;
    plan.push_back(command);
    if(action==2) begin
      read_id.lanes=4; read_id.read_en=1; read_id.bytes=payload;
      plan.push_back(read_id);
    end
    transaction(mode,plan,status);
    if(!status && action==2) payload=plan[1].bytes;
  end else nor_frame(mode,header,action==2,1,0,payload,status);
  if(status) return;
  if(action==2) begin
    signature=payload[0];
    if($isunknown(signature)) status=4;
  end
  if(settle_ns) #(settle_ns*1ns);
  if(rst_n!==1 || epoch!=quad_reset_epoch || device!=selected_device) begin
    signature='x; status=1;
  end
endtask

// One CS interval, variable word lengths. Direction 2 uses separate MOSI/MISO.
task automatic word_stream(input bit [1:0] mode,
    input int unsigned lanes[$],widths[$],directions[$],input bit ddrs[$],lsbs[$],
    input int unsigned gaps[$],input logic [31:0] tx[$],
    output logic [31:0] rx[$],output int unsigned offsets[$],
    output bit [1:0] flags[$],output int unsigned status,
    input int unsigned setup_extra=0,hold_extra=0);
  longint unsigned sends,reads;
  int unsigned count,cursor;
  rx.delete(); offsets.delete(); flags.delete(); status=1;
  count=widths.size(); sends=0; reads=0;
  if($isunknown({setup_extra,hold_extra}) || !count || count>=32'h7fffffff ||
     lanes.size()!=count || directions.size()!=count ||
     ddrs.size()!=count || lsbs.size()!=count || gaps.size()!=count) return;
  foreach(widths[i]) begin
    if($isunknown({lanes[i],widths[i],directions[i],gaps[i]})) return;
    if(!widths[i]) begin
      if(i+1!=count || lanes[i]!=1 || directions[i]!=0 || !gaps[i]) return;
      continue;
    end
    if(!(lanes[i] inside {1,2,4,8}) || widths[i]>32'h7fffffff ||
       directions[i]>3 || (directions[i]>=2 && lanes[i]!=1)) return;
    if(widths[i]%lanes[i]) return;
    if(directions[i] inside {0,2}) sends+=(widths[i]+31)/32;
    if(directions[i]!=0) reads+=(widths[i]+31)/32;
  end
  if(sends!=tx.size() || reads>32'h7fffffff) return;
  cursor=0; offsets.push_back(0); status=0;
  sclk=mode[1]; dq_oe=0; tick(); cs_n=0;
  repeat(setup_extra) tick();
  foreach(widths[i]) begin
    int unsigned n,base,chunks;
    bit drive,sample;
    bit [1:0] fault;
    n=lanes[i]; base=rx.size(); chunks=(widths[i]+31)/32;
    drive=directions[i] inside {0,2}; sample=directions[i]!=0;
    if(sample) repeat(chunks) rx.push_back(0);
    fault=0;
    if(gaps[i] || !drive) dq_oe=0;
    repeat(gaps[i]) begin tick(); sclk=!sclk; end
    for(int unsigned j=0;j<widths[i];j+=n) begin
      int unsigned idx;
      idx=lsbs[i]?j:widths[i]-n-j;
      if(!ddrs[i] && mode[0]) begin tick(); sclk=!sclk; end
      if(drive) begin
        dq_out=tx[cursor+idx/32]>>(idx%32);
        dq_oe=(1<<n)-1;
      end
      tick();
      if(sample) for(int l=0;l<n;l++) begin
        logic v;
        v=dq_in[(n==1 && directions[i]!=3)?1:l];
        rx[base+(idx+l)/32][(idx+l)%32]=v;
        if(v===1'bx) fault[0]=1;
        if(v===1'bz) fault[1]=1;
      end
      sclk=!sclk; sample_edge();
      if(!ddrs[i] && !mode[0]) begin tick(); sclk=!sclk; end
    end
    if(drive) cursor+=chunks;
    offsets.push_back(rx.size()); flags.push_back(fault);
    if(fault) status=3;
  end
  repeat(hold_extra) tick();
  tick(); cs_n=1; dq_oe=0; tick(); sclk=mode[1];
endtask

task automatic selection_train(inout spi_service_types::transfer_t train[$],
    output int unsigned codes[$],output int unsigned completed,status,
    input int unsigned devices[$]={},setup_extra[$]={},hold_extra[$]={});
  int unsigned prior_device;
  status=1; completed=0; codes.delete();
  if(!train.size() || (devices.size() && devices.size()!=train.size())) return;
  if((setup_extra.size() && setup_extra.size()!=train.size()) ||
     (hold_extra.size() && hold_extra.size()!=train.size())) return;
  foreach(setup_extra[i]) if($isunknown(setup_extra[i])) return;
  foreach(hold_extra[i]) if($isunknown(hold_extra[i])) return;
  if(devices.size() && cs_n!==1) return;
  if(devices.size() && $isunknown(device_count)) return;
  foreach(devices[i]) if($isunknown(devices[i]) || devices[i]>=device_count) return;
  prior_device=selected_device;
  foreach(train[i]) begin
    longint unsigned count;
    if(train[i].words.size()) begin
      if(train[i].phases.size() || !spi_service_types::valid_words(train[i].words,0)) return;
      count=0;
      foreach(train[i].words[j]) if(train[i].words[j].direction inside {0,2})
        count+=(train[i].words[j].width+31)/32;
      if(count!=train[i].tx.size()) return;
    end else begin
      if(!train[i].phases.size() || train[i].tx.size()) return;
      foreach(train[i].phases[j]) if(!(train[i].phases[j].lanes inside {1,2,4,8})) return;
    end
  end
  status=0;
  foreach(train[i]) begin
    int rc;
    int unsigned setup_ticks,hold_ticks;
    setup_ticks=setup_extra.size()?setup_extra[i]:0;
    hold_ticks=hold_extra.size()?hold_extra[i]:0;
    train[i].rx.delete(); train[i].flags.delete(); train[i].offsets.delete();
    if(devices.size()) selected_device=devices[i];
    dq_oe=0; sclk=train[i].clock_mode[1];
    repeat(train[i].idle_ticks) tick();
    if(train[i].words.size()) begin
      int unsigned lanes[$],widths[$],directions[$],gaps[$];
      bit ddrs[$],lsbs[$];
      foreach(train[i].words[j]) begin
        lanes.push_back(train[i].words[j].lanes);
        widths.push_back(train[i].words[j].width);
        directions.push_back(train[i].words[j].direction);
        gaps.push_back(train[i].words[j].gap);
        ddrs.push_back(train[i].words[j].ddr);
        lsbs.push_back(train[i].words[j].lsb);
      end
      word_stream(train[i].clock_mode,lanes,widths,directions,ddrs,lsbs,gaps,
                  train[i].tx,train[i].rx,train[i].offsets,train[i].flags,rc,
                  setup_ticks,hold_ticks);
    end else begin
      transaction(train[i].clock_mode,train[i].phases,rc,setup_ticks,hold_ticks);
      tick();
    end
    completed++; codes.push_back(rc);
    if(rc && !status) status=rc;
  end
  if(devices.size()) selected_device=prior_device;
endtask
