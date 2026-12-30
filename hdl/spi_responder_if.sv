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
        bit [31:0] v;
        phase_no=0;
        forever begin
          lanes=phase_no==0?command_lanes:data_lanes;
          n=8/lanes; v=0;
          if(phase_no==turnaround && dummy_edges) begin
            dq_oe=0; repeat(dummy_edges) @(sclk);
          end
          for(int k=0;k<n;k++) begin
            if(!ddr && mode[0]) @(sclk);
            idx=lsb_first?k*lanes:8-(k+1)*lanes;
            dq_oe=lanes==1?2:(phase_no>=turnaround?(1<<lanes)-1:0);
            dq_out=lanes==1?((r.word(phase_no)>>idx)&1)<<1:(r.word(phase_no)>>idx);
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
