// SPDX-License-Identifier: Apache-2.0
package spi_service_types;
  timeunit 1ns; timeprecision 1ps;
typedef struct {
  int unsigned lanes;
  bit ddr,read_en,lsb;
  int unsigned dummy_edges;
  logic [7:0] bytes[$];
} phase_t;

typedef struct {
  int unsigned lanes,width,direction,gap;
  bit ddr,lsb;
  logic [31:0] reply[$];
} word_t;

typedef struct {
  bit [1:0] clock_mode;
  int unsigned idle_ticks;
  phase_t phases[$];
  word_t words[$];
  logic [31:0] tx[$],rx[$];
  int unsigned offsets[$];
  bit [1:0] flags[$];
} transfer_t;

typedef struct packed {
  int unsigned lanes,mode_clocks,wait_clocks;
} nor_io_t;

typedef struct packed {
  int unsigned lanes,header_bytes,dummy_edges,result_bytes;
} nor_id_layout_t;

function automatic nor_id_layout_t nor_id_layout(input logic [7:0] op,input bit qpi);
  if(qpi) begin
    if(op===8'h9f) return '{4,1,0,3};
    if(op===8'h90) return '{4,4,0,2};
    return '0;
  end
  case(op)
    8'h9f: return '{1,1,0,3};
    8'h4b: return '{1,1,64,8};
    8'h90: return '{1,4,0,2};
    8'h92: return '{2,5,0,2};
    8'h94: return '{4,5,8,2};
    default: return '0;
  endcase
endfunction

function automatic bit nor_id_header_valid(input logic [31:0] data[$],
                                           input nor_id_layout_t layout);
  if(!layout.result_bytes || data.size()<layout.header_bytes) return 0;
  if(layout.header_bytes==4 && layout.lanes==4) return data[3][7:0]===8'h00;
  if(layout.header_bytes>=4 && {data[1][7:0],data[2][7:0]}!==16'b0) return 0;
  if(layout.header_bytes==4 && data[3][7:0]!==8'h00) return 0;
  if(layout.header_bytes==5 && data[3][7:0]!==8'h00 && data[3][7:0]!==8'h01) return 0;
  if(layout.header_bytes==5 && (data[4][7:4]!==4'hf || $isunknown(data[4][3:0]))) return 0;
  return 1;
endfunction

function automatic bit nor_sfdp_io_opcode(input logic [7:0] op);
  return op inside {8'h3c,8'h6c,8'hbc,8'hec};
endfunction

function automatic bit nor_bfpt_io_opcode(input logic [7:0] op);
  return op inside {8'h3b,8'h6b,8'hbb,8'heb};
endfunction

typedef struct packed {
  bit supported;
  bit [7:0] write_op,read_sr2,read_sr3,qe_mask;
  bit [1:0] write_bytes;
  bit qe_in_sr1,clear_sr2_on_short_write;
} nor_qer_t;

typedef struct packed {
  bit enter_direct,enter_wren,enter_bar,enter_ear,enter_nvcr;
  bit exit_direct,exit_wren,exit_bar,exit_ear,exit_nvcr;
} nor_address_switch_t;

function automatic nor_qer_t nor_qer_layout(input bit [2:0] encoding);
  case(encoding)
    0: return '{1,8'h00,8'h00,8'h00,8'h00,2'd0,0,0};
    1: return '{1,8'h01,8'h00,8'h00,8'h02,2'd2,0,1};
    2: return '{1,8'h01,8'h00,8'h00,8'h40,2'd1,1,0};
    3: return '{1,8'h3e,8'h3f,8'h00,8'h80,2'd1,0,0};
    4: return '{1,8'h01,8'h00,8'h00,8'h02,2'd2,0,0};
    5: return '{1,8'h01,8'h35,8'h00,8'h02,2'd2,0,0};
    6: return '{1,8'h31,8'h35,8'h15,8'h02,2'd1,0,0};
    default: return '0;
  endcase
endfunction

function automatic int unsigned nor_sfdp_address_lanes(input logic [7:0] op);
  case(op)
    8'hbb,8'hbc: return 2;
    8'heb,8'hec: return 4;
    default: return 1;
  endcase
endfunction

function automatic bit nor_dedicated_4byte(input logic [7:0] opcode);
  return opcode inside {8'h13,8'h0c,8'h3c,8'h6c,8'h12,8'h34,8'h21,8'hdc,8'hbc,8'hec};
endfunction

function automatic logic [7:0] nor_4byte_base_opcode(input logic [7:0] opcode);
  case(opcode)
    8'h13:return 8'h03;
    8'h0c:return 8'h0b;
    8'h3c:return 8'h3b;
    8'h6c:return 8'h6b;
    8'hbc:return 8'hbb;
    8'hec:return 8'heb;
    8'h12:return 8'h02;
    8'h34,8'h3e:return 8'h32;
    8'h21:return 8'h20;
    8'hdc:return 8'hd8;
    default:return opcode;
  endcase
endfunction

function automatic bit quad_io_opcode(input logic [7:0] op);
  return op inside {8'heb,8'he7,8'he3};
endfunction

function automatic int unsigned nor_mode_lanes(input logic [7:0] op,input bit qpi);
  if(qpi) return op===8'heb ? 4:0;
  if(op===8'hbb) return 2;
  return quad_io_opcode(op)?4:0;
endfunction

function automatic bit nor_block_lock_opcode(input logic [7:0] op);
  return op inside {8'h36,8'h39,8'h3d,8'h7e,8'h98};
endfunction

function automatic bit qpi_basic_opcode(input logic [7:0] op);
  return nor_block_lock_opcode(op) ||
    op inside {8'h02,8'h04,8'h05,8'h06,8'h11,8'h15,8'h20,8'h50,8'h52,8'h60,8'h75,8'h7a,8'hc7,8'hd8};
endfunction

function automatic int unsigned nor_qpi_block_bytes(input logic [7:0] op);
  case(op)
    8'h52: return 32768;
    8'hd8: return 65536;
    default: return 0;
  endcase
endfunction

function automatic int unsigned qpi_dummy_edges(input logic [7:0] setting,input bit mode_byte);
  return 4*(1+int'(setting[5:4]))-(mode_byte?4:0);
endfunction

function automatic int unsigned qpi_wrap_bytes(input logic [7:0] setting);
  return 8<<setting[1:0];
endfunction

function automatic int unsigned quad_io_dummy_edges(input bit [7:0] op);
  case(op)
    8'heb: return 8;
    8'he7: return 4;
    default: return 0;
  endcase
endfunction

function automatic bit quad_io_aligned(input bit [7:0] op,input logic [23:0] address);
  if($isunknown(address)) return 0;
  case(op)
    8'he7: return address[0]==0;
    8'he3: return address[3:0]==0;
    default: return 1;
  endcase
endfunction

function automatic int unsigned quad_io_wrap_bytes(input logic [7:0] setting);
  return setting[4]?0:8<<setting[6:5];
endfunction

function automatic logic [23:0] quad_io_address(input logic [23:0] origin,
    input int unsigned index,wrap_bytes);
  if(!wrap_bytes) return origin+index;
  return origin-origin%wrap_bytes+(origin%wrap_bytes+index)%wrap_bytes;
endfunction

function automatic bit valid_words(input word_t plan[$],input bit require_reply);
  longint unsigned bytes_needed;
  bytes_needed=0;
  if(!plan.size()) return 0;
  foreach(plan[i]) begin
    if($isunknown({plan[i].lanes,plan[i].width,plan[i].direction,plan[i].gap})) return 0;
    if(!plan[i].width) begin
      if(i+1!=plan.size() || plan[i].lanes!=1 || plan[i].direction!=0 ||
         !plan[i].gap || plan[i].reply.size()) return 0;
      continue;
    end
    if(!(plan[i].lanes inside {1,2,4,8}) ||
       plan[i].width>32'h7fffffff || plan[i].direction>3 ||
       (plan[i].direction>=2 && plan[i].lanes!=1)) return 0;
    if(plan[i].width%plan[i].lanes) return 0;
    if(require_reply && plan[i].direction!=0 &&
       plan[i].reply.size()!=(plan[i].width+31)/32) return 0;
    bytes_needed+=(plan[i].width+7)/8;
  end
  return bytes_needed<=32'h7fffffff;
endfunction
// Adapt byte-oriented segments to the per-word schedule for one selection.
function automatic bit append_phase_words(input phase_t phases[$],
    inout word_t plan[$],inout logic [31:0] tx[$]);
  word_t staged_plan[$];
  logic [31:0] staged_tx[$];
  longint unsigned gap;
  bit added;
  word_t tail;
  if(plan.size() && !valid_words(plan,0)) return 0;
  staged_plan=plan; staged_tx=tx;
  gap=0; added=0;
  if(staged_plan.size() && !staged_plan[$].width) begin
    tail=staged_plan.pop_back();
    gap=tail.gap;
  end
  foreach(phases[i]) begin
    if($isunknown({phases[i].lanes,phases[i].dummy_edges}) ||
       !(phases[i].lanes inside {1,2,4,8})) return 0;
    gap+=phases[i].dummy_edges;
    added|=phases[i].dummy_edges!=0 || phases[i].bytes.size()!=0;
    if(gap>32'hffffffff) return 0;
    for(int j=0;j<phases[i].bytes.size();j++) begin
      word_t entry;
      entry.lanes=phases[i].lanes;
      entry.width=8;
      entry.direction=phases[i].read_en?1:0;
      entry.ddr=phases[i].ddr;
      entry.lsb=phases[i].lsb;
      entry.gap=int'(gap);
      gap=0;
      if(phases[i].read_en) entry.reply.push_back({24'h0,phases[i].bytes[j]});
      else staged_tx.push_back({24'h0,phases[i].bytes[j]});
      staged_plan.push_back(entry);
    end
  end
  if(gap) begin
    tail='{1,0,0,int'(gap),0,0,{}};
    staged_plan.push_back(tail);
  end
  if(!added || !valid_words(staged_plan,0)) return 0;
  plan=staged_plan; tx=staged_tx;
  return 1;
endfunction

// Parsed geometry belongs to one endpoint. Construct a fresh candidate
// and publish it only after the parameter tables have been validated.
class nor_geometry;
  typedef struct packed {
    bit [63:0] limit;
    bit [3:0] types;
  } region_t;
  byte unsigned image[int unsigned];
  int unsigned basic,words,map_ptr,map_words,page_bytes=256;
  int unsigned four_byte_ptr,four_byte_words;
  bit [31:0] four_byte_caps;
  byte unsigned four_byte_opcode[4];
  int unsigned four_byte_sizes[byte unsigned];
  nor_io_t io_timing[byte unsigned];
  nor_qer_t qer;
  nor_address_switch_t address_switch;
  bit [1:0] address_mode;
  longint unsigned capacity;
  byte unsigned opcode[4],map_id;
  int unsigned sizes[byte unsigned];
  region_t regions[$];

  function bit present(int unsigned start,count);
    if(!count || start>=32'h1000000 || count>32'h1000000-start) return 0;
    for(int unsigned i=start;i<start+count;i++) if(!image.exists(i)) return 0;
    return 1;
  endfunction
  function bit [31:0] word_at(int unsigned pos);
    return {image[pos+3],image[pos+2],image[pos+1],image[pos]};
  endfunction
  function bit locate();
    int basic_rev,map_rev,four_byte_rev,last;
    basic_rev=-1; map_rev=-1; four_byte_rev=-1;
    if(!present(0,8) || word_at(0)!=32'h50444653) return 0;
    last=8+8*(1+int'(image[6]));
    if(!present(8,last-8)) return 0;
    for(int i=8;i<last;i+=8) begin
      int unsigned offset,count;
      if(image[i+7]!=8'hff || !(image[i] inside {0,8'h81,8'h84})) continue;
      if(image[i+2]!=1) return 0;
      offset={image[i+6],image[i+5],image[i+4]}; count=image[i+3];
      if(offset<last || offset%4 || !count || offset+4*count>32'h1000000) return 0;
      if(image[i]==0 && int'(image[i+1])>=basic_rev) begin
        basic_rev=image[i+1]; basic=offset; words=count;
      end else if(image[i]==8'h81 && int'(image[i+1])>=map_rev) begin
        map_rev=image[i+1]; map_ptr=offset; map_words=count;
      end else if(image[i]==8'h84 && int'(image[i+1])>=four_byte_rev) begin
        four_byte_rev=image[i+1]; four_byte_ptr=offset; four_byte_words=count;
      end
    end
    if(map_ptr && basic<map_ptr+4*map_words && map_ptr<basic+4*words) return 0;
    if(four_byte_ptr && (four_byte_words<2 ||
       (basic<four_byte_ptr+4*four_byte_words && four_byte_ptr<basic+4*words) ||
       (map_ptr && map_ptr<four_byte_ptr+4*four_byte_words && four_byte_ptr<map_ptr+4*map_words)))
      return 0;
    return basic!=0 && words>=9;
  endfunction

  function bit supports_4byte(input byte unsigned cmd);
    if(!four_byte_ptr) return 0;
    case(cmd)
      8'h13:return four_byte_caps[0];
      8'h0c:return four_byte_caps[1];
      8'h12:return four_byte_caps[6];
      8'h34:return four_byte_caps[7];
      8'h3e:return four_byte_caps[8];
      8'h3c,8'h6c,8'hbc,8'hec:return io_timing.exists(cmd);
      default:return four_byte_sizes.exists(cmd);
    endcase
  endfunction

  function bit decode_4byte(input bit [3:0] available);
    if(!four_byte_ptr) return 1;
    if(!present(four_byte_ptr,4*four_byte_words)) return 0;
    four_byte_caps=word_at(four_byte_ptr);
    if(four_byte_caps[2] && image[basic+2][0])
      io_timing[8'h3c]='{2,int'(image[basic+12][7:5]),int'(image[basic+12][4:0])};
    if(four_byte_caps[4] && image[basic+2][6])
      io_timing[8'h6c]='{4,int'(image[basic+10][7:5]),int'(image[basic+10][4:0])};
    if(four_byte_caps[3] && image[basic+2][4])
      io_timing[8'hbc]='{2,int'(image[basic+14][7:5]),int'(image[basic+14][4:0])};
    if(four_byte_caps[5] && image[basic+2][5])
      io_timing[8'hec]='{4,int'(image[basic+8][7:5]),int'(image[basic+8][4:0])};
    for(int i=0;i<4;i++) begin
      byte unsigned cmd;
      if(!four_byte_caps[9+i]) continue;
      cmd=image[four_byte_ptr+4+i];
      if(!available[i] || cmd inside {8'h00,8'hff,8'h04,8'h05,8'h06,8'h5a,
                                      8'h60,8'hc7,8'hb7,8'he9,
                                      8'h13,8'h0c,8'h3c,8'h6c,8'h12,8'h34,8'h3e,8'hbc,8'hec} ||
         (four_byte_sizes.exists(cmd) && four_byte_sizes[cmd]!=sizes[opcode[i]])) return 0;
      four_byte_opcode[i]=cmd;
      four_byte_sizes[cmd]=sizes[opcode[i]];
    end
    return 1;
  endfunction

  function bit decode(input byte unsigned samples[$]);
    bit [31:0] density,descriptor;
    bit [3:0] available;
    bit found,ended,seen[byte unsigned];
    longint unsigned bits;
    int pos,limit,probes;
    if(!present(basic,4*words)) return 0;
    density=word_at(basic+4);
    if(density[31] && density[30:0]>43) return 0;
    bits=density[31]?(64'd1<<density[30:0]):64'd1+density;
    if(bits<8 || bits%8) return 0;
    capacity=bits/8; address_mode=image[basic+2][2:1];
    if(address_mode==3) return 0;
    if(image[basic+2][0] && image[basic+13]==8'h3b)
      io_timing[8'h3b]='{2,int'(image[basic+12][7:5]),int'(image[basic+12][4:0])};
    if(image[basic+2][6] && image[basic+11]==8'h6b)
      io_timing[8'h6b]='{4,int'(image[basic+10][7:5]),int'(image[basic+10][4:0])};
    if(image[basic+2][4] && image[basic+15]==8'hbb)
      io_timing[8'hbb]='{2,int'(image[basic+14][7:5]),int'(image[basic+14][4:0])};
    if(image[basic+2][5] && image[basic+9]==8'heb)
      io_timing[8'heb]='{4,int'(image[basic+8][7:5]),int'(image[basic+8][4:0])};
    if(words>=11) page_bytes=1<<image[basic+40][7:4];
    if(words>=15) qer=nor_qer_layout(image[basic+58][6:4]);
    if(words>=16) begin
      address_switch='{image[basic+63][0],image[basic+63][1],image[basic+63][3],image[basic+63][2],
                       image[basic+63][4],image[basic+61][6],image[basic+61][7],image[basic+62][1],
                       image[basic+62][0],image[basic+62][2]};
    end
    if(!page_bytes || page_bytes>capacity) return 0;
    for(int i=0;i<4;i++) begin
      int unsigned exponent;
      byte unsigned cmd;
      exponent=image[basic+28+2*i]; cmd=image[basic+29+2*i];
      if(!exponent) continue;
      if(exponent>=32 || (64'd1<<exponent)>capacity || cmd inside {0,255} ||
         (sizes.exists(cmd) && sizes[cmd]!=(32'd1<<exponent))) return 0;
      opcode[i]=cmd; sizes[cmd]=32'd1<<exponent; available[i]=1;
    end
    if(!decode_4byte(available)) return 0;
    if(!map_ptr) begin
      regions.push_back({capacity,available});
      return samples.size()==0;
    end
    if(!present(map_ptr,4*map_words)) return 0;
    pos=map_ptr; limit=pos+4*map_words; probes=0;
    while(pos<limit) begin
      descriptor=word_at(pos);
      if(descriptor[1]) break;
      if(probes>=8 || probes>=samples.size() || pos+8>limit || !descriptor[31:24]) return 0;
      map_id={map_id[6:0],|(samples[probes]&descriptor[31:24])};
      probes++; pos+=8;
    end
    if(samples.size()!=probes) return 0;
    while(pos<limit && !ended) begin
      int unsigned count;
      longint unsigned total;
      byte unsigned key;
      descriptor=word_at(pos); pos+=4;
      key=descriptor[15:8]; count=1+int'(descriptor[23:16]);
      if(!descriptor[1] || seen.exists(key) || pos+4*count>limit) return 0;
      seen[key]=1; ended=descriptor[0]; total=0;
      repeat(count) begin
        bit [31:0] part;
        part=word_at(pos); pos+=4;
        if((part[3:0]&~available)!=0) return 0;
        total+=(64'd1+part[31:8])*256;
        if(total>capacity) return 0;
        if(key==map_id) regions.push_back({total,part[3:0]});
      end
      if(total!=capacity) return 0;
      if(key==map_id) found=1;
    end
    return ended && found;
  endfunction

  function bit permits(input longint unsigned base,input byte unsigned cmd,input bit dedicated=0);
    longint unsigned limit,lo;
    bit [3:0] mask;
    int unsigned span;
    mask=0;
    if(dedicated) begin
      if(!four_byte_sizes.exists(cmd)) return 0;
      span=four_byte_sizes[cmd];
      foreach(four_byte_opcode[i]) if(four_byte_caps[9+i] && four_byte_opcode[i]==cmd) mask[i]=1;
    end else begin
      if(!sizes.exists(cmd)) return 0;
      span=sizes[cmd];
      foreach(opcode[i]) if(opcode[i]==cmd) mask[i]=1;
    end
    if(base>=capacity || base%span) return 0;
    limit=base+span; lo=0;
    if(limit>capacity || (dedicated && limit>64'h100000000)) return 0;
    foreach(regions[i]) begin
      if(base<regions[i].limit && lo<limit && !(regions[i].types&mask)) return 0;
      if(regions[i].limit>=limit) return 1;
      lo=regions[i].limit;
    end
    return 0;
  endfunction
endclass
endpackage

interface spi_if(input logic clk, rst_n);
  timeunit 1ns; timeprecision 1ps;
  // Only the active agent calls idle and transfer. Wire inputs to external pins.
  logic cs_n;
  int unsigned selected_device=0;
  int unsigned device_count=1;

  function automatic bit select_device(input int unsigned index);
    if(cs_n!==1 || $isunknown({index,device_count}) || index>=device_count) return 0;
    selected_device=index;
    return 1;
  endfunction
  logic sclk;
  logic [7:0] dq_out;
  logic [7:0] dq_oe;
  wire [7:0] dq_in;
  modport peer(input cs_n, sclk, dq_out, dq_oe, output dq_in);
  task automatic tick(); @(negedge clk); endtask
  task automatic sample_edge(); @(posedge clk); endtask

  task automatic idle();
    cs_n=1; sclk='0; dq_out='0; dq_oe='0;
  endtask
  task automatic transfer(
    input bit [7:0] data,
    input bit [1:0] width_sel,
    input bit read_en,
    output logic [31:0] result);
    int n;
    result='0;
    n=width_sel==0?1:(width_sel==1?4:8);
    cs_n=0; dq_oe=n==1?1:(read_en?0:(1<<n)-1);
    for(int i=8-n;i>=0;i-=n) begin
      dq_out=(data>>i)&((1<<n)-1); tick(); sclk=1;
      tick(); result=(result<<n) | (n==1?int'(dq_in[1]):(int'(dq_in)&((1<<n)-1)));
      sclk=0;
    end
    tick(); cs_n=1; dq_oe=0;
  endtask
  clocking mon @(posedge clk);
    default input #1step;
    input rst_n, cs_n, sclk, dq_out, dq_oe, dq_in, selected_device;
  endclocking
  spi_checker u_checker (.*);
  `include "spi_block.svh"
endinterface

// One active-low chip select for each target on a shared clock/data bus.
module spi_cs_router #(parameter int N=2)(
    input logic rst_n,cs_n,input logic [31:0] selected_device,
    output wire [N-1:0] device_cs_n);
  timeunit 1ns; timeprecision 1ps;
  initial if(N<1) $fatal(1,"SPI router requires at least one device");
  for(genvar i=0;i<N;i++) begin : device_select
    assign device_cs_n[i]=!(rst_n===1 && cs_n===0 && selected_device===32'(i));
  end
endmodule
