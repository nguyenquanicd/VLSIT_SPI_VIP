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

  // Opt in before releasing reset. These checks assume connected pins.
  bit strict_pins=0;
  a_spi_select: assert property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (1) |-> (!$isunknown(cs_n))) else $error("SPI_PIN_SELECT");
  c_spi_select_trigger: cover property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (1));
  a_spi_drive: assert property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (!cs_n && |dq_oe) |-> (!$isunknown(dq_out & dq_oe))) else $error("SPI_PIN_DRIVE");
  c_spi_drive_trigger: cover property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (!cs_n && |dq_oe));
endinterface
