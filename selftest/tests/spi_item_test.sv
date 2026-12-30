module spi_item_test;
  timeunit 1ns; timeprecision 1ps;
  import spi_vip_pkg::*;
  initial begin
    spi_item item;
    item=new();
    if ({item.data, item.width_sel, item.read_en} !== 11'd1320)
      $fatal(1,"Default request changed");
  end
endmodule
