interface spi_checker(
  input logic clk,
  input logic rst_n,
  input logic cs_n,
  input logic sclk,
  input logic [7:0] dq_out,
  input logic [7:0] dq_oe,
  input logic [7:0] dq_in
);
  timeunit 1ns; timeprecision 1ps;
  a_spi_001: assert property (@(posedge clk) disable iff (rst_n!==1'b1)
    !cs_n |-> !$isunknown({sclk,dq_oe})) else $error(spi_chk_pkg::CHECK_ID);
  c_spi_activity: cover property (@(posedge clk) disable iff (rst_n!==1'b1)
    !cs_n && $rose(sclk));
  c_spi_fault_condition: cover property (@(posedge clk) disable iff (rst_n!==1'b1)
     (!cs_n));
 endinterface
