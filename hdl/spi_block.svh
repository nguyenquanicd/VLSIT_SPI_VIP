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
task automatic transaction(input bit[1:0] mode,inout phase_t phases[$],output int status);
  int lane_count,index;
  status=1;
  if(!phases.size()) return;
  foreach(phases[i]) if(!(phases[i].lanes inside {1,2,4,8})) return;
  sclk=mode[1]; dq_oe=0; tick(); cs_n=0;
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
  tick(); cs_n=1; dq_oe=0; sclk=mode[1]; status=0;
endtask


// Bank register and array commands each occupy a separate chip select.
task automatic nor_frame(input bit [1:0] mode,input logic [7:0] header[$],
    input bit rd,input int unsigned lanes,dummy_edges,
    inout logic [7:0] payload[$],output int status);
  phase_t cmd,data_phase,plan[$];
  cmd.lanes=1; cmd.bytes=header; plan.push_back(cmd);
  if(payload.size()) begin
    data_phase.read_en=rd; data_phase.lanes=lanes;
    data_phase.dummy_edges=dummy_edges; data_phase.bytes=payload;
    plan.push_back(data_phase);
  end
  transaction(mode,plan,status);
  if(!status && rd && payload.size()) payload=plan[1].bytes;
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


// Launch on the currently selected bank without consuming the busy interval.
task automatic nor_launch(input bit [1:0] mode,input bit four_byte,
    input bit [31:0] address,input bit erase_en,quad,input int unsigned unit_bytes,
    input byte unsigned erase_op,input logic [7:0] payload[$],
    input int unsigned polls,output int status);
  logic [7:0] empty[$],sample_q[$],header[$];
  int n;
  status=1; n=four_byte?4:3;
  if(!polls || !unit_bytes || (!four_byte && address[31:24]) ||
     ((64'd1<<(8*n))%unit_bytes)) return;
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
