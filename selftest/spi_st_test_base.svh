class spi_st_test_base;
  static function void check_defaults();
    spi_item item=new();
    if (!spi_counterpart::matches(item)) $fatal(1,"Default request changed");
  endfunction
endclass
