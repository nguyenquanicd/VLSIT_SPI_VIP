// SPDX-License-Identifier: Apache-2.0
package spi_service_types;
  timeunit 1ns; timeprecision 1ps;
typedef struct {
  int unsigned lanes;
  bit ddr,read_en,lsb;
  int unsigned dummy_edges;
  logic [7:0] bytes[$];
} phase_t;
endpackage

interface spi_if(input logic clk, rst_n);
  timeunit 1ns; timeprecision 1ps;
  // Only the active agent calls idle and transfer. Wire inputs to external pins.
  logic cs_n;
  logic sclk;
  logic [7:0] dq_out;
  logic [7:0] dq_oe;
  wire [7:0] dq_in;
  modport peer(input cs_n, sclk, dq_out, dq_oe, output dq_in);
  task automatic tick(); @(negedge clk); endtask
  task automatic sample_edge(); @(posedge clk); endtask

  task automatic idle();
    cs_n='0; sclk='0; dq_out='0; dq_oe='0; cs_n=1;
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
    input rst_n, cs_n, sclk, dq_out, dq_oe, dq_in;
  endclocking
  spi_checker u_checker (.*);
  `include "spi_block.svh"
endinterface
