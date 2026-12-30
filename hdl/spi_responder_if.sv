// SPDX-License-Identifier: Apache-2.0
package spi_responder_pkg;
  timeunit 1ns; timeprecision 1ps;
  class packet;
    bit [63:0] address;
    bit [31:0] id,meta,code;
    bit write;
    int unsigned delay_cycles,count;
    logic [31:0] data[$],mask[$],side[$];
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
  mailbox #(packet) requests=new();
  mailbox #(packet) replies=new();
  bit blocking_reply=0;
  bit running=0;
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
  byte unsigned storage[int unsigned];
  byte unsigned sfdp[int unsigned];
  byte unsigned aliases[byte unsigned];
  function automatic int load_sfdp(input string filename);
    int fd,v,n;
    fd=$fopen(filename,"rb");
    if(!fd) return -1;
    sfdp.delete(); n=0; v=$fgetc(fd);
    while(v>=0) begin sfdp[n++]=v; v=$fgetc(fd); end
    $fclose(fd); return n;
  endfunction
  bit [23:0] jedec_id=24'hef4018;
  int unsigned page_size=256,sector_size=4096;
  realtime busy_until=0,program_ns=50000,erase_ns=1000000;
  function automatic int unsigned address_of(packet tr);
    int unsigned a;
    a=0;
    for(int j=1;j<=(four_byte?4:3);j++) a=(a<<8)|tr.data[j][7:0];
    return a;
  endfunction
  function automatic byte unsigned lookup(packet tr,int phase_no);
    int unsigned a;
    if(phase_no==0) return 8'hff;
    case(tr.data[0][7:0])
      8'h5a: begin
        if(phase_no<4) return '1;
        a={tr.data[1][7:0],tr.data[2][7:0],tr.data[3][7:0]}+phase_no-4;
        return sfdp.exists(a)?sfdp[a]:8'hff;
      end
      8'h9f: return phase_no<=3?jedec_id>>(24-phase_no*8):8'hff;
      8'h05: return {6'd0,write_enabled,$realtime<busy_until};
      8'h03,8'h0b,8'h6b: begin
        if(phase_no<turnaround || $realtime<busy_until) return 8'hff;
        a=address_of(tr)+phase_no-turnaround;
        return storage.exists(a)?storage[a]:8'hff;
      end
      default:return 8'hff;
    endcase
  endfunction
  function automatic void flash_commit(packet tr);
    int unsigned a,addr_len,base;
    byte unsigned op;
    if(!tr.data.size() || $realtime<busy_until) return;
    op=tr.data[0]; addr_len=four_byte?4:3;
    case(op)
      8'h06:write_enabled=1;
      8'h04:write_enabled=0;
      8'hb7:four_byte=1;
      8'he9:four_byte=0;
      8'h02,8'h32: if(write_enabled && tr.data.size()>addr_len+1) begin
        a=address_of(tr); base=a-a%page_size;
        for(int i=addr_len+1;i<tr.data.size();i++) begin
          if(!storage.exists(a)) storage[a]='1;
          storage[a]&=tr.data[i][7:0];
          a=base+(a+1)%page_size;
        end
        busy_until=$realtime+program_ns; write_enabled=0;
      end
      8'h20: if(write_enabled && tr.data.size()==addr_len+1) begin
        a=address_of(tr); base=a-a%sector_size;
        for(int j=0;j<sector_size;j++) storage.delete(base+j);
        busy_until=$realtime+erase_ns; write_enabled=0;
      end
      8'hc7,8'h60:if(write_enabled) begin
        storage.delete(); write_enabled=0; busy_until=$realtime+erase_ns;
      end
    endcase
  endfunction

  task automatic idle();
    dq_out=0; dq_oe=0;
  endtask

  task automatic respond();
    packet q,r;
    wait(cs_n===0);
    q=new(); next_reply(r);
    fork
      begin
        int lanes,n,phase_no,idx;
        logic [31:0] reply_byte;
        bit [31:0] v;
        phase_no=0;
        forever begin
          lanes=phase_no==0?command_lanes:data_lanes;
          if(flash_enabled) begin
            lanes=1;
            if(phase_no==1) begin
              if(aliases.exists(q.data[0][7:0])) q.data[0]=aliases[q.data[0][7:0]];
              turnaround=(four_byte && q.data[0]!=8'h5a)?5:4;
              dummy_edges=q.data[0] inside {8'h0b,8'h6b,8'h5a}?16:0;
            end
            if(phase_no>=turnaround && phase_no && q.data[0] inside {8'h6b,8'h32}) lanes=4;
          end
          reply_byte=flash_enabled?lookup(q,phase_no):r.word(phase_no);
          n=8/lanes; v=0;
          if(phase_no==turnaround && dummy_edges) begin
            dq_oe=0; repeat(dummy_edges) @(sclk);
          end
          for(int k=0;k<n;k++) begin
            if(!ddr && mode[0]) @(sclk);
            idx=lsb_first?k*lanes:8-(k+1)*lanes;
            dq_oe=lanes==1?2:(phase_no>=turnaround?(1<<lanes)-1:0);
            if(flash_enabled && phase_no && q.data[0]==8'h32) dq_oe=0;
            dq_out=lanes==1?((reply_byte>>idx)&1)<<1:(reply_byte>>idx);
            @(sclk); v|=(dq_in & ((1<<lanes)-1))<<idx;
            if(!ddr && !mode[0] && k!=n-1) @(sclk);
          end
          q.data.push_back(v);
          if(phase_no==0 && opcodes.exists(v[7:0])) r=opcodes[v[7:0]];
          if(!ddr && !mode[0]) @(sclk);
          phase_no++;
        end
      end
      @(posedge cs_n);
    join_any
    disable fork;
    if(flash_enabled) flash_commit(q);
    idle(); requests.put(q);
  endtask

  task automatic serve();
    if(running) $fatal(1,"Responder already active");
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
      reset_epoch++;
    end
  endtask
endinterface
